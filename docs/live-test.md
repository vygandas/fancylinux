# FancyLinux live desktop

[Back to FancyLinux](../README.md)

Both images boot Kubuntu 26.04.1 straight into a custom Plasma session.
The Harness build adds a local model for short notes. App search, wallpaper
changes and storage checks work independently of the model.

To keep files and try the Harness Control Center across reboots, use the
[persistent VM](installed-vm.md). The live guests below are disposable.

## Try it locally

Select **FancyLinux-Harness** in VirtualBox Manager and click **Show**.
The development PC uses `.local/iso/FancyLinux-Harness-v2.iso`.
**FancyLinux-Silver** is the earlier desktop without a model, and
**FancyLinux-Dock** is the Dusk preview.
The development PC also has **FancyLinux-Desktop** with the stock Plasma
task manager and **FancyLinux-Live** with the welcome demo. Each guest has a
virtual DVD, no hard disk and no network adapter. Changes disappear at power
off, including notes and summaries. Leave the default boot entry selected
and wait for the Plasma desktop.

### Try the offline assistant

1. Pick **Summarize a note** in the launcher. The first run uses a copy of
   [Studio handoff.md](../live/Studio%20handoff.md) in the guest's Documents
   folder. Click the filename to open the original in Kate.
2. Click **Summarize**. The first run loads the model from the virtual DVD.
   **Stop** cancels inference. **Esc** returns to the launcher.
3. Check that the summary includes the trailer decision and who owns the
   edit and captions. Click **Open summary** to inspect the Markdown file in
   Kate. It's in `Documents/Harness/Summaries` and includes a link to the
   source. Verification checks the saved text and the source. Review factual
   accuracy yourself.
4. Click **Choose note…** for another local UTF-8 `.txt` or `.md` file.
   The preview accepts up to 1,600 UTF-8 bytes. Longer notes trigger an
   explanation before inference. The model runs on one CPU thread and
   unloads after every request.

The [note picker](../live/NotePicker.qml) opens at Home. Click a sidebar
location or double-click a folder. Switch between icons and a list beside
the search field. **Ctrl + F** searches names in the current folder,
**Ctrl + H** toggles hidden entries, **Alt + Up** goes up one level and
**Alt + Left** or **Alt + Right** navigates history. Select a note and
press **Enter** to preview it. Press **Enter** again to summarize it.

### Try the desktop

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
  surface. The launcher, note picker and dock use crops of the bundled wallpaper at the
  primary screen's resolution. Switching scenes in the launcher refreshes the
  crops. The launcher also requests blur from KWin where supported. The software
  fallback has no access to the contents of other windows. The picker uses
  a centered wallpaper crop even if you move it.
- [Session setup](../live/start-session.sh) applies first-login defaults and
  keeps the original applications' desktop IDs for the task manager.
- The [Qt Quick interface](../live/fancy-welcome.qml) calls a
  [PyQt backend](../live/welcome.py). App searches match desktop entries.
  Typed text never becomes a shell command.
- The [note panel](../live/NotePane.qml) sends a selected note to a
  [local subprocess](../live/summary.py) through standard input. The
  [inference code](../live/inference.py) limits the reply to 128 tokens.
  The [file handler](../live/notes.py) rechecks the note and verifies the
  saved summary. Repeating an identical result reuses the saved file.
  If you edit it, the next run preserves your version.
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

### Build with a model

After downloading the Kubuntu base, run these commands from the project
root in WSL for the Harness version. This can also be the only image you build.

```bash
bash scripts/prepare-assistant.sh
bash scripts/prepare-deepagents.sh
bash scripts/build-live.sh FancyLinux-Harness --assistant
```

The [preparation script](../scripts/prepare-assistant.sh) downloads the
[Qwen3 0.6B Q8_0 weights](https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/tree/23749fefcc72300e3a2ad315e1317431b06b590a)
and the [llama.cpp CPU runtime](https://github.com/ggml-org/llama.cpp/releases/tag/b13331).
It checks the pinned SHA-256 digests and stages the payload with both
licenses under `.local/assistant/`. This folder and all ISO files stay out
of Git. The build and the live session can run without a network after
preparation. The [agent preparation script](../scripts/prepare-deepagents.sh)
also downloads the pinned Python wheels for the [new chat interface](agents.md).
The image build needs `unzip` to stage them. The original Harness live
guest predates chat. Keep the model-free build available by omitting `--assistant`.

### Start a new guest

From PowerShell in the project root, choose the command for your build.
Use **Show** in VirtualBox Manager to open a headless guest.

```powershell
# Harness build
.\scripts\start-live.ps1 -Headless -Name FancyLinux-Harness -Image FancyLinux-Harness

# Default desktop build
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
