"""Mocked by default. An explicit --smoke uses cached binaries in an isolated project."""

import importlib.machinery
import importlib.util
import os
from pathlib import Path
import shutil
import socket
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch


ROOT = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader("fancy_code", str(ROOT / "live/fancy-code"))
code = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
with patch.object(sys, "path", [str(ROOT / "live"), *sys.path]):
    loader.exec_module(code)


class CodeTests(unittest.TestCase):
    def test_workspace_is_scoped_and_persistent(self):
        with tempfile.TemporaryDirectory() as work, patch.object(Path, "home", return_value=Path(work)):
            folder = code.workspace()
            self.assertEqual(folder, Path(work).resolve() / "Documents/Harness/Code")
            self.assertEqual(list(folder.iterdir()), [])
            (folder / "example").touch()
            self.assertTrue((code.workspace() / "example").is_file())

    def test_local_only(self):
        config = code.configuration(1234, "test-secret", False)
        self.assertEqual(config["enabled_providers"], ["fancylinux"])
        self.assertEqual(config["model"], config["small_model"])
        self.assertEqual(config["provider"]["fancylinux"]["options"],
                         {"baseURL": "http://127.0.0.1:1234/v1", "apiKey": "test-secret"})
        self.assertFalse(config["autoupdate"])
        self.assertEqual(config["share"], "disabled")
        for key in ("bash", "edit"):
            self.assertEqual(config["permission"][key], "ask")
        for key in ("webfetch", "websearch", "external_directory"):
            self.assertEqual(config["permission"][key], "deny")
        self.assertEqual(code.configuration(1, "key", True)["permission"], {"*": "deny"})

    def test_environment_is_private(self):
        with patch.dict(os.environ, {"OPENAI_API_KEY": "test", "OPENCODE_CONFIG_CONTENT": "test",
                                     "LLAMA_ARG_HOST": "0.0.0.0", "HTTPS_PROXY": "remote"}):
            env = code.environment(Path("/tmp/example"))
        for key in ("OPENAI_API_KEY", "OPENCODE_CONFIG_CONTENT", "LLAMA_ARG_HOST"):
            self.assertNotIn(key, env)
        self.assertEqual(env["HOME"], "/tmp/example")
        self.assertTrue(env["PATH"].startswith("/opt/fancylinux/toolchain/bin:"))
        self.assertEqual(env["HTTPS_PROXY"], "http://127.0.0.1:1")
        self.assertEqual(env["OPENCODE_DISABLE_MODELS_FETCH"], "1")
        self.assertEqual(env["OPENCODE_DISABLE_PROJECT_CONFIG"], "1")

    def test_server_flags(self):
        args = code.server_args("model", "Vulkan2", 9000, "keyfile")
        self.assertEqual(args[args.index("--host") + 1], "127.0.0.1")
        self.assertEqual(args[args.index("--device") + 1], "Vulkan2")
        self.assertEqual(args[args.index("--fit-target") + 1], str(code.RESERVE_MIB))
        for flag in ("--offline", "--api-key-file", "--no-webui", "--no-agent"):
            self.assertIn(flag, args)

    def test_server_cleanup_and_fit(self):
        for fits in (True, False):
            gpu, cpu = Mock(), Mock()
            gpu.poll.return_value = cpu.poll.return_value = None
            with (tempfile.TemporaryDirectory() as work,
                  patch.object(code, "resolve", return_value=Path("model")),
                  patch.object(code, "nvidia_device", return_value="Vulkan0"),
                  patch.object(code, "cpu_fits", return_value=fits) as fit,
                  patch.object(code.socket, "socket"),
                  patch.object(code.subprocess, "Popen", side_effect=[gpu, cpu]) as start,
                  patch.object(code, "ready", side_effect=[False, True]),
                  patch.object(code, "client", side_effect=KeyboardInterrupt) as client):
                with self.assertRaises(KeyboardInterrupt if fits else ValueError):
                    code.session(Path(work), False)
                fit.assert_called_once_with(Path("model"))
                gpu.terminate.assert_called_once()
                if fits:
                    self.assertIn("runner/llama-server", start.call_args.args[0][0])
                    client.assert_called_once()
                    cpu.terminate.assert_called_once()
                else:
                    client.assert_not_called()
                    start.assert_called_once()

    def test_check_requires_assistant_text(self):
        for event, valid in ((b'{"type":"step_start"}', False),
                             (b'{"type":"error","message":"Ready"}', False),
                             (b'{"type":"text","part":{"text":"Ready."}}', True)):
            with tempfile.TemporaryDirectory() as work, patch.object(code.subprocess, "run") as run:
                run.return_value = Mock(returncode=0, stdout=event)
                if valid:
                    self.assertEqual(code.client(Path(work), {}, True), 0)
                else:
                    with self.assertRaises(ValueError):
                        code.client(Path(work), {}, True)
                self.assertEqual(run.call_args.kwargs["cwd"], Path(work) / "example")


def smoke(binary, server):
    # Keep manual integration tests away from host projects, models and accounts.
    if {name for _, name in socket.if_nameindex()} != {"lo"}:
        sys.exit("Run this smoke test in a loopback-only network namespace.")
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        payload = work / "assistant"
        payload.mkdir()
        runner = payload / "runner"
        shutil.copytree(ROOT / ".local/assistant/runner", runner)
        for item in (Path(server), Path(server).with_name("libmtmd.so.1"),
                     Path(server).with_name("libllama-server-impl.so")):
            shutil.copy2(item, runner)
        shutil.copyfile(ROOT / ".local/assistant/model.gguf", payload / "model.gguf")
        code.PAYLOAD = payload
        code.OPENCODE = str(Path(binary).resolve())
        sys.argv = ["fancy-code", "--check"]
        with patch.dict(os.environ, {"HOME": tmp, "FANCY_CPU_ONLY": "1"}, clear=True):
            return code.main()


if __name__ == "__main__":
    if sys.argv[1:2] == ["--smoke"]:
        sys.exit(smoke(*sys.argv[2:]))
    unittest.main()
