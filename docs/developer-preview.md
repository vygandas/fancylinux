# FancyLinux Developer Preview

[Overview](../README.md) · [Workstation](workstation.md) · [Build on Linux](self-hosting.md) · [Recovery](recovery.md) · [Updates](packages.md)

The **secondary PC** runs FancyLinux on a Ryzen 7 2700X with 32 GB of RAM
and a GeForce RTX 2070 SUPER. You can [build on FancyLinux](self-hosting.md)
and test in a VM before installing on physical hardware.

## What's in this image

The hybrid ISO starts a live desktop with an **Install** action. It keeps
Kubuntu's Calamares installer, account creation and disk selection.
The installer uses a signed archive on the ISO for five core FancyLinux
packages and their Ubuntu dependencies. The workstation edition adds a
sixth package for development tools. The live user and
live session launcher stay on the media. The installed account belongs to
the sudo group. Automatic login is off by default.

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

This is a local development build. The media uses a disposable signing key.
Its checksum detects transfer errors. Verify the source of the ISO separately.
No public FancyLinux repository, production signing key or domain configuration
is included. [ArtCraft](artcraft.md) and other [planned apps](../TODO.md#preinstalled-apps)
are future additions.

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

A fresh offline dev5 installation, Secure Boot and sustained GPU performance
under a creative workload still need separate testing.

## Test in VirtualBox first

From the repository root on Windows, with the ISO and the matching
`.iso.sha256` file under `.local/iso/`, run the following in PowerShell.

```powershell
$guest = .\scripts\start-installer.ps1 -Name FancyLinux-Installer-check -Iso 'FancyLinux-0.1.0~dev5.iso'
$guest
```

This checks the digest and creates a fresh headless EFI VM with one empty
64 GiB VDI, 8 GiB of RAM, no network and no shared folders. Choose a new
name for every run. Use VirtualBox's **Show** action to use it interactively.
The [Linux workflow](self-hosting.md#test-installation-and-first-boot) uses
QEMU. Both tests keep the installer away from physical storage.

## Prepare the secondary PC

1. Back up the secondary PC and check that you can restore the backup.
   Have a separate recovery drive ready. Use a spare SSD and disconnect any
   other data drives before installation. Verify the ISO digest against
   the build record. Use only a `FancyLinux-<version>.iso` created by
   [build-installer.sh](../scripts/build-installer.sh).
2. Write the full image with a USB imaging utility to an expendable stick
   with enough capacity. The current build fits on an 8 GB stick. Imaging
   erases that stick. Check the target by model and capacity before writing.
3. On the secondary PC, use the one-time UEFI boot menu and select the
   USB stick. Choose **Try or Install FancyLinux Developer Preview**.
   If the display stays black, retry with **FancyLinux (safe graphics)**.
   Check the display, keyboard, mouse, storage and network hardware in the
   live desktop. Disconnect networking to test the offline path.
4. Choose **Install**, check language and keyboard, and use the normal package
   selection. Check the destination SSD by model and size again. Only use
   whole-disk erase on an empty or backed-up drive you intend to replace.
   Stop if you cannot identify the target.
5. For [snapshot recovery](recovery.md), use Btrfs with no swap.
   Choose encryption to enable LUKS2 for the data volume. Keep its unique
   passphrase somewhere safe off-device. EFI and the separate boot partition
   remain unencrypted. Create your own account with a different password.
   Review the final list of disk changes before confirming.
6. Remove installation media when prompted and start from the SSD. The
   first entry on the installed boot menu can say **Kubuntu GNU/Linux**.
   Some installer slides and the boot logo also retain Kubuntu branding.
   Verify unlock, login, screen lock and restart. Keep the USB for recovery.

## First boot and updates

Run `fancy-check` in Konsole for a read-only summary of the installed
packages, boot mode, encryption, snapshot layout and driver visibility.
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

- **Harness → Chat** works offline with Qwen3 0.6B. Test a new chat, an agent
  handoff and a reboot with persistent preferences.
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
