# Runs Liquibase against one environment's application database, with schema/changelog.yaml.
#
# Usage, from any folder: .\schema\liquibase.ps1 <environment> <liquibase command and options>
#   .\schema\liquibase.ps1 dev status --verbose
#   .\schema\liquibase.ps1 dev update-sql
#   .\schema\liquibase.ps1 dev update
#   .\schema\liquibase.ps1 dev history
#
# Where it connects, all worked out from the environment name (see pipelines/lib/db-target.ps1):
#   server          the environment's VM, at the IP VirtualBox reports. Set DB_HOST to override.
#   database, user  postgres_db_name and postgres_db_owner from the environment's Ansible inventory,
#                   the same settings Ansible created them with. Set DB_NAME to use another database
#                   on the same server (the throwaway-database test does).
#   password        the DB_OWNER_PASSWORD environment variable (Jenkins sets it from the
#                   postgres-<environment>-owner-password credential).
# Connection settings are passed to Liquibase as environment variables, so the password never
# appears on a command line.

if ($args.Count -lt 2) {
    Write-Error "Usage: .\schema\liquibase.ps1 <environment> <liquibase command>, for example: .\schema\liquibase.ps1 dev status"
    exit 1
}
$environment = $args[0]
$liquibaseArgs = $args[1..($args.Count - 1)]

. (Join-Path $PSScriptRoot "..\pipelines\lib\db-target.ps1")
$target = Resolve-DbTarget $environment
$dbName = if ($env:DB_NAME) { $env:DB_NAME } else { $target.DbName }

if (-not $env:DB_OWNER_PASSWORD) {
    Write-Error "DB_OWNER_PASSWORD is not set"
    exit 1
}

# Liquibase: on PATH, or in the installer's default folder.
$liquibase = (Get-Command liquibase -ErrorAction SilentlyContinue).Source
if (-not $liquibase -and (Test-Path "C:\Program Files\liquibase\liquibase.bat")) {
    $liquibase = "C:\Program Files\liquibase\liquibase.bat"
}
if (-not $liquibase) {
    Write-Error "Liquibase is not installed. Install it from https://www.liquibase.com/download (the Windows installer includes Java)."
    exit 1
}

Write-Host "Liquibase: $environment, database $dbName on $($target.VmName) ($($target.Host):$($target.Port)) as $($target.DbOwner)"

# Read by Liquibase. Paths in changelog.yaml are relative to the schema folder.
$env:LIQUIBASE_COMMAND_URL = "jdbc:postgresql://$($target.Host):$($target.Port)/$dbName"
$env:LIQUIBASE_COMMAND_USERNAME = $target.DbOwner
$env:LIQUIBASE_COMMAND_PASSWORD = $env:DB_OWNER_PASSWORD
$env:LIQUIBASE_COMMAND_CHANGELOG_FILE = "changelog.yaml"
$env:LIQUIBASE_SEARCH_PATH = $PSScriptRoot
$env:LIQUIBASE_SHOW_BANNER = "false"

& $liquibase @liquibaseArgs
exit $LASTEXITCODE
