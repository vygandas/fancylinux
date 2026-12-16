import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from live import updates
from live.inference import Accelerator


class UpdateTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.gpu = self.enterContext(patch.object(updates, "accelerator", return_value=None))

    def test_nvk_shows_the_device_used_by_harness_without_nvidia_smi(self):
        self.gpu.return_value = Accelerator("Vulkan0", "NVIDIA GeForce RTX 2070 SUPER (NVK TU104)",
                                            8 * 1024**3, 6 * 1024**3)
        with patch.object(updates, "_query") as query:
            self.assertEqual(updates._graphics(self.root),
                             (self.gpu.return_value.name, "Vulkan  ·  6.0 of 8.0 GiB VRAM free"))
            query.assert_not_called()

    def test_graphics_uses_real_driver_data_or_detects_unready_nvidia(self):
        with patch.object(updates, "_query", return_value="NVIDIA GeForce RTX 4080, 575.0, 16384"):
            self.assertEqual(updates._graphics(self.root),
                             ("NVIDIA GeForce RTX 4080", "Driver 575.0  ·  16.0 GiB VRAM"))
        with patch.object(updates, "_query", return_value=""):
            gpu = self.root / "0000:01:00.0"
            gpu.mkdir()
            (gpu / "vendor").write_text("0x10de\n")
            (gpu / "class").write_text("0x040300\n")
            self.assertIn("No NVIDIA", updates._graphics(self.root)[1])
            (gpu / "class").write_text("0x030000\n")
            self.assertIn("Driver status unavailable", updates._graphics(self.root)[1])

    def test_offline_and_unknown_network_are_distinct(self):
        with patch.object(updates, "_query", side_effect=["disconnected", "", "connected (local only)"]):
            self.assertEqual(updates._network(), "Offline")
            self.assertIn("unknown", updates._network())
            self.assertEqual(updates._network(), "Limited network")

    def test_package_counts_require_an_index_and_installed_versions(self):
        old, new = SimpleNamespace(ver_str="1"), SimpleNamespace(ver_str="2")
        packages = [
            SimpleNamespace(name="fancylinux-desktop", current_ver=old, next=new),
            SimpleNamespace(name="apt", current_ver=old, next=new),
            SimpleNamespace(name="kernel", current_ver=new, next=old),
            SimpleNamespace(name="firefox", current_ver=None, next=new),
        ]
        fake = SimpleNamespace(init=lambda: None, Cache=lambda _: SimpleNamespace(packages=packages),
                               DepCache=lambda _: SimpleNamespace(get_candidate_ver=lambda pkg: pkg.next),
                               version_compare=lambda x, y: int(x) - int(y))
        with patch.dict(sys.modules, apt_pkg=fake):
            self.assertIn("unavailable", updates._packages(self.root)[1])
            (self.root / "repo_Packages.lz4").touch()
            self.assertEqual(updates._packages(self.root),
                             ("1", "2 packages with newer versions", "FancyLinux  ·  desktop"))
            packages.clear()
            self.assertIn("local lists", updates._packages(self.root)[1])

    def test_live_session_and_unknown_actions_are_never_launched(self):
        with patch.object(updates.subprocess, "Popen") as start, patch.object(updates.os, "access", return_value=True):
            with patch.object(updates, "_read", return_value="quiet boot=casper splash"):
                self.assertFalse(updates.launch("drivers"))
                self.assertFalse(updates.launch("discover"))
            with patch.object(updates, "_read", return_value="boot=local"):
                self.assertFalse(updates.launch("/usr/bin/sudo"))
                start.assert_not_called()
                self.assertTrue(updates.launch("discover"))
                self.assertEqual(start.call_args.args[0], ("/usr/bin/plasma-discover", "--mode", "update"))
                self.assertTrue(updates.launch("drivers"))
                self.assertEqual(start.call_args.args[0], ("/usr/bin/kubuntu-driver-manager",))
                start.side_effect = OSError
                self.assertFalse(updates.launch("discover"))

    def test_timeout_does_not_invent_a_reading(self):
        with patch.object(updates.subprocess, "run", side_effect=subprocess.TimeoutExpired("probe", 4)):
            self.assertEqual(updates._query("probe"), "")
