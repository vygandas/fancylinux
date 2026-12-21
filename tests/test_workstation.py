import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
DEFAULTS = ROOT / "live/workstation"


class WorkstationDefaults(unittest.TestCase):
    def test_staging_uses_only_templates(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            root = home / "package"
            root.mkdir()
            (home / ".zshrc").write_text("private marker")
            (home / ".config/kitty").mkdir(parents=True)
            (home / ".config/kitty/kitty.conf").write_text("private marker")
            subprocess.run(["bash", ROOT / "scripts/stage-workstation.sh", root],
                           env=dict(os.environ, HOME=temp), cwd=temp, check=True)
            skel = root / "etc/skel"
            self.assertEqual((skel / ".zshrc").read_bytes(), (DEFAULTS / "zshrc").read_bytes())
            self.assertEqual((skel / ".config/kitty/kitty.conf").read_bytes(),
                             (DEFAULTS / "kitty.conf").read_bytes())
            profile = root / "usr/share/konsole/FancyLinuxZsh.profile"
            self.assertIn("Command=/usr/bin/zsh", profile.read_text())
            self.assertTrue(os.access(root / "usr/bin/fancy-doctor", os.X_OK))
            self.assertEqual((home / ".zshrc").read_text(), "private marker")
            self.assertFalse(any(b"private marker" in f.read_bytes() for f in root.rglob("*") if f.is_file()))

    def test_manifest(self):
        for name in ("packages.txt", "optional.txt"):
            items = (DEFAULTS / name).read_text().splitlines()
            self.assertEqual(len(items), len(set(items)))
            for item in items:
                self.assertRegex(item, r"^[a-z0-9][a-z0-9.+-]+$")
        self.assertTrue({"kitty", "zsh", "zsh-autosuggestions", "zsh-syntax-highlighting"}
                        <= set((DEFAULTS / "packages.txt").read_text().splitlines()))

    @unittest.skipUnless(shutil.which("zsh") and Path("/usr/share/zsh-autosuggestions").exists()
                         and Path("/usr/share/zsh-syntax-highlighting").exists(), "needs workstation Zsh")
    def test_zsh_startup(self):
        with tempfile.TemporaryDirectory() as home:
            # Use the distro's functions only. Runner-specific completions in
            # /usr/local can trigger an interactive compaudit prompt in CI.
            Path(home, ".zshenv").write_text("fpath=(${(M)fpath:#/usr/share/zsh/functions/*})\n")
            shutil.copy(DEFAULTS / "zshrc", Path(home) / ".zshrc")
            result = subprocess.run(["zsh", "-ic", """
                [[ $path[1] == $HOME/.local/bin && ${#path} -eq 3 ]] &&
                [[ $_comps[git] == _git ]] && whence _zsh_highlight _zsh_autosuggest_start
            """], env={"HOME": home, "PATH": f"{home}/.local/bin:/usr/bin:/bin", "TERM": "xterm-256color",
                       "LANG": "C.UTF-8"}, cwd=home, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, "")

    def test_initialized_account_keeps_preferences(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            config = home / ".config"
            config.mkdir()
            (config / "fancylinux-initialized").touch()
            files = [config / name for name in ("kdeglobals", "kwinrc", "konsolerc")]
            for file in files:
                file.write_text("custom")
            subprocess.run(["sh", ROOT / "live/start-session.sh", "--defaults"], check=True,
                           env={"HOME": temp, "PATH": "/usr/bin:/bin"})
            for file in files:
                self.assertEqual(file.read_text(), "custom")

    def test_doctor_keeps_private_values_out_of_report(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            (home / ".config").mkdir()
            (home / ".config/kdeglobals").write_text("[General]\nTerminalApplication=private-marker\n")
            (home / ".zshrc").write_text("private-marker")
            result = subprocess.run(["python3", ROOT / "live/fancy-doctor"],
                                    env={"HOME": temp, "PATH": "/usr/bin:/bin"},
                                    capture_output=True, text=True)
            self.assertIn("CUSTOM Zsh", result.stdout)
            self.assertIn("CUSTOM TerminalApplication", result.stdout)
            self.assertNotIn("private-marker", result.stdout + result.stderr)
