# System snapshots and recovery

[Overview](../README.md) · [Recovery command](../live/fancy-snapshot) · [Tests](../tests/test_recovery.py)

**Developer preview.** An encrypted dev2 installation passed the
[restore test](#acceptance-test) in VirtualBox. The automated unit tests
simulate Btrfs and mount operations. Keep a bootable USB and a verified
external backup of the secondary PC, including user files, the EFI system
partition and any separate boot partition.

## Before installation

Choose Btrfs for the root filesystem to use this feature. The command expects
a single filesystem with `@` mounted at `/` and `@home` mounted at `/home`.
Keep the package database, `/etc` and `/usr` on `@`. Use the no-swap option
for the initial test. An [active swapfile inside the root subvolume](https://btrfs.readthedocs.io/en/latest/Swapfile.html)
prevents Btrfs from snapshotting it. Ext4 installations need a separate backup
and recovery plan.

With LUKS, use a unique passphrase and keep a recovery copy in a safe place
away from the machine. Your Linux login password alone cannot unlock an
encrypted drive. A [LUKS header backup](https://man7.org/linux/man-pages/man8/cryptsetup-luksHeaderBackup.8.html)
is sensitive. An old header and a passphrase valid at the time can still
unlock the data after a passphrase change. Protect them separately.

## Before an update

Save work, close apps and finish pending package operations first. Run in
the installed system's terminal.

```bash
findmnt -no SOURCE,FSTYPE,FSROOT,UUID /
findmnt -no SOURCE,FSTYPE,FSROOT,UUID /home
sudo btrfs filesystem usage /
sudo fancy-snapshot create
sudo fancy-snapshot list
```

Record the filesystem UUID and the snapshot ID on another device. Watch free
space over time. Old snapshots retain changed blocks, and the preview never
prunes them automatically.

The command temporarily mounts Btrfs's top level and takes a read-only copy of
`@` under `.fancylinux-snapshots`. It checks that GRUB and fstab select the
root by name and takes the dpkg locks during creation. A rollback restores
system files, system passwords and installed packages to their earlier state.
Home files and settings remain at their current versions. Check their
compatibility with the earlier applications before rolling back.

The [Firefox snap](https://github.com/canonical/firefox-snap/blob/stable/snapcraft.yaml)
can expose `/usr/share/hunspell` under `/var/snap/firefox/common/host-hunspell`.
The command accepts that read-only, non-executable bind from the same
root subvolume. Other separate mounts under `/var` prevent snapshot creation.

[Btrfs snapshots](https://btrfs.readthedocs.io/en/latest/btrfs-subvolume.html)
exclude nested subvolumes and separate mounts. The command does not protect
the EFI partition, firmware, bootloader outside the root, encryption metadata
or other disks. An encrypted Kubuntu installation can have a separate ext4
`/boot`. Keep that partition mounted with its original `UUID=` entry in
`/etc/fstab` when creating a snapshot. Its fingerprint
excludes the separate EFI partition at `/boot/efi` and GRUB's mutable
`grubenv`. A kernel, driver or initramfs upgrade can change the other
files and prevent a system-only rollback. Keep a matching external boot
backup or a full disk image for that case.

## Restore from the live USB

1. Boot the matching FancyLinux USB in the live session. Disconnect unrelated
   data disks. Identify the secondary PC's intended disk and partitions by
   model, size and identifiers. Stop if uncertain. Close any file-manager
   views that mounted its filesystems.

   ```bash
   lsblk -o NAME,MODEL,SIZE,TYPE,FSTYPE,UUID,MOUNTPOINTS
   ```

2. For encryption, replace `LUKS-UUID` with the encrypted partition's UUID.
   [Unlock it](https://man7.org/linux/man-pages/man8/cryptsetup.8.html) and
   check the **inner Btrfs UUID** against your record. For an unencrypted
   partition, skip the unlock step.

   ```bash
   sudo cryptsetup open --type luks /dev/disk/by-uuid/LUKS-UUID fancy-recovery
   lsblk -f
   ```

3. Replace `BTRFS-UUID` with the target Btrfs filesystem UUID. Mount only its
   top level. These examples assume unused mount points under `/mnt`.

   ```bash
   sudo mkdir /mnt/fancy
   sudo mount -t btrfs -o subvolid=5,nodev,nosuid,noexec UUID=BTRFS-UUID /mnt/fancy
   sudo fancy-snapshot list --top /mnt/fancy
   ```

4. If the installed system uses a separate ext4 `/boot`, replace `BOOT-UUID`
   with that partition's UUID and mount it read-only. Leave the FAT EFI
   partition unmounted and close any other mounts of this boot partition.

   ```bash
   sudo mkdir /mnt/fancy-boot
   sudo mount -t ext4 -o ro,nodev,nosuid,noexec UUID=BOOT-UUID /mnt/fancy-boot
   ```

5. Replace `SNAPSHOT-ID` with the exact ID from the list. Omit
   `--boot /mnt/fancy-boot` from **both** commands if `/boot` lives on `@`.
   Preview first.

   ```bash
   sudo fancy-snapshot restore SNAPSHOT-ID --top /mnt/fancy --boot /mnt/fancy-boot
   ```

   If boot files have changed, stop. Recover from the matching external backup
   before proceeding. Check the target UUID and snapshot ID carefully. Only
   after deciding to replace the active root, run the confirmed command.

   ```bash
   sudo fancy-snapshot restore SNAPSHOT-ID --top /mnt/fancy --boot /mnt/fancy-boot --confirm BTRFS-UUID
   ```

   The tool creates a writable clone and exchanges its name with `@` in one
   [atomic rename](https://man7.org/linux/man-pages/man2/rename.2.html).
   It keeps the old root under `@before-…` and leaves the original read-only
   snapshot available. If an operation fails, inspect the printed result and
   subvolume names before retrying. Do not remove either copy.

6. Unmount only what you mounted. Omit the first line for internal `/boot`
   and the last line for unencrypted Btrfs. After successful unmounts and
   closing any mapping, shut down, remove the USB and boot the installed PC.

   ```bash
   sudo umount /mnt/fancy-boot
   sudo umount /mnt/fancy
   sudo cryptsetup close fancy-recovery
   ```

## Acceptance test

On 16 December 2026, [the dev2 VM passed a LUKS2 and Btrfs restore](images/preview-recovery.png).
After restoring the system snapshot, the marker written later under
`/etc` was gone. A file added to the user's home after the snapshot
survived. The installed system rebooted, unlocked and accepted the
user's login. This test covered a guest with an unchanged boot partition.

On a disposable VM, run the procedure first without encryption and then
with LUKS. After creating a snapshot, put a unique test file in `/etc` and
another in the test user's home directory. Confirm a preview changes
neither. After the confirmed rollback and reboot, the later `/etc` file
should be absent, the home file should remain and the original snapshot
should still be listed. Verify desktop login, Harness and package status.
Repeat with a changed external boot file and confirm the preview refuses
to proceed.
