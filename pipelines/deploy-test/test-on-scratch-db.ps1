# Tests the schema changelog on a throwaway database before it's deployed anywhere:
#   1. create a scratch database, <db_name>_ci, on the environment's server (dropped first if left over)
#   2. update: apply every changeset
#   3. test rollback: roll every changeset back, then check nothing is left behind
#   4. re-apply every changeset
#   5. unit tests: run each schema/unit-test/**/*_test.sql file (pipelines/deploy-test/run-sql-tests.sh)
# The scratch database is dropped at the end, whether the tests pass or not.
#
# Liquibase runs here and connects over the network as the owner (schema/liquibase.ps1, with
# DB_NAME set to the scratch database). The SQL checks and unit tests need psql, which only the VM
# has, so they run there over SSH as the postgres superuser.
#
# Usage (Jenkins Deploy PostgreSQL Schema job, Checks stage):
#   $env:DB_OWNER_PASSWORD = '...'
#   .\pipelines\deploy-test\test-on-scratch-db.ps1 -Environment dev -SshUser vagrant -SshKey C:\path\to\key
param(
    [Parameter(Mandatory)] [string] $Environment,
    [Parameter(Mandatory)] [string] $SshUser,
    [Parameter(Mandatory)] [string] $SshKey
)

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")
. (Join-Path $repoRoot "pipelines\lib\db-target.ps1")
$target = Resolve-DbTarget $Environment
$scratchDb = "$($target.DbName)_ci"
$liquibase = Join-Path $repoRoot "schema\liquibase.ps1"

if (-not $env:DB_OWNER_PASSWORD) {
    Write-Error "DB_OWNER_PASSWORD is not set"
    exit 1
}

# SSH setup, as in infra/database/provision.ps1: a key only we can read, and a throwaway
# known_hosts file because the VMs get new host keys when they're rebuilt.
icacls $SshKey /inheritance:r /grant:r "$($env:USERNAME):R" | Out-Null
$knownHosts = Join-Path $env:TEMP "test-schema-known-hosts"
Set-Content -Path $knownHosts -Value $null
$sshOptions = @(
    "-i", $SshKey,
    "-o", "StrictHostKeyChecking=no",
    "-o", "UserKnownHostsFile=$knownHosts",
    "-o", "LogLevel=ERROR",
    "-o", "BatchMode=yes",
    "-o", "ConnectTimeout=10"
)
$sshTarget = "$SshUser@$($target.Host)"
$remoteDir = "/tmp/schema-tests"
# Text piped to ssh is sent as UTF-8.
$OutputEncoding = New-Object System.Text.UTF8Encoding $false

# Runs SQL on the VM as the postgres superuser and returns the output. The SQL goes over stdin, so
# nothing needs quoting. (Windows PowerShell mangles double quotes in arguments passed to ssh.)
function Invoke-RemoteSql([string] $database, [string] $sql) {
    # cd /tmp: the postgres user can't read the SSH user's home folder.
    $output = $sql | ssh @sshOptions $sshTarget "cd /tmp && sudo -u postgres psql -X -q -t -A -v ON_ERROR_STOP=1 -d $database"
    if ($LASTEXITCODE -ne 0) { throw "SQL on $($target.VmName) failed: $sql" }
    return ($output -join "`n").Trim()
}

function Invoke-Liquibase {
    & $liquibase $Environment @args
    if ($LASTEXITCODE -ne 0) { throw "liquibase $($args -join ' ') failed (exit code $LASTEXITCODE)" }
}

$results = [ordered]@{}
function Invoke-Step([string] $name, [scriptblock] $body) {
    Write-Host ""
    Write-Host "== $name"
    $results[$name] = "not run"
    & $body
    $results[$name] = "passed"
}

