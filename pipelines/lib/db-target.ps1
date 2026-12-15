# Works out where an environment's database is, from the Ansible inventory that created it.
# Dot-source it, then call Resolve-DbTarget:
#   . "$PSScriptRoot\..\pipelines\lib\db-target.ps1"
#   $target = Resolve-DbTarget dev
#   $target.VmName, $target.Host, $target.Port, $target.DbName, $target.DbOwner
#
#   VmName           the host in infra/database/inventories/<environment>/hosts.yml
#   Host             that VM's IP, as VirtualBox reports it (the DB_HOST environment variable overrides it)
#   DbName, DbOwner  postgres_db_name and postgres_db_owner in the inventory's group_vars/postgres.yml
# Stops the script with an error if any of these can't be found.

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

# Reads "key: value" from a YAML file. Enough for the flat settings in group_vars.
function Get-YamlValue([string] $file, [string] $key) {
    $match = Select-String -Path $file -Pattern "^\s*$key\s*:\s*(.+?)\s*$" | Select-Object -First 1
    if (-not $match) {
        Write-Error "$key is not set in $file"
        exit 1
    }
    return $match.Matches[0].Groups[1].Value.Trim('"', "'")
}

function Resolve-DbTarget([string] $environment) {
    $inventory = Join-Path $repoRoot "infra\database\inventories\$environment"
    if (-not (Test-Path $inventory)) {
        Write-Error "No inventory for environment '$environment' (expected infra/database/inventories/$environment)"
        exit 1
    }

    $settings = Join-Path $inventory "group_vars\postgres.yml"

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
        $vboxDir = if ($env:VBOX_MSI_INSTALL_PATH) { $env:VBOX_MSI_INSTALL_PATH } else { "C:\Program Files\Oracle\VirtualBox\" }
        $ipLine = & (Join-Path $vboxDir "VBoxManage.exe") guestproperty get $vmName /VirtualBox/GuestInfo/Net/0/V4/IP 2>$null
        if ($ipLine -match "^Value:\s*(\S+)") {
            $dbHost = $Matches[1]
        }
        else {
            Write-Error "Can't find the IP of VM '$vmName'. Is it running? Set DB_HOST to connect to another address."
            exit 1
        }
    }

    return [pscustomobject]@{
        Environment = $environment
        VmName      = $vmName
        Host        = $dbHost
        Port        = 5432
        DbName      = Get-YamlValue $settings "postgres_db_name"
        DbOwner     = Get-YamlValue $settings "postgres_db_owner"
    }
}
