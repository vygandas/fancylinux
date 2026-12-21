# Create an isolated installer guest, with only a fresh VDI as an install target.
[CmdletBinding()]
param(
    [ValidatePattern('(?-i)\AFancyLinux-Installer-[a-zA-Z0-9][a-zA-Z0-9_-]*\z')]
    [string]$Name = 'FancyLinux-Installer-dev7',
    [ValidateNotNullOrEmpty()]
    [string]$Iso = 'FancyLinux-0.1.0~dev7.iso'
)

$ErrorActionPreference = 'Stop'
$vbox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
$cache = Join-Path (Split-Path -Parent $PSScriptRoot) '.local'
$images = Join-Path $cache 'iso'
$store = Join-Path $cache 'vm'
$machine = Join-Path $store $Name
$disk = Join-Path $machine "$Name.vdi"

function Invoke-FancyInstallerVBox {
    & $vbox @args
    if ($LASTEXITCODE -ne 0) { throw "VirtualBox $($args[0]) failed ($LASTEXITCODE)." }
}

# Resolve only local build artifacts. Never hand a device, stream, UNC path or
# link to VirtualBox, even if its name ends in .iso.
if ($cache -notmatch '^[A-Za-z]:\\' -or
    [IO.DriveInfo]::new([IO.Path]::GetPathRoot($cache)).DriveType -ne [IO.DriveType]::Fixed) {
    throw 'The VM workspace must be on a local fixed drive.'
}
$leaf = [IO.Path]::GetFileName($Iso)
if ($leaf -notmatch '\A[a-zA-Z0-9][a-zA-Z0-9._+~-]*\.iso\z' -or
    $leaf -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])\.') {
    throw 'Expected an ISO filename under .local\iso.'
}
if ($leaf -ne $Iso) {
    $path = [IO.Path]::GetFullPath([IO.Path]::Combine($PWD.ProviderPath, $Iso))
    if ([IO.Path]::GetDirectoryName($path) -ne $images) { throw 'Use an ISO under .local\iso.' }
}
$Iso = Join-Path $images $leaf
$directories = @($images, $store)
for ($parent = [IO.DirectoryInfo]::new($cache); $parent; $parent = $parent.Parent) {
    $directories = @($parent.FullName) + $directories
}
foreach ($directory in $directories) {
    if ($directory -eq $store -and !(Test-Path -LiteralPath $store)) { continue }
    $item = Get-Item -LiteralPath $directory -Force
    if (!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a local directory at $directory"
    }
}
foreach ($file in $Iso, "$Iso.sha256") {
    $item = Get-Item -LiteralPath $file -Force
    if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular file at $file"
    }
}
if (Test-Path -LiteralPath $machine) { throw "Directory $machine already exists. Choose a new -Name." }
$digest = ((Get-Content -LiteralPath "$Iso.sha256" -TotalCount 1) -split '\s+')[0]
if ($digest -notmatch '\A[a-f0-9]{64}\z' -or (Get-FileHash -LiteralPath $Iso -Algorithm SHA256).Hash -ne $digest) {
    throw 'The installer image failed the build checksum check.'
}
if (-not (Test-Path -LiteralPath $vbox -PathType Leaf)) { throw "Missing VirtualBox CLI at $vbox" }
if ((Invoke-FancyInstallerVBox list vms) -match ('^"' + [regex]::Escape($Name) + '" ')) {
    throw "VM $Name already exists. Choose a new -Name."
}

# Only the new UUID may receive VM configuration changes. Standard VDI grows
# on demand up to 64 GiB. Never reuse a previous run's disk.
$id = [guid]::NewGuid().ToString()
New-Item -ItemType Directory -Force -Path $store | Out-Null
Invoke-FancyInstallerVBox createvm --name $Name --uuid $id --platform-architecture x86 --ostype Ubuntu_64 --basefolder $store --register | Out-Host
if (Test-Path -LiteralPath $disk) { throw "Refusing to overwrite $disk" }
Invoke-FancyInstallerVBox createmedium disk --filename $disk --size 65536 --format VDI --variant Standard | Out-Host

# Preserve the one-CPU Hyper-V timer workaround used by start-installed.ps1.
$vmOptions = @(
    '--memory', '8192', '--cpus', '1', '--ioapic', 'off', '--hpet', 'on', '--paravirt-provider', 'kvm',
    '--vram', '128', '--graphicscontroller', 'vmsvga', '--accelerate-3d', 'off', '--firmware', 'efi',
    '--boot1', 'disk', '--boot2', 'dvd', '--boot3', 'none', '--boot4', 'none', '--nic1', 'none',
    '--clipboard-mode', 'disabled', '--drag-and-drop', 'disabled', '--audio-enabled', 'off',
    '--usb-ohci', 'on', '--mouse', 'usbtablet'
)
Invoke-FancyInstallerVBox modifyvm $id @vmOptions | Out-Host
Invoke-FancyInstallerVBox storagectl $id --name SystemDisk --add sata --controller IntelAhci --portcount 2 --bootable on | Out-Host
Invoke-FancyInstallerVBox storageattach $id --storagectl SystemDisk --port 0 --device 0 --type hdd --medium $disk | Out-Host
Invoke-FancyInstallerVBox storageattach $id --storagectl SystemDisk --port 1 --device 0 --type dvddrive --medium $Iso | Out-Host
Invoke-FancyInstallerVBox startvm $id --type headless | Out-Host
[pscustomobject]@{ Name = $Name; UUID = $id; Disk = $disk; Iso = $Iso }
