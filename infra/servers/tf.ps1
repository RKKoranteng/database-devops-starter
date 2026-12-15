# Runs Terraform for one environment (infra/servers/<environment>/) with VirtualBox's VBoxManage on
# PATH, so you don't have to set it yourself. The VirtualBox provider calls VBoxManage directly and
# fails if it can't find it.
# apply and destroy run without asking for confirmation: run plan first to see what will change.
#
# Usage, from any folder: .\infra\servers\tf.ps1 <environment> <terraform command and options>
#   .\infra\servers\tf.ps1 dev init
#   .\infra\servers\tf.ps1 dev plan
#   .\infra\servers\tf.ps1 dev apply
#   .\infra\servers\tf.ps1 dev destroy

if ($args.Count -lt 2) {
    Write-Error "Usage: .\infra\servers\tf.ps1 <environment> <terraform command>, for example: .\infra\servers\tf.ps1 dev apply"
    exit 1
}
$environment = $args[0]
$terraformArgs = $args[1..($args.Count - 1)]

$dir = Join-Path $PSScriptRoot $environment
if (-not (Get-ChildItem -Path $dir -Filter *.tf -ErrorAction SilentlyContinue)) {
    Write-Error "No Terraform files in infra/servers/$environment. Add that environment's configuration first."
    exit 1
}

# The VirtualBox installer sets VBOX_MSI_INSTALL_PATH; fall back to the default install folder.
$vbox = $env:VBOX_MSI_INSTALL_PATH
if (-not $vbox) { $vbox = "C:\Program Files\Oracle\VirtualBox\" }

if (-not (Test-Path (Join-Path $vbox "VBoxManage.exe"))) {
    Write-Error "VBoxManage.exe not found in $vbox. Is VirtualBox installed?"
    exit 1
}

# Applies to this PowerShell session only; nothing is changed permanently.
$env:Path = "$vbox;$env:Path"
$env:VBOX_INSTALL_PATH = $vbox

# Don't ask "Enter a value: yes" before apply or destroy, and never stop to prompt for variables.
$env:TF_CLI_ARGS_apply = "-auto-approve"
$env:TF_CLI_ARGS_destroy = "-auto-approve"
$env:TF_INPUT = "0"

# Run in the environment's folder so Terraform finds its .tf files and state.
Push-Location $dir
try {
    & terraform @terraformArgs
    $code = $LASTEXITCODE
}
finally {
    Pop-Location
}
exit $code
