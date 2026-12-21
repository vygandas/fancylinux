"""Check the vendor trust boundary and exercise both setup paths offline."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "live/artcraft"
CATALOG = """art-craft artcraft-launcher photocraft lightcraft vectorcraft
filmcraft effectcraft anicraft soundcraft designcraft figcraft pdfcraft
texturecraft materialcraft cadcraft wordcraft deckcraft gridcraft craft-anything""".split()


class ArtCraftSetup(unittest.TestCase):
    def test_scoped_signed_feed(self):
        self.assertCountEqual((APP / "packages.txt").read_text().splitlines(), CATALOG)
        self.assertEqual(hashlib.sha256((APP / "artcraft.gpg").read_bytes()).hexdigest(),
                         '3d223e4f96813bbdfd27d0673bab9edbc884473bb2e5929c662c48b2d5d5f72d')
        self.assertEqual((APP / "artcraft.sources").read_text().splitlines(), [
            "Types: deb", "URIs: https://getartcraft.com/apt", "Suites: stable", "Components: main",
            "Architectures: amd64", "Signed-By: /usr/share/fancylinux/artcraft/artcraft.gpg"])

    def test_installer_requests_setup(self):
        media = (ROOT / "scripts/install-media-packages.sh").read_text()
        self.assertIn('libwebkit2gtk-4.1-0', media)
        self.assertIn('/usr/bin/fancy-install-artcraft --installer', media)
        self.assertIn('Exec=/usr/bin/fancy-install-artcraft --menu', (APP / 'InstallArtCraft.desktop').read_text())

    def run_setup(self, fail_on="", args=("--installer",)):
        # Stub APT at the command boundary. Never touch the host's package database.
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            script = (APP / 'fancy-install-artcraft').read_text()
            script = script.replace('$EUID == 0', '1 == 1').replace('dir=/usr/share/fancylinux/artcraft', f'dir="{APP}"')
            script = script.replace('PATH=/usr/sbin:', f'PATH={tmp}:/usr/sbin:')
            for cmd, body in {
                "apt-get": 'echo "$@" >> calls\nif [ -n "$FAIL" ]; then case " $* " in *" $FAIL "*) exit 100;; esac; fi',
                "dpkg-query": "echo installed"
            }.items():
                (work / cmd).write_text("#!/bin/sh\n" + body + "\n")
                (work / cmd).chmod(0o755)
            script = script.replace('test -x /usr/bin/', 'true /usr/bin/').replace(
                'test -x "/usr/bin/', 'true "/usr/bin/').replace('test -s ', 'true ')
            result = subprocess.run(["bash", "-c", script, "setup", *args], cwd=work, capture_output=True,
                                    text=True, env=dict(os.environ, FAIL=fail_on))
            return result, (work / 'calls').read_text().splitlines()

    def test_offline_deferral_never_starts_install(self):
        for failure, count in (("update", 1), ("--download-only", 2)):
            result, calls = self.run_setup(failure)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('deferred', result.stderr)
            self.assertEqual(len(calls), count)
            self.assertTrue(all(' --no-download ' not in call for call in calls))

    def test_download_first_then_install_every_app(self):
        result, calls = self.run_setup()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(calls), 3)
        self.assertIn("--download-only", calls[1])
        self.assertIn("--no-download", calls[2])
        for call in calls:
            self.assertIn("Dir::Etc::sourceparts=-", call)
        for call in calls[1:]:
            self.assertIn('--no-remove', call)
            self.assertCountEqual(call.split(' install ')[1].split(), CATALOG)

    def test_errors_are_visible_after_setup_or_during_dpkg(self):
        for failure, args in (("update", ()), ("--no-download", ("--installer",))):
            result, calls = self.run_setup(failure, args)
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn("deferred", result.stderr)
