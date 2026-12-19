"""Offline checks for the per-user audio commands, without model weights."""
import io
import json
from pathlib import Path
import runpy
import sys
import tempfile
import unittest
from unittest.mock import patch

BIN = Path(__file__).resolve().parents[1] / "live/audio-studio/bin"


class AudioStudio(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.output = Path(tmp.name) / "cue.wav"

    def run_command(self, command, *args):
        path = str(BIN / command)
        with patch.object(sys, "argv", [path, *map(str, args)]), patch("sys.stdout", io.StringIO()):
            runpy.run_path(path, run_name="__main__")

    def test_existing_file_is_preserved(self):
        self.output.write_bytes(b"keep")
        for command in ("ace-music", "podcast-clean"):
            with self.subTest(command=command), patch("sys.stderr", io.StringIO()):
                with self.assertRaises(SystemExit) as error:
                    self.run_command(command, "input", self.output)
                self.assertEqual(error.exception.code, 2)
                self.assertEqual(self.output.read_bytes(), b"keep")

    def test_local_music_protocol(self):
        def reply(data):
            return io.BytesIO(json.dumps({"data": data}).encode())

        result = json.dumps([{"url": "/v1/audio?path=cue.wav", "seed": 41}])
        responses = [
            reply({"task_id": "job"}),
            reply([{"status": 0}]),
            reply([{"status": 1, "result": result}]),
            io.BytesIO(b"wave data"),
        ]
        with patch("urllib.request.urlopen", side_effect=responses) as fetch, patch("time.sleep"):
            self.run_command("ace-music", "jazz", self.output, "--seconds", 12, "--seed", 41)
        release, poll, _, download = [call.args[0] for call in fetch.call_args_list]
        base = "http://127.0.0.1:8001"
        self.assertEqual(release.full_url, base + "/release_task")
        params = json.loads(release.data)
        self.assertTrue(params["instrumental"])
        self.assertFalse(params["use_random_seed"])
        self.assertEqual(params["seed"], 41)
        self.assertEqual(params["audio_duration"], 12)
        self.assertEqual(poll.full_url, base + "/query_result")
        self.assertEqual(json.loads(poll.data)["task_id_list"], ["job"])
        self.assertEqual(download, base + "/v1/audio?path=cue.wav")
        self.assertEqual(self.output.read_bytes(), b"wave data")

    def test_vocal_request_and_failed_generation(self):
        lyrics = self.output.with_suffix(".txt")
        lyrics.write_text("[Verse]\nRytas")
        responses = [
            io.BytesIO(b'{"data":{"task_id":"job"}}'),
            io.BytesIO(b'{"data":[{"status":2,"error":"failed"}]}'),
        ]
        with patch("urllib.request.urlopen", side_effect=responses) as fetch, patch("time.sleep"):
            with self.assertRaises(SystemExit):
                self.run_command("ace-music", "pop", self.output, "--lyrics", lyrics, "--thinking")
        params = json.loads(fetch.call_args_list[0].args[0].data)
        self.assertEqual(params["lyrics"], lyrics.read_text())
        self.assertTrue(params["thinking"])
        self.assertFalse(params["instrumental"])
        self.assertFalse(self.output.exists())
