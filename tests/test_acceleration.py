"""Offline driver and memory pressure scenarios. No GPU or network required."""
import os
import subprocess
import unittest
from pathlib import Path
from unittest.mock import patch

from live import agent_runtime, inference


class AccelerationTest(unittest.TestCase):
    def setUp(self):
        self.payload = Path("/guest/assistant")
        self.enterContext(patch.dict(os.environ, FANCY_CPU_ONLY="0"))
        self.enterContext(patch.object(Path, "is_file", return_value=True))
        self.run = self.enterContext(patch.object(subprocess, "run"))
        self.run.return_value.stdout = (
            b"Available devices:\n"
            b"  Vulkan0: llvmpipe (32768 MiB, 32768 MiB free)\n"
            b"  Vulkan1: NVIDIA GeForce (8192 MiB, 7168 MiB free)\n"
            b"  Vulkan2: NVIDIA Other (16384 MiB, 1800 MiB free)\n")

    def test_selects_by_available_memory_not_card_name(self):
        card = inference.accelerator(self.payload)
        self.assertEqual(card.device, "Vulkan1")
        self.assertEqual(card.budget, 5632 * inference.MIB)
        args = inference.command(self.payload)
        for flag, value in (("--device", "Vulkan1"), ("--fit", "on"), ("--fit-target", "1536")):
            self.assertEqual(args[args.index(flag) + 1], value)
        self.assertNotIn("--gpu-layers", args)
        self.assertIn("--offline", args)
        self.assertIn("--offline", self.run.call_args.args[0])

    def test_nvk_needs_no_proprietary_device_node(self):
        self.run.return_value.stdout = (
            b"  Vulkan0: NVIDIA GeForce RTX 2070 SUPER (NVK TU104) (8448 MiB, 6547 MiB free)\n")
        with patch.object(Path, "exists", return_value=False):
            card = inference.accelerator(self.payload)
            self.assertEqual(card.name, "NVIDIA GeForce RTX 2070 SUPER (NVK TU104)")
            self.assertEqual(card.free, 6547 * inference.MIB)
            self.assertEqual(inference.nvidia_device(self.payload), "Vulkan0")

    def test_gpu_probe_requires_a_reply_and_measured_offload(self):
        devices = self.run.return_value
        for reply, count, expected in (
                (b"Ready. [end of text]", b"29/29", (29, 29)),
                (b"Ready [end of text]", b"7/29", (7, 29)),
                (b"Ready [end of text]", b"0/29", None),
                (b"Ready [end of text]", b"30/29", None),
                (b"Ready [end of text]", b"unknown", None),
                (b"Ready", b"29/29", None),
                (b"Other [end of text]", b"29/29", None)):
            with self.subTest(reply=reply, count=count):
                logs = b"0.00.713.672 I load_tensors: offloaded " + count + b" layers to GPU\n"
                self.run.side_effect = [devices, subprocess.CompletedProcess([], 0, reply, logs)]
                if expected:
                    self.assertEqual(inference.probe_model(self.payload, Path("q.gguf"), require_gpu=True),
                                     expected)
                else:
                    with self.assertRaises(ValueError):
                        inference.probe_model(self.payload, Path("q.gguf"), require_gpu=True)
                args = self.run.call_args.args[0]
                self.assertEqual(args[args.index("-lv") + 1], "4")
                self.assertEqual(args[args.index("-c") + 1], "8192")
                self.assertEqual(args[args.index("--device") + 1], "Vulkan1")

    def test_busy_or_unreliable_driver_and_software_devices(self):
        for line in (b"Vulkan0: llvmpipe (8192 MiB, 8000 MiB free)",
                     b"Vulkan0: AMD Radeon (8192 MiB, 8000 MiB free)",
                     b"Vulkan0: llvmpipe (NVIDIA) (8192 MiB, 8000 MiB free)",
                     b"Vulkan0: NVIDIA GeForce (8192 MiB, 2000 MiB free)",
                     b"Vulkan0: NVIDIA Other (8192 MiB, 9999 MiB free)",
                     b"Vulkan0: NVIDIA (unknown)"):
            self.run.return_value.stdout = line
            self.assertNotIn("--device", inference.command(self.payload))
        self.run.side_effect = subprocess.TimeoutExpired("device discovery", 2)
        self.assertNotIn("--device", inference.command(self.payload))

    def test_explicit_cpu_skips_gpu_probe(self):
        with patch.dict(os.environ, FANCY_CPU_ONLY="1"):
            self.assertNotIn("--device", inference.command(self.payload))
            with self.assertRaisesRegex(ValueError, "unavailable"):
                inference.probe_model(self.payload, Path("q.gguf"), require_gpu=True)
        self.run.assert_not_called()

    def test_gpu_allocation_failure_retries_only_the_generation_once(self):
        failure = subprocess.CalledProcessError(1, "test")
        with patch.object(agent_runtime, "_generate", side_effect=[failure, "Done"]) as generate, \
                patch.object(agent_runtime, "cpu_fits", return_value=True), \
                patch.object(agent_runtime, "emit"):
            self.assertEqual(agent_runtime.infer(self.payload, Path("q.gguf"), b"prompt"), "Done")
        first, retry = generate.call_args_list
        self.assertIn("--device", first.args[0])
        self.assertNotIn("--device", retry.args[0])
        self.assertEqual(first.args[1:], retry.args[1:])

    def test_no_retry_under_ram_pressure(self):
        with patch.object(agent_runtime, "_generate", side_effect=OSError) as generate, \
                patch.object(agent_runtime, "cpu_fits", return_value=False):
            with self.assertRaises(RuntimeError):
                agent_runtime.infer(self.payload, Path("q.gguf"), b"prompt")
        generate.assert_called_once()
