import os
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from live import inference, local_models as models


def _gguf(size="8B", architecture="qwen3"):
    def item(text):
        return struct.pack("<Q", len(text)) + text.encode()
    header = struct.pack("<4sIQQ", b"GGUF", 3, 5, 2)
    for key, value in (("general.architecture", architecture), ("general.size_label", size)):
        header += item(key) + struct.pack("<I", 8) + item(value)
    return header


class ModelsTest(unittest.TestCase):
    def setUp(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.object(Path, "home", return_value=root))
        self.enterContext(patch.dict(os.environ, XDG_CONFIG_HOME=str(root / "config")))
        self.payload = root / "assistant"
        self.payload.mkdir()
        self.bundled = self.payload / "model.gguf"
        self.bundled.write_bytes(_gguf("0.6B"))
        self.folder = root / "Documents/Harness/Models"
        self.folder.mkdir(parents=True)
        self.extra = self.folder / "My Qwen3.gguf"
        self.extra.write_bytes(_gguf())
        self.hardware = dict(cpu="Test CPU", cores=2, device="This computer",
                             total=16 * models.GIB, available=10 * models.GIB)
        self.enterContext(patch.object(models, "_hardware", return_value=self.hardware))
        self.gpu = self.enterContext(patch.object(models, "accelerator", return_value=None))
        self.enterContext(patch.object(inference, "accelerator", self.gpu))
        self.runner = self.enterContext(patch.object(subprocess, "run"))
        self.runner.return_value.stdout = b"Ready. [end of text]"
        self.runner.return_value.stderr = b"load_tensors: offloaded 29/29 layers to GPU"

    def test_inventory_does_not_run_models(self):
        view = models.inventory(self.payload)
        self.assertEqual(view["selected"], "auto")
        self.assertEqual(view["active"], "bundled")
        self.assertEqual(view["short"], "Qwen3 0.6B")
        self.assertEqual(view["engine"], "CPU")
        self.assertFalse(view["accelerated"])
        self.assertFalse(view["models"][1]["verified"])
        self.assertEqual(models.resolve(self.payload), self.bundled)
        self.runner.assert_not_called()

    def test_probe_then_manual_and_auto_selection(self):
        models.select(self.payload, self.extra.name)
        args, kwargs = self.runner.call_args
        self.assertIn("--offline", args[0])
        self.assertEqual(args[0][args[0].index("-m") + 1], str(self.extra))
        self.assertEqual(args[0][args[0].index("-c") + 1], "8192")
        self.assertIn(b"Ready", kwargs["input"])
        self.assertEqual(kwargs["timeout"], 90)
        self.assertEqual(kwargs["cwd"], self.payload / "runner")
        self.assertEqual(models.resolve(self.payload), self.extra)
        models.select(self.payload, "bundled")
        self.assertEqual(models.resolve(self.payload), self.bundled)
        models.select(self.payload, "auto")
        self.assertEqual(models.resolve(self.payload), self.extra)
        self.runner.assert_called_once()
        self.assertEqual(models.inventory(self.payload)["name"], "Qwen3 8B")
        if os.name == "posix":
            self.assertEqual(models._file().stat().st_mode & 0o077, 0)

    def test_auto_follows_available_vram_and_manual_hybrid_still_works(self):
        gib = models.GIB
        self.hardware.update(available=28 * gib, total=32 * gib)
        bigger = self.folder / "Qwen3-32B.gguf"
        bigger.write_bytes(_gguf("32B"))
        sizes = {self.bundled: 600 * 1024**2, self.extra: 5 * gib, bigger: 20 * gib}
        read = models._metadata

        def metadata(path):
            _, label, stamp = read(path)
            return sizes[path], label, stamp

        def card(free):
            return inference.Accelerator("Vulkan0", "NVIDIA GeForce RTX 4080", 16 * gib, int(free * gib))

        self.enterContext(patch.object(models, "_metadata", side_effect=metadata))
        self.gpu.return_value = card(16)
        models.select(self.payload, self.extra.name)
        self.assertEqual(models.inventory(self.payload)["engine"], "GPU")
        args, kwargs = self.runner.call_args
        self.assertIn("Vulkan0", args[0])
        self.assertEqual(kwargs["cwd"], self.payload / "vulkan")
        models.select(self.payload, bigger.name)
        view = models.inventory(self.payload)
        self.assertTrue(view["accelerated"])
        self.assertIn("16.0 of 16.0 GiB VRAM free", view["gpu"])
        self.assertEqual(view["engine"], "Hybrid")
        self.assertEqual(models.resolve(self.payload), bigger)

        models.select(self.payload, "auto")
        self.assertEqual(models.resolve(self.payload), self.extra)
        # 6.5 GiB free minus 1.5 GiB desktop and 1 GiB context leaves 4 GiB.
        self.gpu.return_value = card(6.5)
        self.assertEqual(models.resolve(self.payload), self.extra)
        self.assertEqual(models.inventory(self.payload)["engine"], "Hybrid")
        self.gpu.return_value = card(6.4)
        self.assertEqual(models.resolve(self.payload), self.bundled)
        self.gpu.return_value = card(1)
        self.assertEqual(models.resolve(self.payload), self.bundled)
        self.assertEqual(models.inventory(self.payload)["engine"], "CPU")
        self.gpu.return_value = None
        self.assertEqual(models.resolve(self.payload), self.bundled)
        self.assertIn("Needs CPU test", models.inventory(self.payload)["models"][1]["detail"])
        self.assertEqual(self.runner.call_count, 2)

    def test_slow_tests_can_be_pinned_but_are_skipped_automatically(self):
        with patch.object(models.time, "monotonic", side_effect=[100, 118]):
            models.select(self.payload, self.extra.name)
        self.assertEqual(models.resolve(self.payload), self.extra)
        self.assertIn("Manual only", models.inventory(self.payload)["models"][1]["detail"])
        models.select(self.payload, "auto")
        self.assertEqual(models.resolve(self.payload), self.bundled)

    def test_8_gib_card_drops_from_8b_to_4b_then_starter_as_apps_take_vram(self):
        gib = models.GIB
        self.hardware.update(available=26 * gib, total=32 * gib)
        small = self.folder / "Qwen3-4B.gguf"
        small.write_bytes(_gguf("4B"))
        sizes = {self.bundled: 600 * 1024**2, small: 2_500_000_000, self.extra: 5_030_000_000}
        read = models._metadata

        def metadata(path):
            _, label, stamp = read(path)
            return sizes[path], label, stamp

        def free_gib(amount):
            self.gpu.return_value = inference.Accelerator("Vulkan0", "NVIDIA", 8 * gib, amount * gib)

        self.enterContext(patch.object(models, "_metadata", side_effect=metadata))
        free_gib(7)
        models.select(self.payload, small.name)
        models.select(self.payload, self.extra.name)
        models.select(self.payload, "auto")
        self.assertEqual(models.resolve(self.payload), self.extra)
        self.assertEqual(models.inventory(self.payload)["engine"], "Hybrid")
        free_gib(5)
        self.assertEqual(models.resolve(self.payload), small)
        free_gib(2)
        self.assertEqual(models.resolve(self.payload), self.bundled)
        self.assertEqual(models.inventory(self.payload)["engine"], "CPU")

    def test_vram_cannot_replace_cpu_fallback_ram(self):
        self.gpu.return_value = inference.Accelerator("Vulkan0", "NVIDIA", 16 * models.GIB, 16 * models.GIB)
        self.hardware["available"] = 2 * models.GIB
        with self.assertRaises(ValueError):
            models.select(self.payload, self.extra.name)
        with self.assertRaises(ValueError):
            models.resolve(self.payload)
        self.runner.assert_not_called()

    def test_malformed_wrong_architecture_and_unknown_id_are_not_loaded(self):
        for invalid in [b"GGUF", _gguf(architecture="qwen2"), _gguf()[:48]]:
            self.extra.write_bytes(invalid)
            with self.assertRaises(ValueError):
                models.select(self.payload, self.extra.name)
        with self.assertRaises(ValueError):
            models.select(self.payload, "../model.gguf")
        self.runner.assert_not_called()

    @unittest.skipUnless(os.name == "posix", "Uses Linux symlinks")
    def test_links_do_not_expand_scope(self):
        self.extra.unlink()
        self.extra.symlink_to(self.bundled)
        self.assertEqual(len(models.inventory(self.payload)["models"]), 1)
        self.folder.rename(self.folder.parent / "outside")
        self.folder.symlink_to(self.payload, target_is_directory=True)
        self.assertEqual(len(models.inventory(self.payload)["models"]), 1)

    def test_memory_pressure_prevents_testing_and_selection(self):
        self.hardware["available"] = 1 * models.GIB
        with self.assertRaises(ValueError):
            models.select(self.payload, self.extra.name)
        with self.assertRaises(ValueError):
            models.resolve(self.payload)
        self.runner.assert_not_called()

    def test_failed_probe_preserves_last_selection(self):
        models.select(self.payload, "bundled")
        self.runner.return_value.stdout = b"Partial"
        with self.assertRaisesRegex(ValueError, "test failed"):
            models.select(self.payload, self.extra.name)
        self.runner.side_effect = subprocess.TimeoutExpired("test", 90)
        with self.assertRaisesRegex(ValueError, "test failed"):
            models.select(self.payload, self.extra.name)
        self.assertEqual(models.inventory(self.payload)["selected"], "bundled")

    def test_silent_fallback_is_not_saved_as_a_gpu_test(self):
        self.gpu.return_value = inference.Accelerator("Vulkan0", "NVIDIA", 8 * models.GIB, 7 * models.GIB)
        self.runner.return_value.stderr = b"load_tensors: offloaded 0/29 layers to GPU"
        with self.assertRaisesRegex(ValueError, "test failed"):
            models.select(self.payload, self.extra.name)
        self.assertFalse(models._file().exists())

    def test_change_during_test_or_after_approval_invalidates_it(self):
        def mutate(*args, **kwargs):
            self.extra.write_bytes(_gguf(size="14B"))
            return self.runner.return_value
        self.runner.side_effect = mutate
        with self.assertRaisesRegex(ValueError, "changed"):
            models.select(self.payload, self.extra.name)
        self.runner.side_effect = None
        models.select(self.payload, self.extra.name)
        self.extra.write_bytes(_gguf(size="4B"))
        self.assertEqual(models.resolve(self.payload), self.bundled)
        self.assertIn("unavailable", models.inventory(self.payload)["notice"])
        self.bundled.unlink()
        with self.assertRaises(ValueError):
            models.resolve(self.payload)


class DeviceTest(unittest.TestCase):
    def test_scan_distinguishes_virtualbox_and_reads_memory(self):
        files = {
            "/proc/cpuinfo": "model name : CPU 1",
            "/proc/meminfo": "MemTotal: 8388608 kB\nMemAvailable: 3145728 kB",
            "/sys/class/dmi/id/product_name": "VirtualBox",
        }
        with patch.object(models, "_read", side_effect=lambda p: files.get(p, "")):
            result = models._hardware()
        self.assertEqual(result["device"], "VirtualBox guest")
        self.assertEqual(result["cpu"], "CPU 1")
        self.assertEqual(result["available"], 3 * models.GIB)
        self.assertEqual(result["total"], 8 * models.GIB)