$env:DB_NAME = $scratchDb
$failure = $null
try {
    Invoke-Step "1. Create scratch database $scratchDb" {
        Invoke-RemoteSql postgres @"
DROP DATABASE IF EXISTS $scratchDb WITH (FORCE);
CREATE DATABASE $scratchDb OWNER $($target.DbOwner);
"@ | Out-Null
        Write-Host "Created $scratchDb on $($target.VmName), owned by $($target.DbOwner)"
    }

    Invoke-Step "2. Update" {
        Invoke-Liquibase update
        $script:applied = [int](Invoke-RemoteSql $scratchDb "SELECT count(*) FROM databasechangelog;")
        Write-Host "Applied $applied changesets"
    }

    Invoke-Step "3. Test rollback" {
        Invoke-Liquibase rollback-count "--count=$applied"
        # Rolling everything back must leave an empty schema: no changesets recorded, and no
        # tables, views, indexes, sequences or routines left behind.
        $remaining = Invoke-RemoteSql $scratchDb "SELECT count(*) FROM databasechangelog;"
        $leftovers = Invoke-RemoteSql $scratchDb @"
SELECT string_agg(name, ', ') FROM (
  SELECT c.relname AS name FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relname NOT LIKE 'databasechangelog%'
  UNION ALL
  SELECT p.proname FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public'
) objects;
"@
        if ($remaining -ne "0" -or $leftovers) {
            throw "Rollback left $remaining changesets recorded and these objects behind: $(if ($leftovers) { $leftovers } else { 'none' })"
        }
        Write-Host "Rolled back $applied changesets; the schema is empty again"
    }

    Invoke-Step "4. Re-apply" {
        Invoke-Liquibase update
        $reapplied = [int](Invoke-RemoteSql $scratchDb "SELECT count(*) FROM databasechangelog;")
        if ($reapplied -ne $applied) { throw "Re-applied $reapplied changesets, expected $applied" }
        Write-Host "Re-applied $reapplied changesets"
    }

    Invoke-Step "5. Unit tests (schema/unit-test)" {
        ssh @sshOptions $sshTarget "rm -rf $remoteDir && mkdir -p $remoteDir"
        if ($LASTEXITCODE -ne 0) { throw "Couldn't prepare $remoteDir on $($target.VmName)" }
        scp @sshOptions -r -q (Join-Path $repoRoot "schema\unit-test") (Join-Path $repoRoot "pipelines\deploy-test\run-sql-tests.sh") "${sshTarget}:$remoteDir"
        if ($LASTEXITCODE -ne 0) { throw "Couldn't copy the tests to $($target.VmName)" }
        # Each test file runs in its own rolled-back transaction (see run-sql-tests.sh).
        ssh @sshOptions $sshTarget "cd $remoteDir && sed -i 's/\r$//' run-sql-tests.sh && sudo -u postgres env PGDATABASE=$scratchDb bash run-sql-tests.sh unit-test"
        if ($LASTEXITCODE -ne 0) { throw "Unit tests failed" }
    }
}
catch {
    $failure = $_.Exception.Message
}
finally {
    $env:DB_NAME = $null
    Write-Host ""
    Write-Host "== Drop scratch database $scratchDb"
    try {
        Invoke-RemoteSql postgres "DROP DATABASE IF EXISTS $scratchDb WITH (FORCE);" | Out-Null
        ssh @sshOptions $sshTarget "rm -rf $remoteDir" | Out-Null
        Write-Host "Dropped"
    }
    catch {
        Write-Warning "Couldn't drop $scratchDb on $($target.VmName): $($_.Exception.Message)"
    }
}

Write-Host ""
Write-Host "== Results"
foreach ($step in $results.Keys) {
    $status = if ($results[$step] -eq "not run" -and $failure) { "FAILED" } else { $results[$step] }
    Write-Host ("{0,-45} {1}" -f $step, $status)
}
if ($failure) {
    Write-Error $failure
    exit 1
}
Write-Host "All checks passed on a throwaway database. Safe to deploy."
