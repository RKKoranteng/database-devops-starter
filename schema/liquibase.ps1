# Runs Liquibase against one environment's application database, with schema/changelog.yaml.
#
# Usage, from any folder: .\schema\liquibase.ps1 <environment> <liquibase command and options>
#   .\schema\liquibase.ps1 dev status --verbose
#   .\schema\liquibase.ps1 dev update-sql
#   .\schema\liquibase.ps1 dev update
#   .\schema\liquibase.ps1 dev history
#
# Where it connects, all worked out from the environment name:
#   server          the host in infra/database/inventories/<environment>/hosts.yml (the VM's name),
#                   at the IP VirtualBox reports for that VM. Set DB_HOST to override.
#   database, user  postgres_db_name and postgres_db_owner in that inventory's group_vars/postgres.yml,
#                   the same settings Ansible created them with.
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

$inventory = Join-Path $PSScriptRoot "..\infra\database\inventories\$environment"
if (-not (Test-Path $inventory)) {
    Write-Error "No inventory for environment '$environment' (expected infra/database/inventories/$environment)"
    exit 1
}

# Reads "key: value" from a YAML file. Enough for the flat settings in group_vars.
function Get-YamlValue([string] $file, [string] $key) {
    $match = Select-String -Path $file -Pattern "^\s*$key\s*:\s*(.+?)\s*$" | Select-Object -First 1
    if (-not $match) {
        Write-Error "$key is not set in $file"
        exit 1
    }
    return $match.Matches[0].Groups[1].Value.Trim('"', "'")
}

$settings = Join-Path $inventory "group_vars\postgres.yml"
$dbName = Get-YamlValue $settings "postgres_db_name"
$dbUser = Get-YamlValue $settings "postgres_db_owner"
$dbPort = 5432

# The server: the first host listed under "hosts:" in hosts.yml.
$vmName = Select-String -Path (Join-Path $inventory "hosts.yml") -Pattern "^\s+([A-Za-z0-9._-]+):\s*$" |
    ForEach-Object { $_.Matches[0].Groups[1].Value } |
    Where-Object { $_ -notin @("postgres", "hosts", "children", "vars") } |
    Select-Object -First 1
if (-not $vmName) {
    Write-Error "No host found in $inventory\hosts.yml"
    exit 1
}

# The VM's IP changes when it's rebuilt, so ask VirtualBox for the current one.
$dbHost = $env:DB_HOST
if (-not $dbHost) {
    $vboxManage = Join-Path $(if ($env:VBOX_MSI_INSTALL_PATH) { $env:VBOX_MSI_INSTALL_PATH } else { "C:\Program Files\Oracle\VirtualBox\" }) "VBoxManage.exe"
    $ipLine = & $vboxManage guestproperty get $vmName /VirtualBox/GuestInfo/Net/0/V4/IP 2>$null
    if ($ipLine -match "^Value:\s*(\S+)") {
        $dbHost = $Matches[1]
    }
    else {
        Write-Error "Can't find the IP of VM '$vmName'. Is it running? Set DB_HOST to connect to another address."
        exit 1
    }
}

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

Write-Host "Liquibase: $environment, database $dbName on $vmName ($dbHost`:$dbPort) as $dbUser"

# Read by Liquibase. Paths in changelog.yaml are relative to the schema folder.
$env:LIQUIBASE_COMMAND_URL = "jdbc:postgresql://${dbHost}:$dbPort/$dbName"
$env:LIQUIBASE_COMMAND_USERNAME = $dbUser
$env:LIQUIBASE_COMMAND_PASSWORD = $env:DB_OWNER_PASSWORD
$env:LIQUIBASE_COMMAND_CHANGELOG_FILE = "changelog.yaml"
$env:LIQUIBASE_SEARCH_PATH = $PSScriptRoot
$env:LIQUIBASE_SHOW_BANNER = "false"

& $liquibase @liquibaseArgs
exit $LASTEXITCODE
