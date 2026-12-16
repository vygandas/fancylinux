# Create a fresh, disk-only guest. Use VirtualBox Manager for subsequent boots.
[CmdletBinding()]
param(
    [ValidatePattern('\A[a-zA-Z0-9][a-zA-Z0-9_-]*\z')]
    [string]$Name = 'FancyLinux-Installed',
    [ValidatePattern('\A[a-zA-Z0-9][a-zA-Z0-9_-]*\z')]
    [string]$Image = 'FancyLinux-Installed',
    [switch]$ResearchNetwork
)

$ErrorActionPreference = 'Stop'
$vbox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
$cache = Join-Path (Split-Path -Parent $PSScriptRoot) '.local'
$images = Join-Path $cache 'iso'
$store = Join-Path $cache 'vm'
$machine = Join-Path $store $Name
$raw = Join-Path $images "$Image.raw"
$disk = Join-Path $machine "$Name.vdi"

function Invoke-FancyInstalledVBox {
    & $vbox @args
    if ($LASTEXITCODE -ne 0) { throw "VirtualBox $($args[0]) failed ($LASTEXITCODE)." }
}

if (-not (Test-Path -LiteralPath $vbox -PathType Leaf)) { throw "Missing VirtualBox CLI at $vbox" }
if (@($Name, $Image) -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$') {
    throw 'Choose a name that is not a reserved Windows device.'
}
foreach ($directory in $cache, $images, $store) {
    if ((Test-Path -LiteralPath $directory) -and
        ((Get-Item -LiteralPath $directory -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a local directory, found a link at $directory"
    }
}
foreach ($file in $raw, "$raw.sha256") {
    $item = Get-Item -LiteralPath $file -Force
    if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular file at $file"
    }
}
if ((Test-Path -LiteralPath $machine) -or
    ((Invoke-FancyInstalledVBox list vms) -match ('^"' + [regex]::Escape($Name) + '" '))) {
    throw "VM or directory $Name already exists. Choose a new -Name or start the existing guest in VirtualBox Manager."
}

$digest = ((Get-Content -LiteralPath "$raw.sha256" -TotalCount 1) -split '\s+')[0]
if ($digest -notmatch '^[a-f0-9]{64}$' -or
    (Get-FileHash -LiteralPath $raw -Algorithm SHA256).Hash -ne $digest) {
    throw 'The installed disk image failed the build checksum check.'
}

# All VM mutations target the UUID we create here, even if a name is ambiguous.
$id = [guid]::NewGuid().ToString()
New-Item -ItemType Directory -Force -Path $store | Out-Null
Invoke-FancyInstalledVBox createvm --name $Name --uuid $id --platform-architecture x86 --ostype Ubuntu_64 --basefolder $store --register
if (Test-Path -LiteralPath $disk) { throw "Refusing to overwrite $disk" }
Invoke-FancyInstalledVBox convertfromraw $raw $disk --format VDI --variant Standard

# Preserve the one-CPU Hyper-V profile tested with the live desktop.
Invoke-FancyInstalledVBox modifyvm $id --memory 8192 --cpus 1 --ioapic off --hpet on --paravirt-provider kvm --vram 128 `
    --graphicscontroller vmsvga --accelerate-3d off --firmware efi `
    --boot1 disk --boot2 none --boot3 none --boot4 none --nic1 none `
    --clipboard-mode disabled --drag-and-drop disabled --audio-enabled off `
    --usb-ohci on --mouse usbtablet
Invoke-FancyInstalledVBox storagectl $id --name SystemDisk --add sata --controller IntelAhci --portcount 1 --bootable on
Invoke-FancyInstalledVBox storageattach $id --storagectl SystemDisk --port 0 --device 0 --type hdd --medium $disk
if ($ResearchNetwork) {
    Invoke-FancyInstalledVBox modifyvm $id --nic1 nat
}
Invoke-FancyInstalledVBox startvm $id --type headless
[pscustomobject]@{ Name = $Name; UUID = $id; Disk = $disk }
