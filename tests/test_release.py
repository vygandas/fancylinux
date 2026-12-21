"""Offline release checks with a tiny substituted base in a temporary checkout."""
import hashlib
import io
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile


SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"


def digest(data):
    return hashlib.sha256(data).hexdigest()


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.base = self.home / "kubuntu-26.04.1-desktop-amd64.iso"
        self.image = self.home / "FancyLinux-0.1.0~dev8.iso"
        a, b = b"a" * 2048, b"b" * 2048
        self.base.write_bytes(a + b)
        self.image.write_bytes(b + a + b"x" * 2048 + a + b + b"end")
        self.image.with_suffix(".iso.sha256").write_text(
            f"{digest(self.image.read_bytes())}  {self.image.name}\n")
        for script in ("release-image.py", "assemble-iso.py"):
            shutil.copyfile(SCRIPTS / script, self.home / script)
        template = (SCRIPTS / "prepare-base.sh").read_text()
        (self.home / "prepare-base.sh").write_text(
            re.sub(r'[0-9a-f]{64}(?= download)', digest(self.base.read_bytes()), template))
        self.out = self.home / "release files"
        self.app = self.out / "FancyLinux-0.1.0-dev8-desktop-amd64.pyz"
        self.result = self.app.with_suffix(".iso")

    def run_script(self, *args, ok=True):
        result = subprocess.run([sys.executable, *args], capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, ok, result.stderr)

    def build(self, edition="desktop", tag="v0.1.0-dev8", ok=True):
        self.run_script(self.home / "release-image.py", edition, tag, self.base, self.image,
                        self.out, ok=ok)

    def test_round_trip(self):
        self.build()
        with zipfile.ZipFile(self.app) as archive:
            self.assertEqual(archive.read("delta"), b"x" * 2048 + b"end")
        self.assertEqual(self.app.with_suffix(".sha256").read_text(),
                         f"{digest(self.app.read_bytes())}  {self.app.name}\n"
                         f"{digest(self.image.read_bytes())}  {self.result.name}\n")
        shutil.copy(self.base, self.out)
        self.run_script(self.app)
        self.assertEqual(self.result.read_bytes(), self.image.read_bytes())
        self.result.write_bytes(b"existing file")
        self.run_script(self.app, ok=False)
        self.assertEqual(self.result.read_bytes(), b"existing file")

    def test_wrong_edition_tag_and_checksum(self):
        self.build(edition="../desktop", ok=False)
        self.build(tag="v0.1.0-dev7", ok=False)
        self.image.with_suffix(".iso.sha256").write_text("bad checksum")
        self.build(ok=False)
        self.assertFalse(self.out.exists())

    def test_verify_download_before_use(self):
        self.build()
        assemble = runpy.run_path(str(SCRIPTS / "assemble-iso.py"))["assemble"]
        with patch("urllib.request.urlopen", return_value=io.BytesIO(b"bad download")):
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                assemble(self.app)
        self.assertFalse((self.out / self.base.name).exists())
        self.assertFalse(self.result.exists())
        with patch("urllib.request.urlopen", return_value=io.BytesIO(self.base.read_bytes())):
            assemble(self.app)
        self.assertEqual(self.result.read_bytes(), self.image.read_bytes())

    def test_corrupted_base_and_payload(self):
        self.build()
        (self.out / self.base.name).write_bytes(b"bad base")
        self.run_script(self.app, ok=False)
        self.assertFalse(self.result.exists())
        shutil.copy(self.base, self.out)
        with zipfile.ZipFile(self.app) as archive:
            entries = {name: archive.read(name) for name in archive.namelist()}
        with zipfile.ZipFile(self.app, "w") as archive:
            for name, content in entries.items():
                archive.writestr(name, b"y" * len(content) if name == "delta" else content)
        self.run_script(self.app, ok=False)
        self.assertFalse(self.result.exists())
