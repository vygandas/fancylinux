# Desktop QA for disposable, headless research and installer guests. Coordinates are
# zero-based pixels in the guest screenshot, never the Windows desktop.
# Run with -DryRun to inspect the path without starting VirtualBox or writing files.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('\AFancyLinux-(?:Research[a-zA-Z0-9_-]*|Installer-[a-zA-Z0-9][a-zA-Z0-9_-]*)\z')]
    [string]$Name,
    [Parameter(Mandatory)]
    [guid]$Uuid,
    [ValidateSet('Capture', 'Move', 'Click', 'Drag')]
    [string]$Action = 'Capture',
    [ValidateRange(0,1279)][int]$X,
    [ValidateRange(0,799)][int]$Y,
    [ValidateRange(0,1279)][int]$ToX,
    [ValidateRange(0,799)][int]$ToY,
    [ValidatePattern('\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,79}\z')]
    [string]$Capture = ('guest-' + [guid]::NewGuid().ToString('N')),
    [ValidateRange(0,20000)][int]$SettleMs = 600,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
if ($Uuid -eq [guid]::Empty -or
    !($Name.StartsWith('FancyLinux-Research', [StringComparison]::Ordinal) -or
      $Name.StartsWith('FancyLinux-Installer-', [StringComparison]::Ordinal))) {
    throw 'Provide the exact name and UUID of the research or installer guest.'
}
if ($Capture -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$') { throw 'Reserved capture name.' }
$cache = Join-Path (Split-Path -Parent $PSScriptRoot) '.local'
$output = Join-Path $cache "$Capture.png"
$moving = $Action -eq 'Drag' -or ($Action -eq 'Move' -and
    ($PSBoundParameters.ContainsKey('ToX') -or $PSBoundParameters.ContainsKey('ToY')))
foreach ($key in 'X','Y','ToX','ToY') {
    $required = if ($key.StartsWith('To')) { $moving } else { $Action -ne 'Capture' }
    if ($required -ne $PSBoundParameters.ContainsKey($key)) { throw "Missing or unexpected -$key for $Action." }
}

# For a drag or two-point move, ease the window evenly between exact endpoints.
# This makes the starting and landing positions visible during desktop QA.
$path = @(
    if ($Action -ne 'Capture') { [pscustomobject]@{ X = $X; Y = $Y; Buttons = 0 } }
    if ($Action -in 'Click','Drag') { [pscustomobject]@{ X = $X; Y = $Y; Buttons = 1 } }
    if ($moving) {
        for ($i = 1; $i -le 20; $i++) {
            $progress = (1 - [Math]::Cos([Math]::PI * $i / 20)) / 2
            [pscustomobject]@{
                X = [int]($X + ($ToX - $X) * $progress)
                Y = [int]($Y + ($ToY - $Y) * $progress)
                Buttons = [int]($Action -eq 'Drag')
            }
        }
    }
    if ($Action -eq 'Drag') { [pscustomobject]@{ X = $ToX; Y = $ToY; Buttons = 0 } }
    if ($Action -eq 'Click') { [pscustomobject]@{ X = $X; Y = $Y; Buttons = 0 } }
)
if ($DryRun) {
    [pscustomobject]@{ Name = $Name; UUID = $Uuid; Action = $Action; Path = $path; Screenshot = $output }
    return
}

$cli = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
if (-not (Test-Path -LiteralPath $cli -PathType Leaf)) { throw 'VirtualBox CLI missing.' }
$folder = Get-Item -LiteralPath $cache -Force
if (-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Expected a local .local directory.'
}
if (Test-Path -LiteralPath $output) { throw 'Use a fresh capture name.' }
$vbox = New-Object -ComObject 'VirtualBox.VirtualBox'
$vm = $vbox.FindMachine($Uuid.ToString())

function Assert-FancyHeadlessGuest {
    if ($vm.Name -cne $Name -or [guid]$vm.Id -ne $Uuid -or $vm.State -ne 6 -or
        $vm.SessionName -ne 'headless' -or (Get-Process -Id $vm.SessionPID).ProcessName -ne 'VBoxHeadless') {
        throw 'Expected the specified running headless research or installer guest.'
    }
    foreach ($frontend in Get-Process -Name VirtualBoxVM -ErrorAction SilentlyContinue) {
        if ($frontend.MainWindowTitle.StartsWith($Name, [StringComparison]::Ordinal)) {
            throw 'The guest is being shown interactively. Stopping QA.'
        }
    }
}

Assert-FancyHeadlessGuest
if ($path.Count) {
    $session = New-Object -ComObject 'VirtualBox.Session'
    $vm.LockMachine($session, 1)
    try {
        $mouse = $session.Console.Mouse
        if (-not $mouse.AbsoluteSupported) { throw 'The guest needs a virtual USB tablet.' }
        $pressed = $false
        try {
            for ($step = 0; $step -lt $path.Count; $step++) {
                Assert-FancyHeadlessGuest
                $point = $path[$step]
                $px = $point.X + 1
                $py = $point.Y + 1
                if ($point.Buttons) { $pressed = $true }
                $mouse.PutMouseEventAbsolute($px, $py, 0, 0, $point.Buttons)
                $pressed = [bool]$point.Buttons
                # Give Plasma a frame to focus the target and register the press.
                if ($step -eq 0) { Start-Sleep -Milliseconds 120 }
                elseif ($step -eq 1 -and $pressed) { Start-Sleep -Milliseconds 80 }
                else { Start-Sleep -Milliseconds 20 }
            }
        } finally {
            if ($pressed) { $mouse.PutMouseEventAbsolute($px, $py, 0, 0, 0) }
        }
    } finally { $session.UnlockMachine() }
}
Start-Sleep -Milliseconds $SettleMs
Assert-FancyHeadlessGuest
& $cli controlvm $Uuid.ToString() screenshotpng $output
if ($LASTEXITCODE -ne 0) { throw 'VirtualBox guest capture failed.' }
Get-Item -LiteralPath $output
