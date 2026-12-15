# Provisions Postgres on an environment's VM: copies this folder to the VM over SSH and runs the
# Ansible playbook there (run-playbook.sh). Ansible doesn't run on Windows, so it runs on the VM itself.
#
# The owner password is read from the DB_OWNER_PASSWORD environment variable and sent over SSH's
# stdin, so it never appears on a command line.
#
# Usage (Jenkins provision-vm job, stage 6):
#   $env:DB_OWNER_PASSWORD = '...'
#   .\infra\database\provision.ps1 -Environment dev -VmName dev-psql -VmIp 192.168.4.22 -SshUser vagrant -SshKey C:\path\to\key
param(
    [Parameter(Mandatory)] [string] $Environment,
    [Parameter(Mandatory)] [string] $VmName,
    [Parameter(Mandatory)] [string] $VmIp,
    [Parameter(Mandatory)] [string] $SshUser,
    [Parameter(Mandatory)] [string] $SshKey
)

if (-not $env:DB_OWNER_PASSWORD) {
    Write-Error "DB_OWNER_PASSWORD is not set"
    exit 1
}

# Windows OpenSSH refuses a private key that other users can read.
icacls $SshKey /inheritance:r /grant:r "$($env:USERNAME):R" | Out-Null

# The VMs are rebuilt with new host keys, so don't pin them in your known_hosts: use a throwaway
# file instead, emptied on every run. (UserKnownHostsFile=NUL can create a real file named NUL in
# the current folder.)
$knownHosts = Join-Path $env:TEMP "provision-vm-known-hosts"
Set-Content -Path $knownHosts -Value $null
$sshOptions = @(
    "-i", $SshKey,
    "-o", "StrictHostKeyChecking=no",
    "-o", "UserKnownHostsFile=$knownHosts",
    "-o", "LogLevel=ERROR",
    "-o", "BatchMode=yes",
    "-o", "ConnectTimeout=10"
)
$target = "$SshUser@$VmIp"
$remoteDir = "/tmp/database-ansible"

function Invoke-Checked([string] $what, [scriptblock] $command) {
    & $command
    if ($LASTEXITCODE -ne 0) {
        Write-Error "$what failed (exit code $LASTEXITCODE)"
        exit 1
    }
}

Write-Host "Waiting for SSH on $VmName ($VmIp)"
$ready = $false
for ($i = 1; $i -le 12; $i++) {
    ssh @sshOptions $target "true"
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    Start-Sleep -Seconds 5
}
if (-not $ready) {
    Write-Error "Can't reach $VmName over SSH at $VmIp after 1 minute"
    exit 1
}

Write-Host "Copying the playbook to $VmName"
Invoke-Checked "Clearing the old copy" { ssh @sshOptions $target "rm -rf $remoteDir && mkdir -p $remoteDir" }
Invoke-Checked "Copying the playbook" { scp @sshOptions -r -q "$PSScriptRoot\." "${target}:$remoteDir" }

Write-Host "Running the playbook for $Environment on $VmName"
# Line 1 of stdin is the password; the remote shell reads it into DB_OWNER_PASSWORD.
# PowerShell ends piped text with a Windows line ending (\r\n) and read only drops the \n, so the
# remote shell strips the trailing \r: otherwise it becomes part of the password.
# sed strips Windows line endings from the script too, in case the checkout has them.
# No double quotes in this command: Windows PowerShell mangles them when passing arguments to ssh.
# (A bash assignment doesn't split words, so the unquoted ${...} is safe.)
$remote = "read -r DB_OWNER_PASSWORD && DB_OWNER_PASSWORD=`${DB_OWNER_PASSWORD%`$'\r'} && " +
          "export DB_OWNER_PASSWORD && " +
          "sed -i 's/\r$//' $remoteDir/run-playbook.sh && " +
          "sudo --preserve-env=DB_OWNER_PASSWORD bash $remoteDir/run-playbook.sh $Environment $VmName"
# Send the password as UTF-8. Windows PowerShell otherwise pipes ASCII and turns any other
# character into '?'.
$OutputEncoding = New-Object System.Text.UTF8Encoding $false
Invoke-Checked "The playbook" { $env:DB_OWNER_PASSWORD | ssh @sshOptions $target $remote }
