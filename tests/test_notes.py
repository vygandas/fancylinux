"""Run from the repo root with python -m unittest discover -s tests -p test_notes.py."""

import os
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch

from live.notes import MAX_NOTE_BYTES, read_note, save_summary


class NotesTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.output = self.root / "Harness" / "Summaries"
        self.note = self.root / "Studio [2].MD"
        self.original = "Saulė\r\nEdit the clip by Friday.\r\n"
        self.note.write_bytes(self.original.encode("utf-8-sig"))

    def save(self, text="Edit by Friday."):
        return save_summary(self.note, self.original, text, self.output)

    def test_reads_utf8_and_limits_bytes(self):
        self.assertEqual(read_note(self.note), self.original)
        path = self.root / "limit.txt"
        path.write_bytes(b"a" * MAX_NOTE_BYTES)
        self.assertEqual(len(read_note(path)), MAX_NOTE_BYTES)
        path.write_bytes("ė".encode() * (MAX_NOTE_BYTES // 2 + 1))
        with self.assertRaisesRegex(ValueError, "KiB"):
            read_note(path)

    def test_rejects_bad_inputs(self):
        for name, body in [("bad.csv", b"a,b"), ("empty.md", b"\t\n "),
                           ("bad.txt", b"\xff"), ("binary.md", b"a\0b")]:
            with self.subTest(name=name), self.assertRaises(ValueError):
                path = self.root / name
                path.write_bytes(body)
                read_note(path)
        folder = self.root / "folder.txt"
        folder.mkdir()
        with self.assertRaises(ValueError):
            read_note(folder)
        with self.assertRaises(FileNotFoundError):
            read_note(self.root / "missing.md")

    @unittest.skipUnless(hasattr(os, "mkfifo"), "Requires POSIX pipes")
    def test_pipe_rejected_before_open(self):
        pipe = self.root / "pipe.md"
        os.mkfifo(pipe)
        with patch("os.open", side_effect=AssertionError), self.assertRaises(ValueError):
            read_note(pipe)

    def test_symlinks_are_never_used_as_notes_or_results(self):
        link = self.root / "link.txt"
        try:
            link.symlink_to(self.note)
        except PermissionError:
            self.skipTest("This account cannot create symlinks")
        except OSError as error:
            if getattr(error, "winerror", None) != 1314:
                raise
            self.skipTest("This account cannot create symlinks")
        with self.assertRaises(ValueError):
            read_note(link)
        first = self.save()
        saved = first.rename(self.root / "prior.md")
        first.symlink_to(saved)
        second = self.save()
        self.assertNotEqual(first, second)
        self.assertTrue(first.is_symlink())
        self.assertEqual(saved.read_bytes(), second.read_bytes())

    def test_preserves_original_and_edits_across_retries(self):
        before = self.note.read_bytes()
        first = self.save()
        self.assertEqual(self.save(), first)
        contents = first.read_text(encoding="utf-8")
        self.assertIn("Edit by Friday.", contents)
        self.assertIn(self.note.as_uri(), contents)
        self.assertIn(r"Studio \[2\].MD", contents)
        first.write_bytes(b"Manual edits")
        second = self.save()
        self.assertNotEqual(second, first)
        self.assertEqual(self.save(), second)
        self.assertEqual(first.read_bytes(), b"Manual edits")
        self.assertEqual(self.note.read_bytes(), before)
        self.assertEqual(set(self.output.iterdir()), {first, second})

    def test_simultaneous_retries_publish_one_result(self):
        with ThreadPoolExecutor(max_workers=4) as pool:
            results = set(pool.map(self.save, ["Edit by Friday."] * 4))
        self.assertEqual(len(results), 1)
        self.assertEqual(set(self.output.iterdir()), results)

    def test_rejects_empty_summary_or_changed_source_before_writing(self):
        with self.assertRaises(ValueError):
            self.save(" \n ")
        self.note.write_bytes(b"New plans")
        with self.assertRaisesRegex(ValueError, "changed"):
            self.save()
        self.assertFalse(self.output.exists())

    def test_does_not_report_success_when_verification_fails(self):
        with patch("live.notes._read_file", side_effect=[self.note.read_bytes(), b"truncated"]):
            with self.assertRaisesRegex(OSError, "verify"):
                self.save()
