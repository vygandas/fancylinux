"""Offline checks for FancyLinux ComfyUI graphs and pinned model assets."""

import importlib.util
from pathlib import Path
import re
import unittest

SOURCE = Path(__file__).resolve().parents[1] / "live/image-studio"
spec = importlib.util.spec_from_file_location(
    "image_workflows", SOURCE / "workflows.py"
)
graphs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(graphs)


class ImageStudio(unittest.TestCase):
    def test_graph_inputs_and_model_coverage(self):
        names = set()
        for row in (SOURCE / "models.lock").read_text().splitlines():
            digest, path, url = row.split()
            self.assertRegex(digest, r"^[0-9a-f]{64}$")
            self.assertTrue(url.startswith("https://"))
            if "huggingface.co/" in url:
                self.assertRegex(url, r"/resolve/[0-9a-f]{40}/")
            self.assertNotIn("..", Path(path).parts)
            self.assertFalse(Path(path).is_absolute())
            self.assertNotIn(Path(path).name, names)
            names.add(Path(path).name)
        used = {"BEN2_Base.onnx"}
        for model in ("flux", "z", "qwen", "upscale"):
            graph = graphs.workflow(
                model, "prompt", image="example.png" if model == "upscale" else None
            )
            self.assertEqual(graph["20"]["class_type"], "SaveImage")
            for node in graph.values():
                for value in node["inputs"].values():
                    if isinstance(value, list):
                        self.assertIn(value[0], graph)
                    if isinstance(value, str) and re.search(
                        r"\.(safetensors|pth)$", value
                    ):
                        self.assertIn(value, names)
                        used.add(value)
        self.assertEqual(names, used)

    def test_flux_reference_and_seed(self):
        plain = graphs.workflow("flux", "new", seed=9)
        edit = graphs.workflow("flux", "edit", seed=9, image="reference.png")
        self.assertNotIn("10", plain)
        self.assertEqual(edit["10"]["inputs"]["image"], "reference.png")
        self.assertEqual(edit["16"]["inputs"]["noise_seed"], 9)
        self.assertEqual(edit["4"]["inputs"]["text"], "edit")
        for key in ("positive", "negative"):
            node_id = edit["14"]["inputs"][key][0]
            self.assertEqual(edit[node_id]["class_type"], "ReferenceLatent")

    def test_qwen_is_separate(self):
        for name in ("flux", "z"):
            graph = graphs.workflow(name)
            self.assertNotIn("qwen_image_2.1", str(graph))
        self.assertIn("qwen_image_2.1_turbo", str(graphs.workflow("qwen")))
