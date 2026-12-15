# FancyLinux live desktop

[Back to FancyLinux](../README.md)

The desktop image boots Kubuntu 26.04.1 straight into a custom Plasma session.
The launcher uses local app entries and system utilities. It has no AI model.

## Try it locally

Open **FancyLinux-Silver** in VirtualBox Manager to try the latest desktop.
On the development PC it uses `.local/iso/FancyLinux-Silver-v4.iso`.
If the guest is running in the background, select **Show**.
**FancyLinux-Dock** is the earlier Dusk preview.
The development PC also has **FancyLinux-Desktop** with the stock Plasma
task manager and **FancyLinux-Live** with the welcome demo. Each guest has a
virtual DVD, no hard disk and no network adapter. Changes disappear at power
off. Leave the default boot entry selected and wait for the Plasma desktop.

1. Select **Change my wallpaper** in the launcher. Try **Midnight** and
   **Alpine**, then switch back to **Sunset**. The glass behind the controls
   and dock should follow each change from purple to teal to blue.
2. Press **Esc** to return. **Check my disk space** reports the live
   session's file system. It cannot see the capacity of your Windows disk.
3. Go back with **Esc**. Type **Dolphin** and press **Enter** to launch
   the file manager. Click the blue **F** in the dock to open the launcher
   again. Its desktop entry also requests **Super + Space** as a shortcut.
4. Click **×** with an empty search box to dismiss the launcher. The white
   **F** at the top left opens Plasma's full application menu.
5. Try the blue folder and terminal icons. Click a running app's dock icon
   to minimize its active window or bring it back. Look for the dot underneath.

Right Ctrl releases the keyboard from VirtualBox. To end the session, shut
down the guest. Keep the ISO at its current path while the VM uses it.

On the development PC, the four-CPU test stalled and a single-CPU test with
the I/O APIC enabled hit a timer error. The current VM profile uses one CPU,
the HPET timer and no I/O APIC. It keeps Windows Hyper-V enabled. The
VMSVGA driver may warn about the hypervisor before Plasma appears. On this
host the warning and a black screen were followed by the white Plasma logo
at about 90 seconds. Most tests reached the desktop in about two minutes.
One background boot took over six minutes with two other VMs open.

## What goes into the image

- [Plasma layout](../live/layout.js) sets up the panels and default wallpaper.
  The [top bar widget](../live/menu/contents/ui/main.qml) opens common apps.
- The [dock](../live/dock/contents/ui/main.qml) uses Plasma's task model for
  app launchers, running windows and groups. It draws its own rounded panel
  so that the top bar can keep the system theme.
- [Fancy Dusk](../live/window/contents/ui/main.qml) draws the frame for windows
  decorated by KWin. Apps that draw their own title bars can look different.
  The [color scheme](../live/FancyDusk.colors), [folder icons](../artwork/places/)
  and [Konsole profile](../live/konsole/) are separate so they can be changed
  independently.
- The [Dolphin stylesheet](../live/dolphin.qss) gives the sidebar and toolbar
  more space. A local wrapper applies it only to Dolphin. A first-run KWin
  rule starts the file manager at 920 × 606 and remembers later resizing.
- The [glass effect](../live/glass.py) blends two blur radii across each
  surface. The launcher and dock use crops of the bundled wallpaper at the
  primary screen's resolution. Switching scenes in the launcher refreshes the
  crops. The launcher also requests blur from KWin where supported. The software
  fallback has no access to the contents of other windows.
- [Session setup](../live/start-session.sh) applies first-login defaults and
  keeps the original applications' desktop IDs for the task manager.
- The [Qt Quick interface](../live/fancy-welcome.qml) calls a
  [PyQt backend](../live/welcome.py). App searches match desktop entries.
  Typed text never becomes a shell command.
- The image includes the [icons](../artwork/icons/) and three 2560×1440
  [wallpapers](../artwork/wallpapers/). Their optional source generator uses
  Node and `@napi-rs/canvas` 0.1.100. Neither is required to run the desktop.

## Rebuild on a fresh checkout

Use Ubuntu in WSL with `xorriso`, `squashfs-tools` and standard GNU utilities.
The host launcher uses VirtualBox 7.2 on Windows. From the project root,
download the official base and run the builder in WSL.

```bash
mkdir -p .local/iso
curl -fL https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/kubuntu-26.04.1-desktop-amd64.iso \
  -o .local/iso/kubuntu-26.04.1-desktop-amd64.iso
bash scripts/build-live.sh
```

The builder checks the base image against the pinned [Kubuntu SHA-256
checksum](https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/SHA256SUMS).
It adds a read-only Casper layer containing the launcher and session
startup files. The original Kubuntu filesystem stays intact. The output
is `.local/iso/FancyLinux-Desktop.iso` with a companion checksum.
The builder refuses to replace an existing output. For another iteration,
give the build a new name, for example `bash scripts/build-live.sh FancyLinux-V2`.

For the first run, create a new guest from PowerShell in the project root.

```powershell
.\scripts\start-live.ps1
```

For a named build, pass the same name to `-Image` that you supplied to
`build-live.sh`. Pick an unused VM name for `-Name`.

The script refuses to alter an existing VM. For later boots use VirtualBox
Manager. This is a live test only. The stock Kubuntu installer may still be
available in the menu. It has not been configured to install the custom layer.

## Test without taking Windows focus

Use the headless option for a separate guest. For example, after a default build,
run the following in PowerShell from the project root.

```powershell
.\scripts\start-live.ps1 -Headless -Name FancyLinux-Background
```

Once Plasma has started, VirtualBox can capture just the guest display.

```powershell
$vbox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
& $vbox controlvm FancyLinux-Background screenshotpng "$PWD\.local\desktop.png"
```

Use **Show** in VirtualBox Manager to bring up the running guest when you
want to interact with it. Headless mode still uses the VM's allocated memory.
