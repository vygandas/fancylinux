# Create a new optical-only VirtualBox guest. Use VirtualBox Manager for later boots.
[CmdletBinding()]
param(
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]*$')]
    [string]$Name = 'FancyLinux-Desktop',
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]*$')]
    [string]$Image = 'FancyLinux-Desktop',
    [switch]$Headless
)

$ErrorActionPreference = 'Stop'
$vbox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
$cache = Join-Path (Split-Path -Parent $PSScriptRoot) '.local'
$iso = Join-Path $cache "iso\$Image.iso"
$store = Join-Path $cache 'vm'

function Invoke-FancyVBox {
    & $vbox @args
    if ($LASTEXITCODE -ne 0) { throw "VirtualBox $($args[0]) failed ($LASTEXITCODE)." }
}

if (-not (Test-Path -LiteralPath $vbox)) { throw "Missing VirtualBox CLI at $vbox" }
if ((Test-Path -LiteralPath (Join-Path $store $Name)) -or
    ((Invoke-FancyVBox list vms) -match ('^"' + [regex]::Escape($Name) + '" '))) {
    throw "VM $Name already exists. Open it in VirtualBox Manager or choose another -Name."
}
$digest = (Get-Content -LiteralPath "$iso.sha256" -TotalCount 1).Split(' ')[0]
if ($digest -notmatch '^[a-f0-9]{64}$' -or (Get-FileHash -LiteralPath $iso).Hash -ne $digest) {
    throw 'The live image failed the build checksum check.'
}

New-Item -ItemType Directory -Force -Path $store | Out-Null
Invoke-FancyVBox createvm --name $Name --platform-architecture x86 --ostype Ubuntu_64 --basefolder $store --register
# This Windows host runs VirtualBox through the Windows hypervisor. Multiple
# virtual CPUs stalled during boot, and the I/O APIC timer failed on one CPU.
Invoke-FancyVBox modifyvm $Name --memory 8192 --cpus 1 --ioapic off --hpet on --paravirt-provider kvm --vram 128 `
    --graphicscontroller vmsvga --accelerate-3d off --firmware bios `
    --boot1 dvd --boot2 none --boot3 none --boot4 none --nic1 none `
    --clipboard-mode disabled --drag-and-drop disabled --audio-enabled off `
    --usb-ohci on --mouse usbtablet
Invoke-FancyVBox storagectl $Name --name LiveDVD --add sata --controller IntelAhci --portcount 1 --bootable on
Invoke-FancyVBox storageattach $Name --storagectl LiveDVD --port 0 --device 0 --type dvddrive --medium $iso
$frontend = if ($Headless) { 'headless' } else { 'gui' }
Invoke-FancyVBox startvm $Name --type $frontend
