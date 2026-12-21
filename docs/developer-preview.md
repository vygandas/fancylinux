# FancyLinux Developer Preview

[Overview](../README.md) · [Workstation](workstation.md) · [Build on Linux](self-hosting.md) · [Recovery](recovery.md) · [Updates](packages.md)

For a first boot, follow the [USB and installation guide](boot-usb.md)
or try the installer in [QEMU](self-hosting.md#test-installation-and-first-boot)
or [VirtualBox](#test-in-virtualbox-first). The results below cover specific
preview builds. The physical test PC has a Ryzen 7 2700X, 32 GB of RAM
and a GeForce RTX 2070 SUPER.

## What's in this image

The hybrid ISO starts a live desktop with an **Install** action. It keeps
Kubuntu's Calamares installer, account creation and disk selection.
Both dev8 editions carry five core FancyLinux packages and their Ubuntu
dependencies in a signed archive. Workstation adds `fancylinux-devtools`.
The live user and live session launcher stay on the media. The installed
account belongs to the sudo group. Automatic login is off by default.

**Dev8** provides [Desktop and Workstation downloads](https://github.com/vygandas/fancylinux/releases/tag/v0.1.0-dev8).
Use [Python 3 to prepare the ISO](boot-usb.md#get-an-installer-iso) on
Linux, macOS or Windows. The desktop, Qwen3, OBS and Workstation tools
install offline. A fresh dev8 install and Secure Boot still need testing.

[ArtCraft setup](artcraft.md) tries to download Studio, Launcher and all
17 Crafting Apps from the official signed APT repository during installation.
The ISO includes the helper and WebKitGTK runtime. If the download is
deferred, connect after booting from disk and choose **Install ArtCraft**
or run `sudo fancy-install-artcraft`. Generation in Studio may require an
account, an internet connection and credits. You can also
[add the suite to an older installation](artcraft.md#add-the-suite-to-an-older-installation).

## Earlier images

**Dev7** carried all 19 ArtCraft packages in the signed archive on the
USB. The [dev7 checks](#dev7-checks-on-21-december-2026) apply to those
specific builds.

**Dev6** introduced [Workstation terminal defaults](workstation.md#workstation-defaults-in-dev6),
extra OBS plugins and a [new recording layout](obs.md#recording-projects).
For a new build, use its own checksum. The digests below refer to earlier
builds on the development machine.

**Workstation dev5** is `FancyLinux-0.1.0~dev5.iso` (6,713,180,160 bytes).
The local 16 December build has SHA-256
`7283337d58e1c78c70a15aae9f1732a5c6d92d478d8b8fc1e78c23dccf4fd608`.
Both editions install [OBS Studio and three filters](obs.md) offline.

**Workstation dev4** is `FancyLinux-0.1.0~dev4.iso` (6,704,922,624 bytes).
The local 16 December build has SHA-256
`13e1be542d40fab2ebcc9ea45c8c6e81244d1b44e633fb43618a17733a62f411`.
Both editions include Mesa NVK, NVIDIA firmware and the CPU and Vulkan
runners. Harness detects usable NVIDIA cards through Vulkan. No driver
switch or network request is needed on supported hardware.

The workstation edition adds
Git, Git LFS, GitHub CLI, Python 3, build-essential, Docker Engine,
Compose v2 and Buildx. Node 24.24.0 comes with npm, Corepack, pnpm 10.33.0
and Yarn 1.22.22. **OpenCode (local)** uses OpenCode 1.19.6 with the
selected Harness model. See [workstation setup](workstation.md) and
[project requirements](project-toolchains.md).

**Earlier USB build** · `FancyLinux-0.1.0~dev3.iso` is 6,705,512,448 bytes. Its SHA-256 is
`986e6c59cd186e34072e6e0472c5d8b7baa38326e07fcc8be0874691e091b80e`.
This identifies one build. Rebuilding creates a fresh signing key and a
different image digest.

The dev3 USB uses [source commit 6c35834](https://github.com/vygandas/fancylinux/commit/6c358340eabfccf1e106daa3b73b090a92bbce64).
To check that image from the checkout, run
`make smoke-workstation VERSION=0.1.0~dev3` with the original ISO and cached base.

Run `fancy-get-communications both "$HOME/Downloads"` to download and
verify the vendor packages with the [Slack and Discord helper](communications.md).
The clients require separate installation and online sign-in.

See the [live desktop](images/preview-live.png) and the
[offline installer](images/preview-installer.png) running in VirtualBox.

These are development builds. The media uses a disposable signing key.
Its checksum detects transfer errors. Verify the source of the ISO separately.
The installer includes no public FancyLinux update repository or production
signing key. See the [remaining packaging work](../TODO.md#preinstalled-apps).

## Dev7 checks on 21 December 2026

The [Desktop build](https://github.com/vygandas/fancylinux/actions/runs/50743006838)
and [Workstation build](https://github.com/vygandas/fancylinux/actions/runs/50743010176)
both passed. Each checked BIOS and UEFI boot entries and verified all
19 ArtCraft packages from its finished ISO. Desktop also passed the signed
install and upgrade tests. Workstation verified its 123-package offline
install plan and ran the developer tools.

A local Workstation build from [bccf649](https://github.com/vygandas/fancylinux/commit/bccf6494afd7f97fc674aa436a0aec2b9d816ecd)
produced a 9,015,721,984-byte ISO. The
[dev7 ArtCraft check](https://github.com/vygandas/fancylinux/blob/bccf6494afd7f97fc674aa436a0aec2b9d816ecd/tests/smoke-artcraft.sh)
verified each pinned release, its executables and its desktop entry.
QEMU with OVMF reached the FancyLinux GRUB menu with
this ISO attached as a read-only USB drive and no network or other disks.

These checks did not cover a fresh installation, launching the editors
or Secure Boot. Use the checksum supplied with your own build.

## What we verified on 16 December 2026

| Test | Result |
| --- | --- |
| Offline installation | [Calamares completed](images/preview-finished.png) using the dev1 ISO and one blank virtual disk. Normal installation, LUKS2, Btrfs, no swap and a personal password were selected. |
| Boot and login | With the DVD removed, the VM asked for the encryption passphrase and then the account password. Plasma locked and unlocked again. |
| First desktop | [Harness answered a question](images/preview-chat.png) with the network adapter disabled. Inference used the CPU. |
| Offline upgrade | [APT upgraded the desktop and Harness](images/preview-upgrade.png) from dev1 to dev2 with 28.4 MB of packages. The model and SDK versions stayed unchanged. |
| Installer and upgrade parity | All four packages extracted from the dev2 ISO matched the dev2 update archive byte for byte. |
| Installed checks | [fancy-check and snapshot creation](images/preview-check.png) confirmed UEFI, an encrypted mapping and separate Btrfs root and home subvolumes. |
| Encrypted recovery | [Restoring the dev2 snapshot](images/preview-recovery.png) removed a later marker in `/etc` and preserved a later home file. Reboot, unlock and login passed. |
| Workstation dev3 ISO | The [offline package test](../tests/smoke-workstation.sh) verified the signed archive, resolved and checked all 52 packages in the install plan, and ran version checks for Node tools, OpenCode and both CPU and Vulkan model servers. |
| Workstation installation | [Calamares completed dev3](images/workstation-install.png) on a fresh VirtualBox guest with no network. This test used normal installation, unencrypted Btrfs, no swap and a 64 GiB virtual disk. |
| Workstation first boot | [Installed account checks](images/workstation-check.png) confirmed all five packages, UEFI, separate Btrfs root and home subvolumes and an active Docker service. Harness opened on the first login with the virtual DVD removed. |
| Local development | [The new user ran the developer tools](images/workstation-tools.png) in Konsole. With the network adapter disabled, `fancy-code --check` returned a real reply through OpenCode and Qwen3 0.6B on CPU. |
| Workstation updates | All five FancyLinux packages in the dev3 ISO matched the separately built update archive byte for byte. Simulated updates selected the developer package only for an existing workstation installation. |
| USB transfer | The full 6,705,512,448-byte readback from a 32 GB SanDisk matched the dev3 SHA-256 above. |
| Physical workstation | The dev3 installation booted from the encrypted NVMe drive with UEFI, LUKS2 and separate Btrfs root and home subvolumes. The desktop, Harness and developer packages upgraded to dev4. |
| NVIDIA acceleration | On the RTX 2070 SUPER, `fancy-gpu-test` verified 29/29 Qwen3 0.6B layers on the GPU with Mesa NVK 26.2.4. The installed Harness chat worker and OpenCode both answered on Vulkan0. The forced CPU path also answered. |
| Qwen3 0.6B speed | One [512-token comparison](../tests/benchmark-gpu.py) measured 162.89 tokens/s on Vulkan and 35.80 on CPU. Including startup, the runs took 5.02 and 15.66 seconds respectively. Plasma's GPU sensor stayed at zero even during verified GPU execution. |
| Workstation dev4 ISO | The signed 52-package offline plan and binary checks passed. All five FancyLinux packages matched the update archive. The GPU check also passed using the base image's Mesa 26.0.8 NVK library with the running PC's kernel. |
| Workstation dev5 ISO | The signed 64-package offline plan passed. All six FancyLinux packages matched the update archive. OBS loaded all three filters and produced separate desktop and camera files with synthetic inputs. |

Sustained GPU performance under a creative workload still needs separate testing.

## Test in VirtualBox first

For a [local build](self-hosting.md#make-the-installer), place the ISO
and matching `.iso.sha256` file under `.local/iso/`. From the repository
root on Windows, run the following in PowerShell.

```powershell
$guest = .\scripts\start-installer.ps1 -Name FancyLinux-Installer-check -Iso 'FancyLinux-0.1.0~dev8.iso'
$guest
```

This checks the digest and creates a fresh headless EFI VM with one empty
64 GiB VDI, 8 GiB of RAM, no network and no shared folders. Choose a new
name for every run. Use VirtualBox's **Show** action to use it interactively.
The [Linux workflow](self-hosting.md#test-installation-and-first-boot) uses
QEMU. Both tests keep the installer away from physical storage.

## Prepare the secondary PC

Follow the [USB guide](boot-usb.md) to verify the matching checksum,
write and validate the stick, test the live session and install on a spare
drive. Back up the PC first and keep a separate recovery drive available.

## First boot and updates

Run `fancy-check` in Konsole for a read-only summary of the installed
core packages, boot mode, encryption, snapshot layout and driver visibility.
The command does not contact the network. For the raw package and mount
details use these commands.

```bash
dpkg-query -W 'fancylinux-*'
findmnt -no FSTYPE,FSROOT /
findmnt -no FSTYPE,FSROOT /home
```

For Btrfs expect `/@` and `/@home`. Check [snapshot creation and recovery](recovery.md)
in a disposable guest before depending on it. A snapshot on this disk cannot
recover from a failed SSD. Keep an independent backup.

- **ArtCraft** users can [check all 19 installed versions](artcraft.md#check-the-installed-versions)
  after online setup. Try creating a project in PhotoCraft, saving it
  and reopening it offline.
- **Workstation** users can run `fancy-code --check` for one offline reply
  in a temporary project. Use `fancy-code` in a checkout to start a local
  session. The [workstation guide](workstation.md) lists the tool checks.
- **Updates** reads the local APT cache. Open Discover to refresh and review
  Ubuntu updates. A restart may be needed. The [package guide](packages.md)
  covers the future public channel. For today's builds use a
  [signed offline update](offline-updates.md).
- **Updates → Test GPU** or `fancy-gpu-test` runs a short offline inference
  and checks for actual GPU layer placement. If you need a different driver,
  **Updates → Driver Manager** opens Kubuntu's driver tool. A download may
  require internet access. Follow any signing or enrollment prompts and
  test again after restarting.
- **Harness → Models** shows available memory. Start with the
  [optional 4B model](model-packs.md) and check [Automatic](agents.md#how-automatic-chooses)
  before trying 8B. Repeat while recording or editing to measure the effect
  of other GPU workloads. Record the card, free VRAM, response time and
  stability. VirtualBox cannot verify the physical GPU.
