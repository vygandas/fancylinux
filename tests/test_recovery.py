"""Exercise the recovery guardrails with simulated Btrfs and mount data only."""

import contextlib
import importlib.machinery
import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch, call


path = Path(__file__).resolve().parents[1] / "live/fancy-snapshot"
loader = importlib.machinery.SourceFileLoader("fancy_snapshot", str(path))
recovery = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(recovery)

FSID = "9a991b8c-9008-4611-9af7-d730389e7789"
BOOTID = "22222222-3333-4444-5555-666666666666"
SNAP = "20261216T100030Z-a1b2c3d4"
CMDLINE = "quiet rootflags=subvol=@ splash"


def row(path, fsroot="/", fsid=FSID, fs="btrfs", options="rw"):
    return {"target": str(path), "fstype": fs, "fsroot": fsroot, "uuid": fsid, "vfs-options": options}


class SnapshotTests(unittest.TestCase):
    def setUp(self):
        # Even if the code later bypasses our run() mock it cannot issue commands here.
        self.enterContext(patch.object(subprocess, "Popen", side_effect=AssertionError("real subprocess")))
        self.run = self.enterContext(patch.object(recovery, "run", return_value="ro=true"))
        self.enterContext(patch("builtins.print"))
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.table = [row("/", "/@"), row("/home", "/@home"), row("/run", "/", None, "tmpfs")]

    def test_flat_btrfs_supports_internal_or_separate_boot(self):
        self.assertEqual(recovery.installed(self.table, CMDLINE), (FSID, None))
        self.table += [row("/boot", "/", BOOTID, "ext4"), row("/boot/efi", "/", "abcd", "vfat")]
        self.assertEqual(recovery.installed(self.table, "rootflags=subvol=/@"), (FSID, BOOTID))

    def test_only_allows_the_readonly_firefox_dictionary_bind_from_root(self):
        bind = row("/var/snap/firefox/common/host-hunspell", "/@/usr/share/hunspell",
                   options="ro,noexec,noatime")
        self.assertEqual(recovery.installed(self.table + [bind], CMDLINE), (FSID, None))
        for change in ({"target": "/var/snap/firefox/common"},
                       {"fsroot": "/@home/usr/share/hunspell"}, {"fstype": "ext4"},
                       {"uuid": BOOTID}, {"vfs-options": "rw,noexec"}, {"vfs-options": "ro"}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                recovery.installed(self.table + [bind | change], CMDLINE)

    def test_rejects_unsuitable_roots_before_any_changes(self):
        for table, command in (
            ([row("/", "/", FSID, "ext4")], CMDLINE),
            (self.table[:1], CMDLINE),
            ([self.table[0], row("/home", "/@home", BOOTID)], CMDLINE),
            (self.table + [row("/var/lib/dpkg", "/@var")], CMDLINE),
            (self.table + [row("/boot", "/bind", BOOTID, "ext4")], CMDLINE),
            (self.table + [row("/boot", "/", BOOTID, "ext4")] * 2, CMDLINE),
            (self.table, "quiet rootflags=subvolid=286"),
            (self.table, "rootflags=subvol=@home"),
            (self.table, "rootflags=subvol=@,subvolid=260"),
        ):
            with self.subTest(table=table, command=command), self.assertRaises(ValueError):
                recovery.installed(table, command)
        self.run.assert_not_called()

    def test_failed_unmount_does_not_remove_contents(self):
        top = self.root / "simulated-mount"
        top.mkdir()
        (top / "sentinel").write_text("still here")
        error = subprocess.CalledProcessError(1, "umount")
        self.run.side_effect = [None, error]
        with patch.object(tempfile, "mkdtemp", return_value=str(top)), \
                patch.object(recovery, "mounts", return_value=[row(top)]), \
                patch.object(Path, "is_mount", return_value=True), \
                patch.object(recovery, "require_dir"), self.assertRaises(subprocess.CalledProcessError):
            with recovery.top_level(FSID):
                pass
        self.assertEqual((top / "sentinel").read_text(), "still here")
        self.assertEqual(self.run.call_args, call("/usr/bin/umount", top))

    def test_requires_named_subvolumes_in_fstab(self):
        (self.root / "etc").mkdir()
        (self.root / "usr/share/fancylinux").mkdir(parents=True)
        fstab = self.root / "etc/fstab"
        contents = "UUID=f / btrfs defaults,subvol=/@ 0 0\nUUID=f /home btrfs subvol=@home 0 0\n"
        with patch.object(recovery, "subvolume"):
            fstab.write_text(contents)
            recovery.check_root(self.root)
            with self.assertRaises(ValueError):
                recovery.check_root(self.root, BOOTID)
            fstab.write_text(contents + f"UUID={BOOTID} /boot ext4 defaults 0 2\n")
            recovery.check_root(self.root, BOOTID)
            with self.assertRaises(ValueError):
                recovery.check_root(self.root, FSID)
            with self.assertRaises(ValueError):
                recovery.check_root(self.root)
            fstab.write_text(contents.replace("subvol=/@", "subvolid=258,subvol=@"))
            with self.assertRaises(ValueError):
                recovery.check_root(self.root)

    def test_boot_digest_tracks_kernels_and_link_targets_but_ignores_grubenv(self):
        (self.root / "grub").mkdir()
        kernel = self.root / "vmlinuz"
        kernel.write_bytes(b"kernel")
        before = recovery.boot_digest(self.root)
        (self.root / "grub/grubenv").write_bytes(b"success")
        self.assertEqual(recovery.boot_digest(self.root), before)
        kernel.write_bytes(b"changed")
        self.assertNotEqual(recovery.boot_digest(self.root), before)
        kernel.write_bytes(b"kernel")
        (self.root / "linux").symlink_to("vmlinuz")
        self.assertNotEqual(recovery.boot_digest(self.root), before)

    def test_boot_digest_matches_with_or_without_the_separate_efi_partition(self):
        (self.root / "efi").mkdir()
        offline = recovery.boot_digest(self.root)
        (self.root / "efi/EFI").mkdir()
        (self.root / "efi/EFI/shimx64.efi").write_bytes(b"separate partition")
        self.assertEqual(recovery.boot_digest(self.root), offline)
        (self.root / "grub/efi").mkdir(parents=True)
        (self.root / "grub/efi/module.mod").write_bytes(b"on the boot partition")
        self.assertNotEqual(recovery.boot_digest(self.root), offline)

    def test_offline_means_usb_and_no_other_mount_of_target(self):
        top = Path("/mnt/fancy")
        table = [row("/", "/", None, "overlay"), row(top)]
        with patch.object(recovery, "require_dir"), patch.object(Path, "is_file", return_value=True):
            self.assertEqual(recovery.offline(top, table), FSID)
            for extra in [row("/media/disk", "/@"), row("/mnt/fancy/boot", "/", BOOTID, "ext4")]:
                with self.assertRaises(ValueError):
                    recovery.offline(top, table + [extra])
            with self.assertRaises(ValueError):
                recovery.offline(top, self.table)
            with self.assertRaises(ValueError):
                recovery.offline(top, [table[0], row(top, "/@")])
            with self.assertRaises(ValueError):
                recovery.offline(Path("/"), table)
        self.run.assert_not_called()

    def test_create_stores_read_only_snapshot_and_boot_fingerprint(self):
        with patch.object(recovery, "check_root"), patch.object(recovery, "require_dir"), \
                patch.object(recovery, "package_guard", return_value=contextlib.nullcontext()), \
                patch.object(recovery, "boot_digest", return_value="hash"), \
                patch.object(recovery, "stamp", return_value=SNAP):
            recovery.create(self.root, FSID, BOOTID)
        entry = self.root / recovery.STORE / SNAP
        self.assertEqual(self.run.call_args_list[0],
                         call("/usr/bin/btrfs", "subvolume", "snapshot", "-r", "/", entry / "root"))
        self.assertEqual(json.loads((entry / "record.json").read_text()),
                         {"filesystem": FSID, "boot": BOOTID, "digest": "hash"})

    def setup_restore(self, boot=None):
        self.enterContext(patch.object(recovery, "offline", return_value=FSID))
        self.enterContext(patch.object(recovery, "require_dir"))
        self.enterContext(patch.object(recovery, "subvolume"))
        self.enterContext(patch.object(recovery, "check_root"))
        self.enterContext(patch.object(recovery, "stamp", return_value=SNAP))
        entry = self.root / recovery.STORE / SNAP
        entry.mkdir(parents=True)
        (entry / "record.json").write_text(json.dumps(
            {"filesystem": FSID, "boot": boot, "digest": "hash" if boot else None}))
        return entry / "root"

    def test_recovery_requires_matching_boot_uuid_digest_and_readonly_mount(self):
        self.setup_restore(BOOTID)
        boot = Path("/mnt/boot")
        with patch.object(recovery, "boot_digest", return_value="different"):
            for table, location in (
                ([], None), ([row(boot, "/", BOOTID, "ext4", "ro")], boot),
                ([row(boot, "/", BOOTID, "ext4", "rw")], boot),
                ([row(boot, "/", FSID, "ext4", "ro")], boot),
            ):
                with self.subTest(table=table), self.assertRaises(ValueError):
                    recovery.restore(self.root, table, SNAP, location, FSID)
        self.assertTrue(all(c.args[1] == "property" for c in self.run.call_args_list))

    def test_offline_boot_digest_requires_only_the_original_boot_partition(self):
        self.setup_restore(BOOTID)
        boot = Path("/mnt/boot")
        table = [row(boot, "/", BOOTID, "ext4", "ro")]
        with patch.object(recovery, "boot_digest", return_value="hash") as digest:
            for other in (row(boot / "efi", "/", "abcd", "vfat"),
                          row("/media/other", "/", BOOTID, "ext4")):
                with self.subTest(other=other), self.assertRaises(ValueError):
                    recovery.restore(self.root, table + [other], SNAP, boot, None)
            digest.assert_not_called()
            recovery.restore(self.root, table, SNAP, boot, None)
            digest.assert_called_once_with(boot)

    def test_offline_restore_dry_run_and_confirmation_guard(self):
        self.setup_restore()
        recovery.restore(self.root, [], SNAP, None, None)
        with self.assertRaises(ValueError):
            recovery.restore(self.root, [], SNAP, None, BOOTID)
        with self.assertRaises(ValueError):
            recovery.restore(self.root, [], "../etc", None, FSID)
        self.run.return_value = "ro=false"
        with self.assertRaises(ValueError):
            recovery.restore(self.root, [], SNAP, None, FSID)
        self.assertTrue(all(c.args[1] == "property" for c in self.run.call_args_list))

    def test_restore_keeps_both_roots_and_never_touches_home(self):
        snap = self.setup_restore()
        recovery.restore(self.root, [], SNAP, None, FSID)
        clone = self.root / ("@before-" + SNAP)
        self.assertEqual(self.run.call_args_list[1:], [
            call("/usr/bin/btrfs", "subvolume", "snapshot", snap, clone),
            call("/usr/bin/sync", "-f", self.root),
            call("/usr/bin/mv", "--exchange", "--no-copy", "--no-target-directory", "--", clone, self.root / "@"),
            call("/usr/bin/sync", "-f", self.root),
        ])

    def test_failed_clone_never_switches_root(self):
        self.setup_restore()
        self.run.side_effect = ["ro=true", subprocess.CalledProcessError(1, "btrfs")]
        with self.assertRaises(subprocess.CalledProcessError):
            recovery.restore(self.root, [], SNAP, None, FSID)
        self.assertEqual(self.run.call_count, 2)
