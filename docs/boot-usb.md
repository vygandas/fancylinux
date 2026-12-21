# Boot FancyLinux from USB

The Developer Preview starts a temporary KDE Plasma desktop on a 64-bit
Intel or AMD PC. You can try it offline and shut down without installing.
For a first install, use a spare drive or a disposable VM in
[QEMU](self-hosting.md#test-installation-and-first-boot) or
[VirtualBox](developer-preview.md#test-in-virtualbox-first). The project's
installer VMs use 8 GiB of RAM and a 64 GiB disk. The dev7 installer
checks for at least 4 GiB of RAM and 32 GiB of disk space. Allow more
room for projects, recordings and optional models.

## Get an installer ISO

For dev7, [build locally](self-hosting.md) for Desktop (`make installer`)
or [Workstation](workstation.md) (`make workstation`). Find the image and
checksum in `.local/iso/`. GitHub builds verify the media with uploads
off by default. See the [ArtCraft redistribution notes](artcraft.md#updates-and-redistribution).

If a trusted build has an artifact, sign in to GitHub and open [Installer images](https://github.com/vygandas/fancylinux/actions/workflows/images.yml).
Choose a successful run on `main` for the edition you want. Check its commit
and note the ISO's SHA-256 digest in the run summary. If the run included
an upload, [download the ZIP under **Artifacts**](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)
and extract it on your computer. The artifact name includes the edition
and commit. The ISO filename alone does not distinguish the two editions.

Artifacts expire after one day.

Use the versioned `FancyLinux-<version>.iso`. The Kubuntu ISO is a build
input. The older [live test images](live-test.md) are for desktop experiments
and cannot install the FancyLinux customization.

## Verify the ISO

Keep the ISO and its matching `.iso.sha256` file together in a folder with
no other images. Open a terminal there and use the command for your system.

| System | Command | Expected result |
| --- | --- | --- |
| Linux | `sha256sum --check FancyLinux-*.iso.sha256` | The ISO filename followed by `OK` |
| macOS | `shasum -a 256 -c FancyLinux-*.iso.sha256` | The ISO filename followed by `OK` |
| Windows PowerShell | `Get-FileHash .\FancyLinux-*.iso -Algorithm SHA256` | The hash matches the first 64 characters of the checksum file, ignoring case |

For a GitHub build, also compare the digest in the checksum file with the
one in the run summary. **Stop if either check fails.** Download both files
again or rebuild the image.
The checksum detects corruption. Each build uses a fresh signing key for its
offline packages, so even builds of the same version can differ. Only use
images from a source you trust.

## Write the USB stick

> [!WARNING]
> Flashing erases the entire selected drive. Back up the stick and unplug
> other external drives, especially your backup drive.

1. Use a USB stick larger than the ISO. A 16 GB stick gives recent builds
   room to spare. Keep the ISO on your computer.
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
   to open Dolphin and explore the live desktop. OBS, [ArtCraft](artcraft.md)
   and the extra Workstation tools become available after installation.

![Live desktop with Install and Harness in the top bar](images/preview-live.png)

**Just trying it out?** Shut down and remove the stick. Files saved in
the live user's home folder disappear when the session ends.

If the USB is missing from the boot menu, check that you flashed the
extracted FancyLinux ISO, try another port and restart with the stick
inserted. If you see a stock Kubuntu installer without the FancyLinux
desktop, check that you selected the rebuilt ISO instead of the base image.

## Install on a spare drive

> [!WARNING]
> This step can erase the computer's internal disk. Check that you can
> restore your backup, disconnect unrelated drives and leave the installer
> USB in place. These steps assume an empty target drive.

1. Choose **Install** in the top bar. Set your language, location and
   keyboard layout. Select **Normal installation**. You can continue past
   the [offline warning](images/preview-installer.png).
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
changing anything. Press **Super + Space** and search for PhotoCraft.
On Workstation, run `fancy-code --check` to test the local model.
See [first boot and updates](developer-preview.md#first-boot-and-updates)
for GPU checks and offline updates.
