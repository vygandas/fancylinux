# Boot FancyLinux from USB

The Developer Preview starts a temporary KDE Plasma desktop on a 64-bit
Intel or AMD PC. You can try it offline and shut down without installing.
For a first install, use a spare drive or a disposable VM in
[QEMU](self-hosting.md#test-installation-and-first-boot) or
[VirtualBox](developer-preview.md#test-in-virtualbox-first). The project's
installer VMs use 8 GiB of RAM and a 64 GiB disk. The dev8 installer
checks for at least 4 GiB of RAM and 32 GiB of disk space. Allow more
room for projects, recordings and optional models.

## Get an installer ISO

Use a computer with **Python 3** and about **16 GiB of free disk space**.
You can prepare the ISO on Linux, macOS or Windows without installing
Linux build tools.

1. Open [FancyLinux dev8](https://github.com/vygandas/fancylinux/releases/tag/v0.1.0-dev8)
   on [GitHub Releases](https://github.com/vygandas/fancylinux/releases).
   Under **Assets**, download both files for [one edition](../README.md#choose-an-edition).
   Save them in a new folder on your computer.

   | Edition | Python application | Checksums |
   | --- | --- | --- |
   | Desktop | `FancyLinux-0.1.0-dev8-desktop-amd64.pyz` | `FancyLinux-0.1.0-dev8-desktop-amd64.sha256` |
   | Workstation | `FancyLinux-0.1.0-dev8-workstation-amd64.pyz` | `FancyLinux-0.1.0-dev8-workstation-amd64.sha256` |

2. **Verify the Python application before running it.** Open a terminal
   in that folder and run the command for your system.

   | System | Command |
   | --- | --- |
   | Linux | `sha256sum FancyLinux-*.pyz` |
   | macOS | `shasum -a 256 FancyLinux-*.pyz` |
   | Windows PowerShell | `Get-FileHash .\FancyLinux-*.pyz -Algorithm SHA256` |

   Open the `.sha256` file in a text editor. It lists separate hashes for
   the application and the ISO. Compare all 64 characters of your result
   with the **`.pyz` line**, ignoring letter case. **Stop if they differ.**

3. Run the verified application as your regular user. These commands
   use **Workstation**. For **Desktop**, replace `workstation` with `desktop`.

   | System | Command |
   | --- | --- |
   | Linux or macOS | `python3 FancyLinux-0.1.0-dev8-workstation-amd64.pyz` |
   | Windows PowerShell | `py -3 FancyLinux-0.1.0-dev8-workstation-amd64.pyz` |

   The application downloads the original Kubuntu 26.04.1 image from
   upstream. If you already have `kubuntu-26.04.1-desktop-amd64.iso`,
   place it in the same folder before running the command to reuse it.
   The application creates and verifies a matching `FancyLinux-*.iso`
   beside the `.pyz` file. **Use that FancyLinux ISO to flash the USB.**

You can also [build locally on Linux](self-hosting.md#make-the-installer)
for Desktop (`make installer`) or Workstation (`make workstation`). Find
the image and checksum in `.local/iso/`. The older [live test images](live-test.md)
are for desktop experiments and cannot install the FancyLinux customization.

## Verify the ISO

Run the command for your system in the folder containing the finished
FancyLinux ISO.

| System | Command |
| --- | --- |
| Linux | `sha256sum FancyLinux-*.iso` |
| macOS | `shasum -a 256 FancyLinux-*.iso` |
| Windows PowerShell | `Get-FileHash .\FancyLinux-*.iso -Algorithm SHA256` |

For a release download, compare the 64-character result with the **`.iso`
line** in your edition’s `.sha256` file and the final ISO digest in the
release notes. Ignore letter case. For your own build, compare it with
the first 64 characters of the matching `.iso.sha256` file. Local builds
use fresh signing keys and can have different hashes even for the same version.

**Stop if the hashes differ.** Download the files again or rebuild the image.
Only use images from a source you trust.

## Write the USB stick

> [!WARNING]
> Flashing erases the entire selected drive. Back up the stick and unplug
> other external drives, especially your backup drive.

1. Use a 16 GB USB stick or larger. Keep the ISO on your computer.
2. Open [Etcher](https://etcher.io/) on Linux, Windows or macOS. Select the
   `.iso` file as the image. Simply copying the file onto the stick won't
   make it bootable.
3. Choose the stick as the target and double-check its model and capacity.
   If you're unsure which device it is, stop and unplug it to see which
   entry disappears.
4. Choose **Flash!** and wait for writing and validation to finish. Eject
   the stick safely. Dismiss any prompts to format it.

## Try the live desktop

1. Plug the stick into the test PC and start it. Open the one-time boot
   menu using the key shown at startup. Select the **UEFI** entry for the
   USB stick. Secure Boot has yet to be verified on this preview.
2. Choose **Try or Install FancyLinux Developer Preview**. If the screen
   stays black, restart and choose **FancyLinux (safe graphics)**.
3. Test the display, keyboard, mouse and network adapter. Use **Super + Space**
   to open Dolphin and explore the live desktop. The installer places OBS
   and the extra Workstation tools on the target disk.

![Live desktop with Install and Harness in the top bar](images/preview-live.png)

**Just trying it out?** Shut down and remove the stick. Files saved in
the live user's home folder disappear when the session ends.

If the USB is missing from the boot menu, check that you flashed the
verified FancyLinux ISO, try another port and restart with the stick
inserted. If you see a stock Kubuntu installer without the FancyLinux
desktop, check that you selected the rebuilt ISO instead of the base image.

## Install on a spare drive

> [!WARNING]
> This step can erase the computer's internal disk. Check that you can
> restore your backup, disconnect unrelated drives and leave the installer
> USB in place. These steps assume an empty target drive.

1. For automatic [ArtCraft setup](artcraft.md), connect to the internet.
   The installer downloads all 19 apps from the official signed APT repository.
   You can also install FancyLinux offline and add ArtCraft later. Choose
   **Install** in the top bar. Set your language, location and keyboard layout.
   Select **Normal installation**. If offline, you can continue past the
   [network warning](images/preview-installer.png).
2. On **Partitions**, identify the spare drive by model and capacity.
   Choose **Erase disk** only if you intend to replace everything on that
   drive. Stop if the target is missing or ambiguous.
3. Choose **Btrfs** and **No swap** for [snapshot recovery](recovery.md).
   If you enable encryption, keep the passphrase safe off the computer.
   The EFI and separate boot partitions remain unencrypted.
4. Create your account with a separate login password. Check the target
   drive and partition changes again on **Summary** before confirming.
5. Restart when installation finishes. Remove the USB when prompted and
   boot from the installed drive. The boot entry may say **Kubuntu GNU/Linux**.

Unlock the disk if prompted, sign in and run `fancy-check` in a terminal.
It checks the installed packages, boot mode and storage layout without
changing anything. On Workstation, run `fancy-code --check` to test the local
model. See [first boot and updates](developer-preview.md#first-boot-and-updates)
for GPU checks and offline updates.

If you installed offline, connect to the internet. Choose **Install ArtCraft**
in the application menu or run `sudo fancy-install-artcraft`.
After setup, press **Super + Space** and search for PhotoCraft.
