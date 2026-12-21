"""Check the ArtCraft installer offline using tiny, empty Debian packages."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest


SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
CATALOG = """art-craft artcraft-launcher photocraft lightcraft vectorcraft
filmcraft effectcraft anicraft soundcraft designcraft figcraft pdfcraft
texturecraft materialcraft cadcraft wordcraft deckcraft gridcraft craft-anything""".split()
NOTICES = ("NOTICE", "LICENSE-MIT", "LICENSE-APACHE")


def entries():
    return [line.split() for line in (SCRIPTS / "artcraft.lock").read_text().splitlines()]


class ArtCraftCatalog(unittest.TestCase):
    def test_pinned_amd64_releases(self):
        rows = entries()
        self.assertCountEqual([row[0] for row in rows], CATALOG)
        self.assertEqual(len({row[2] for row in rows}), len(CATALOG))
        for name, version, digest, size, url in rows:
            with self.subTest(package=name):
                self.assertRegex(digest, r"^[0-9a-f]{64}$")
                self.assertRegex(size, r"^[1-9][0-9]*$")
                self.assertRegex(version, r"^\d+\.\d+\.\d+(-\d+)?$")
                release = version.partition("-")[0]
                repo = {"art-craft": "artcraft", "artcraft-launcher": "craft-launcher"}.get(name, name)
                tag = ("artcraft-v" if name == "art-craft" else "v") + release
                basename = "artcraft" if name == "art-craft" else name
                self.assertEqual(url, f"https://github.com/storytold/{repo}/releases/download/"
                                      f"{tag}/{basename}-{release}-linux-x86_64.deb")

    def test_calamares_requests_suite_in_both_editions(self):
        installer = (SCRIPTS / "install-media-packages.sh").read_text()
        self.assertRegex(installer, r"(?m)^packages=\([^)]*\bfancylinux-artcraft\b")


@unittest.skipUnless(shutil.which("dpkg-deb") and os.geteuid(), "needs dpkg-deb and a regular account")
class ArtCraftStaging(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.cache = self.home / ".local/artcraft"
        self.cache.mkdir(parents=True)
        self.lock = self.home / "scripts/artcraft.lock"
        self.lock.parent.mkdir()
        curl = self.home / "curl"
        curl.write_text("#!/bin/sh\ntouch network-attempt\nexit 1\n")
        curl.chmod(0o755)

        # Only the disposable copy accepts the checksums of the synthetic inputs.
        script = (SCRIPTS / "prepare-artcraft.sh").read_text()
        for filename in NOTICES:
            notice = self.cache / filename
            notice.write_text(filename)
            digest = hashlib.sha256(notice.read_bytes()).hexdigest()
            script, count = re.subn(r'(?m)^asset [a-f0-9]{64} (?="\$studio/' + filename + '")',
                                    f"asset {digest} ", script)
            self.assertEqual(count, 1)
        (self.home / "scripts/prepare-artcraft.sh").write_text(script)

        control = self.home / "fixture/DEBIAN/control"
        control.parent.mkdir(parents=True)
        rows = []
        for name, version, _, _, url in entries():
            control.write_text(f"Package: {name}\nVersion: {version}\nArchitecture: amd64\n"
                               "Maintainer: Test <test@example.invalid>\nDescription: fixture\n")
            deb = self.cache / Path(url).name
            subprocess.run(["dpkg-deb", "--root-owner-group", "--build", self.home / "fixture", deb],
                           check=True, stdout=subprocess.DEVNULL)
            data = deb.read_bytes()
            rows.append(f"{name} {version} {hashlib.sha256(data).hexdigest()} {len(data)} {url}\n")
        self.lock.write_text("".join(rows))

    def prepare(self, *args, error=None):
        env = dict(os.environ, HOME=str(self.home), PATH=f"{self.home}:{os.environ['PATH']}")
        result = subprocess.run(["bash", "scripts/prepare-artcraft.sh", *args], env=env,
                                cwd=self.home, text=True, capture_output=True)
        self.assertFalse((self.home / "network-attempt").exists())
        if error is None:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(error, result.stdout + result.stderr)

    def test_stage_packages_dependencies_and_notices(self):
        self.prepare("--check")
        dest = self.home / "pool"
        self.prepare("--stage", dest)
        meta, = dest.glob("fancylinux-artcraft_*_amd64.deb")
        deps = subprocess.check_output(["dpkg-deb", "-f", meta, "Depends"], text=True)
        self.assertCountEqual([dep.strip() for dep in deps.split(",")],
                              [f"{name} (>= {version})" for name, version, *_ in entries()])
        for deb in self.cache.glob("*.deb"):
            self.assertEqual((dest / deb.name).read_bytes(), deb.read_bytes())
        subprocess.run(["dpkg-deb", "-x", meta, self.home / "root"], check=True)
        docs = self.home / "root/usr/share/doc/fancylinux-artcraft"
        self.assertEqual((docs / self.lock.name).read_bytes(), self.lock.read_bytes())
        for name in NOTICES:
            self.assertEqual((docs / name).read_bytes(), (self.cache / name).read_bytes())

    def test_reject_changed_or_missing_deb_without_downloading(self):
        deb = self.cache / Path(entries()[0][-1]).name
        changed = bytearray(deb.read_bytes())
        changed[-1] ^= 1
        deb.write_bytes(changed)
        self.prepare("--check", error="FAILED")
        deb.unlink()
        self.prepare("--stage", self.home / "pool", error="Missing")

    def test_reject_unpinned_sources(self):
        manifest = self.lock.read_text()
        for original, replacement in (("https://", "http://"), (manifest.split()[2], "invalid")):
            with self.subTest(value=replacement):
                self.lock.write_text(manifest.replace(original, replacement, 1))
                self.prepare("--check", error="Invalid ArtCraft lock entry")

    def test_reject_wrong_identity_even_with_matching_digest(self):
        name, version, *_ = entries()[0]
        self.lock.write_text(self.lock.read_text().replace(f"{name} {version} ", f"{name} 99.0.0 ", 1))
        self.prepare("--check", error="Unexpected package identity")
