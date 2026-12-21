"""Use a tiny local ISO to exercise preparation without a network or root."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which("xorriso") and os.geteuid(), "needs xorriso and a regular account")
class PrepareBase(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.env = dict(os.environ, XDG_CACHE_HOME=str(self.home / "cache"),
                        PATH=f"{self.home}:{os.environ['PATH']}")
        self.iso_dir = self.home / ".local/iso"
        self.base = self.home / "cache/fancylinux-live/filesystem.squashfs"
        self.source = self.home / "upstream.iso"
        layer = self.home / "fixture/casper/filesystem.squashfs"
        layer.parent.mkdir(parents=True)
        layer.write_bytes(b"stock filesystem")
        subprocess.run(["xorriso", "-as", "mkisofs", "-o", self.source, "fixture"],
                       cwd=self.home, check=True, capture_output=True)
        self.curl = self.home / "curl"
        self.curl.write_text('#!/bin/bash\ncp upstream.iso "${!#}"\n')
        self.curl.chmod(0o755)
        # Substitute only the pins in an isolated copy. The real builder never accepts overrides.
        script = (ROOT / "scripts/prepare-base.sh").read_text()
        for source, reference in ((self.source, "scripts/build-installer.sh"),
                                  (layer, "tests/smoke-packages.sh")):
            digest = re.search(r"\b[0-9a-f]{64}\b", (ROOT / reference).read_text()).group()
            self.assertIn(digest, script)
            script = script.replace(digest, hashlib.sha256(source.read_bytes()).hexdigest())
        (self.home / "scripts").mkdir()
        (self.home / "scripts/prepare-base.sh").write_text(script)

    def prepare(self):
        return subprocess.run(["bash", "scripts/prepare-base.sh"], cwd=self.home,
                              env=self.env, capture_output=True, text=True)

    def test_extract_and_recheck_offline(self):
        result = self.prepare()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.base.read_bytes(), b"stock filesystem")
        self.curl.write_text("#!/bin/sh\nexit 1\n")
        self.assertEqual(self.prepare().returncode, 0)
        self.base.write_bytes(b"damaged")
        self.assertNotEqual(self.prepare().returncode, 0)
        self.assertEqual(self.base.read_bytes(), b"damaged")

    def test_reject_bad_download_and_preserve_existing_iso(self):
        self.source.write_bytes(b"incomplete")
        self.assertNotEqual(self.prepare().returncode, 0)
        self.assertEqual(list(self.iso_dir.iterdir()), [])
        self.assertFalse(self.base.exists())
        iso = self.iso_dir / "kubuntu-26.04.1-desktop-amd64.iso"
        iso.write_bytes(b"keep")
        self.assertNotEqual(self.prepare().returncode, 0)
        self.assertEqual(iso.read_bytes(), b"keep")
