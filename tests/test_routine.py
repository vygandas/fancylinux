import json
import os
import subprocess
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

if os.name == "posix":
    from live import routine


@unittest.skipUnless(os.name == "posix", "Requires Linux file locking")
class RoutineTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        # Count generations independently of the build host's Vulkan devices.
        self.enterContext(patch.dict(os.environ, HOME=str(self.home), FANCY_CPU_ONLY="1",
                                     XDG_CONFIG_HOME=str(self.home / "config")))
        self.documents = self.home / "Documents"
        self.documents.mkdir()
        self.source = self.documents / "Studio handoff.md"
        self.source.write_text("Private details of the edit.", encoding="utf-8")
        self.clock = self.enterContext(patch.object(routine, "datetime"))
        self.clock.now.return_value = datetime(2026, 12, 15, 8, 30)
        self.runner = self.enterContext(patch.object(subprocess, "run"))
        self.runner.return_value.stdout = b"Edit by Friday. [end of text]"

    def test_paused_default_and_manual_offline_run(self):
        self.assertEqual(routine.snapshot(), {
            "source": str(self.source), "time": "08:30", "enabled": False,
            "history": [], "busy": False,
        })
        self.assertEqual(routine.main(["--due"]), 0)
        self.runner.assert_not_called()
        self.assertEqual(routine.main(["--now"]), 0)
        args, kwargs = self.runner.call_args
        self.assertEqual(args[0], routine.command(Path("/usr/share/fancylinux/assistant")))
        self.assertIn("--offline", args[0])
        self.assertEqual(kwargs["cwd"], routine.PAYLOAD / "runner")
        self.assertIn(b"Private details", kwargs["input"])
        self.assertEqual(kwargs["stderr"], subprocess.DEVNULL)
        self.assertEqual(kwargs["timeout"], 180)
        record, = routine.snapshot()["history"]
        self.assertEqual(record["trigger"], "Manual")
        self.assertEqual(record["error"], "")
        self.assertEqual(record["source"], str(self.source))
        output = Path(record["output"])
        self.assertEqual(output.parent, self.documents / "Harness" / "Summaries")
        self.assertIn("Edit by Friday.", output.read_text())
        config = self.home / "config/fancylinux/routine.json"
        self.assertNotIn("Private details", config.read_text())
        self.assertNotIn("Edit by Friday", config.read_text())
        self.assertEqual(config.stat().st_mode & 0o077, 0)

    def test_validation_and_atomic_updates(self):
        routine.configure(self.source, "18:15", True)
        before = routine.snapshot()
        for time in ("7:55", "24:00", "12:60", "00:00:00"):
            with self.subTest(time=time), self.assertRaises(ValueError):
                routine.configure(self.source, time, True)
        with patch.object(os, "replace", side_effect=OSError), self.assertRaises(OSError):
            routine.configure(self.source, "09:00", False)
        self.source.write_text("x" * 1601)
        with self.assertRaises(ValueError):
            routine.configure(self.source, "00:00", True)
        self.assertEqual(before, routine.snapshot())

    def test_once_per_local_day_with_late_catch_up(self):
        routine.configure(self.source, "08:30", True)
        for day, hour, minute, calls in ((15, 8, 29, 0), (15, 8, 30, 1),
                                        (15, 12, 40, 1), (16, 17, 0, 2)):
            self.clock.now.return_value = datetime(2026, 12, day, hour, minute)
            self.assertEqual(routine.main(["--due"]), 0)
            self.assertEqual(self.runner.call_count, calls)
        latest, earlier = routine.snapshot()["history"]
        self.assertEqual(latest["trigger"], "Scheduled")
        self.assertIn("17:00", latest["when"])
        self.assertEqual(latest["output"], earlier["output"])

    def test_existing_schedule_can_be_paused_after_note_disappears_or_grows(self):
        routine.configure(self.source, "08:00", True)
        self.source.write_text("x" * 1601)
        routine.configure(self.source, "08:00", False)
        self.assertFalse(routine.snapshot()["enabled"])
        with self.assertRaises(ValueError):
            routine.configure(self.source, "08:00", True)
        self.source.write_text("Shorter note")
        routine.configure(self.source, "08:00", True)
        self.source.unlink()
        routine.configure(self.source, "08:00", False)
        self.assertFalse(routine.snapshot()["enabled"])
        with self.assertRaises(FileNotFoundError):
            routine.configure(self.source, "08:01", False)

    def test_malformed_history_is_never_returned_or_used(self):
        self.assertEqual(routine.main(["--now"]), 0)
        path = routine._config()
        state = json.loads(path.read_text())
        entry = state["history"][0]
        for field, invalid in (("source", "relative.md"), ("output", "file:///test"),
                               ("output", "/bad\0path"), ("when", 7), ("error", None)):
            state["history"] = [dict(entry, **{field: invalid})]
            path.write_text(json.dumps(state))
            with self.subTest(field=field, value=invalid), self.assertRaises(ValueError):
                routine.snapshot()
            self.assertEqual(routine.main(["--now"]), 1)
        self.runner.assert_called_once()

    def test_failed_or_interrupted_attempt_consumes_daily_slot(self):
        routine.configure(self.source, "07:00", True)
        self.runner.side_effect = subprocess.TimeoutExpired("private", 180, output=b"secret")
        self.assertEqual(routine.main(["--due"]), 1)
        self.assertEqual(routine.main(["--due"]), 0)
        entry, = routine.snapshot()["history"]
        self.assertIn("timed out", entry["error"])
        self.assertEqual(entry["output"], "")
        self.assertNotIn("secret", str(entry))
        self.clock.now.return_value = datetime(2026, 12, 16, 10)
        self.runner.side_effect = KeyboardInterrupt
        with self.assertRaises(KeyboardInterrupt):
            routine.main(["--due"])
        self.assertEqual(routine.main(["--due"]), 0)
        self.assertEqual(self.runner.call_count, 2)

    def test_no_concurrent_runs_or_settings_changes(self):
        with routine._locked():
            self.assertTrue(routine.snapshot()["busy"])
            self.assertEqual(routine.main(["--now"]), 3)
            self.assertEqual(routine.main(["--due"]), 0)
            with self.assertRaises(BlockingIOError):
                routine.configure(self.source, "12:34", True)
        self.assertFalse(routine.snapshot()["busy"])
        self.runner.assert_not_called()

    def test_manual_failures_bounded_and_recoverable(self):
        self.runner.side_effect = FileNotFoundError
        for _ in range(16):
            self.assertEqual(routine.main(["--now"]), 1)
        self.runner.side_effect = None
        self.assertEqual(routine.main(["--now"]), 0)
        entries = routine.snapshot()["history"]
        self.assertEqual(len(entries), 15)
        self.assertTrue(entries[0]["output"])
        self.assertTrue(all(entry["error"] for entry in entries[1:]))
