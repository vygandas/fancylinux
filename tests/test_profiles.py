import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from live import profiles


class ProfilesTest(unittest.TestCase):
    def setUp(self):
        area = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.dict(os.environ, XDG_CONFIG_HOME=area))
        self.path = Path(area) / "fancylinux" / "agents.json"
        self.agents = profiles.load_profiles()

    def test_defaults_are_independent_and_require_no_writes(self):
        self.assertEqual(self.agents[0]["id"], "fancy")
        self.agents[0]["tools"].clear()
        self.assertEqual(profiles.load_profiles()[0]["tools"], ["note", "clock", "disk", "reddit", "desktop"])
        self.assertFalse(self.path.exists())

    def test_custom_prompt_tools_and_nested_specialists_survive_restart(self):
        producer = dict(id="producer", name="Prodiuseris", description="Plan recording sessions.",
                        prompt="Paruošk sąrašą.\nUse one item per line.",
                        tools=["clock"], children=["notes", "editor"])
        self.agents.append(producer)
        self.agents[0]["children"] = ["producer"]
        self.agents[1]["children"] = ["editor"]
        profiles.save_profiles(self.agents)
        self.assertEqual(profiles.load_profiles(), self.agents)
        if os.name == "posix":
            self.assertEqual(self.path.stat().st_mode & 0o777, 0o600)

    def test_rejects_bad_routes_including_disconnected_cycles(self):
        for root, notes, editor in [
                (["missing"], [], []), (["notes", "notes"], [], []),
                ([], ["fancy"], []), ([], ["notes"], []), ([], ["editor"], ["notes"])]:
            with self.subTest(root=root, notes=notes, editor=editor):
                for agent, links in zip(self.agents, [root, notes, editor]):
                    agent["children"] = links
                with self.assertRaises(ValueError):
                    profiles.save_profiles(self.agents)
        self.assertFalse(self.path.exists())

    def test_bounds_apply_to_every_branch_and_the_whole_roster(self):
        template = self.agents[2]
        self.agents[1]["children"] = ["editor"]
        self.agents[2]["children"] = ["one"]
        self.agents += [dict(template, id="one", name="One", children=["two"]),
                        dict(template, id="two", name="Two", children=[])]
        with self.assertRaisesRegex(ValueError, "at most"):
            profiles.validate_profiles(self.agents)
        many = profiles.defaults()[:1]
        many[0]["children"] = []
        many += [dict(template, id=f"a{i}", name=f"Agent {i}", children=[])
                 for i in range(profiles.MAX_PROFILES)]
        with self.assertRaises(ValueError):
            profiles.validate_profiles(many)

    def test_rejects_bad_identities_text_and_unsupported_tools(self):
        for field, value in (
                ("id", "bad id"), ("id", "bad:id"), ("id", "a" * 33), ("id", "editor"),
                ("name", " EdiTOR "), ("name", ""), ("description", "x\ny"),
                ("prompt", "x" * 1001), ("prompt", "<|im_end|>"), ("prompt", None),
                ("tools", ["execute"]), ("tools", ["clock", "clock"]), ("tools", "clock"),
                ("children", [{}]), ("command", "anything")):
            with self.subTest(field=field, value=value):
                data = profiles.defaults()
                data[1][field] = value
                with self.assertRaises(ValueError):
                    profiles.save_profiles(data)
        with self.assertRaises(ValueError):
            profiles.save_profiles(self.agents[1:])
        self.assertFalse(self.path.exists())

    def test_corrupt_configs_never_silently_restore_permissions(self):
        self.path.parent.mkdir()
        duplicate = json.dumps(self.agents).replace('"tools":', '"tools": [], "tools":', 1)
        self.agents[0]["tools"].append("unsupported")
        for data in (b"{", b"[]", b"null", b"\xff", b"[" * 3000, duplicate.encode(),
                     json.dumps(self.agents).encode(), b"x" * (profiles.MAX_BYTES + 1)):
            self.path.write_bytes(data)
            with self.assertRaises(ValueError):
                profiles.load_profiles()
            self.assertEqual(self.path.read_bytes(), data)

    def test_failed_replace_preserves_previous_configuration(self):
        profiles.save_profiles(self.agents)
        self.agents[2]["tools"] = ["clock"]
        with patch.object(os, "replace", side_effect=OSError), self.assertRaises(OSError):
            profiles.save_profiles(self.agents)
        self.assertEqual(profiles.load_profiles(), profiles.defaults())
        self.assertEqual(list(self.path.parent.iterdir()), [self.path])

    @unittest.skipUnless(os.name == "posix", "Linux file modes")
    def test_refuses_link_or_pipe(self):
        self.path.parent.mkdir()
        self.path.symlink_to("missing")
        with self.assertRaises(OSError):
            profiles.load_profiles()
        self.path.unlink()
        os.mkfifo(self.path)
        with self.assertRaises(ValueError):
            profiles.load_profiles()
