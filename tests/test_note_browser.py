import os
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

from live.note_browser import browse


class NoteBrowserTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.folder = self.home / "My notes"
        self.folder.mkdir()

    def test_breadcrumbs_and_metadata(self):
        note = self.folder / "Studio.MD"
        note.write_bytes(b"x" * 1536)
        old = datetime(2001, 12, 5, 15, 10)
        os.utime(note, (old.timestamp(), old.timestamp()))
        with patch.object(Path, "home", return_value=self.home):
            page = browse(self.folder)
        self.assertEqual(page["path"], str(self.folder))
        self.assertEqual(page["parent"], str(self.home))
        self.assertEqual(page["crumbs"][0]["path"], self.home.anchor)
        self.assertEqual(page["crumbs"][-2:], [
            {"name": "Home", "path": str(self.home)},
            {"name": "My notes", "path": str(self.folder)},
        ])
        self.assertEqual(page["entries"], [{
            "name": note.name, "path": str(note), "folder": False,
            "size": "1.5 KiB", "modified": f"5 {old:%b} 2001",
        }])

    def test_only_direct_children_sorted_with_folders_first(self):
        for name in ("Zulu", "backup.md", ".private"):
            (self.folder / name).mkdir()
        for name in ("Bar.md", "alpha.TxT", ".hidden.md", "photo.jpg", "Zulu/sub.md"):
            (self.folder / name).touch()
        with patch.object(Path, "open", side_effect=AssertionError("Opened a file")):
            rows = browse(self.folder)["entries"]
        self.assertEqual([row["name"] for row in rows], ["backup.md", "Zulu", "alpha.TxT", "Bar.md"])
        self.assertTrue(rows[0]["folder"])
        self.assertEqual(rows[0]["size"], "")
        self.assertEqual(rows[-1]["size"], "0 B")
        self.assertRegex(rows[-1]["modified"], r"^Today, \d\d:\d\d$")
        rows = browse(self.folder, show_hidden=True)["entries"]
        self.assertEqual([row["name"] for row in rows],
                         [".private", "backup.md", "Zulu", ".hidden.md", "alpha.TxT", "Bar.md"])

    def test_inaccessible_entries_are_skipped_but_folder_errors_propagate(self):
        note = self.folder / "keep.md"
        note.touch()
        (self.folder / "private.txt").touch()
        (self.folder / "private").mkdir()
        with patch("live.note_browser.os.access", side_effect=lambda path, mode: path in {self.folder, note}):
            self.assertEqual([item["name"] for item in browse(self.folder)["entries"]], ["keep.md"])
            with self.assertRaises(PermissionError):
                browse(self.home)
        with self.assertRaises(NotADirectoryError):
            browse(note)
        with self.assertRaises(FileNotFoundError):
            browse(self.folder / "missing")

    @unittest.skipUnless(hasattr(os, "mkfifo"), "Requires POSIX pipes and links")
    def test_links_and_pipes_are_excluded(self):
        (self.home / "outside.txt").touch()
        (self.folder / "link.txt").symlink_to(self.home / "outside.txt")
        link = self.folder / "loop"
        link.symlink_to(self.folder, target_is_directory=True)
        os.mkfifo(self.folder / "pipe.md")
        self.assertEqual(browse(self.folder, show_hidden=True)["entries"], [])
        with self.assertRaises(NotADirectoryError):
            browse(link)
