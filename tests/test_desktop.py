import unittest
from unittest.mock import patch

from live import desktop


class DesktopCommandTest(unittest.TestCase):
    def test_exact_commands(self):
        for text, action, points in (
            ("What's on my screen?", "look", ()), ("/look What time is it?", "look", ()),
            ("Take a screenshot", "capture", ()), ("/screen", "capture", ()),
            ("/move 4 25", "move", (4, 25)), ("/click 6 80", "click", (6, 80)),
            ("/drag 100 200 300 400", "drag", (100, 200, 300, 400)),
        ):
            self.assertEqual(desktop.command(text), (action, points))
        for text in ("/move", "/screen 1", "/click -1 0", "/drag 15 24", "/click 5 7; rm"):
            with self.assertRaises(ValueError):
                desktop.command(text)

    def test_launch_arguments_are_fixed(self):
        for text in ("open settings and reset", "open https://example.com", "launch kate file.txt",
                     "start terminal -e bash", "please /click 1 1", "delete all my files"):
            self.assertIsNone(desktop.command(text))
        with patch("live.desktop.subprocess.Popen") as start:
            answer = desktop.perform_one("Open the terminal", self.fail, self.fail)
            self.assertIn("Terminal", answer)
            self.assertEqual(start.call_args.args[0], ["/usr/bin/konsole"])
            self.assertFalse(start.call_args.kwargs.get("shell"))

    def test_readable_text_is_bounded_and_screens_stay_off_disk(self):
        with patch("live.desktop.subprocess.run") as ocr:
            ocr.return_value.stdout = b"  Main    menu\n\n" + "é".encode() * 2000
            result = desktop.read_screen(b"image bytes")
            self.assertTrue(result.startswith("Main menu\n"))
            self.assertLessEqual(len(result.encode()), 2300)
            self.assertEqual(ocr.call_args.kwargs["input"], b"image bytes")
            self.assertEqual(ocr.call_args.args[0][1:3], ["stdin", "stdout"])
