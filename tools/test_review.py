"""Fast offline tests for the phase 03 review tools. No browser or game launch."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

import review_checks as checks
import review_checkpoint as checkpoint


class ReviewTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def parse(self, body, runner="web"):
        path = self.root / "log"
        path.write_text(body, encoding="utf8")
        return checks.result(path, runner, "a" * 40, "win")

    def test_scope(self):
        data = self.parse("PASS  budget   2s  downloads\nok: 1/1 passed in 2s")
        self.assertIn("budget-partial", data["results"])
        data = self.parse("PASS  budget  99s  checked\n" + "".join(
            f"   {tier} (test) 817x645:  stop  in use MB (limit)\n"
            "    ok  land-quarry  55.1 ( 73)  18.6 ( 20)  166 ( 230)  695 161\n"
            f"   ok  {tier} (test): wasm memory size, peak: 115 MB (limit 116)\n"
            for tier in ("desktop", "phone")) + "ok: 1/1 passed in 99s")
        self.assertEqual(data["results"], {"budget-full": ["PASS"]})
        self.assertEqual(data["metrics"]["phone/land-quarry/video_MB"], [18.6, 20])

    def test_no_false_pass(self):
        log = "PASS  hints  1s  ok\n"
        clean = self.parse(log + "ok: 1/1 passed in 1s")
        def group(records, rev="a" * 40, host="win"):
            return checks.plan(["game/scripts/quests.gd"], rev, records, host)["web"]
        self.assertIn("hints", group([clean])["passed"])
        self.assertIn("hints", group([clean], host="linux")["missing"])
        self.assertIn("hints", group([clean], rev="b" * 40)["missing"])
        self.assertIn("hints", group([self.parse(log)])["review"])
        old = self.parse("FAIL  hints  2s  err\nFAILED: 0/1 passed in 2s")
        self.assertIn("hints", group([old, clean])["review"])
        with self.assertRaises(ValueError):
            self.parse("no result")

    def test_windows(self):
        proof = self.parse("unrelated PASS\nclans PASS\nscar FAIL\n", "windows")
        fields = checks.plan(["game/scripts/war_host.gd", "unfamiliar.bin", "docs/foo.md"],
                             "a" * 40, [proof], "win")
        self.assertEqual(fields["windows"]["passed"], ["clans"])
        self.assertEqual(fields["windows"]["review"], ["scar"])
        self.assertIn("war-raid-cut", fields["windows"]["missing"])
        self.assertEqual(fields["unmapped"], ["unfamiliar.bin"])

    def test_isolation(self):
        fixture = self.root / "old.json"
        fixture.write_bytes(b"{}")
        def fake(cmd, cwd, timeout, env):
            self.assertEqual(cmd[1:4], ["--headless", "--audio-driver", "Dummy"])
            self.assertEqual(cmd[cmd.index("--") + 1], "--offline")
            self.assertEqual(str(cwd), env["LOCALAPPDATA"])
            self.assertEqual(str(cwd), env["APPDATA"])
            self.assertEqual(next(cwd.rglob("save.json")).read_bytes(), b"{}")
            next(cwd.rglob("save.json")).write_bytes(b"changed")
            Path(cmd[cmd.index("--log-file") + 1]).write_text("Godot Engine\n", encoding="utf8")
        with patch.object(checkpoint, "run", side_effect=fake):
            result = checkpoint.boot(self.root / "game.exe", fixture)
        self.assertEqual(result["startup"], "PASS")
        self.assertEqual(fixture.read_bytes(), b"{}")

    def test_zip(self):
        game = checkpoint.GAME
        package = self.root / "game.zip"
        contents = {game+".exe": b"exe", game+".pck": b"pack",
                    "README.txt": b"text", "Playtest.cmd": b"test --offline"}
        def trial(folder, pck=None):
            import hashlib
            with ZipFile(package, "w") as z:
                for k, v in contents.items():
                    z.writestr(game + "/" + k, v)
            out = self.root / folder
            out.mkdir()
            return checkpoint.unpack(package, out, pck or hashlib.sha256(b"pack").hexdigest(),
                                     hashlib.sha256(b"exe").hexdigest(), b"test --offline")
        self.assertEqual(trial("a").read_bytes(), b"exe")
        with self.assertRaises(ValueError):
            trial("badpack", "incorrect")
        contents["Playtest.cmd"] = b"test --online"
        with self.assertRaises(ValueError):
            trial("online")
        contents["Playtest.cmd"] = b"test --offline"
        contents["../../escape"] = b"bad"
        with self.assertRaises(ValueError):
            trial("b")
        self.assertFalse((self.root / "escape").exists())


if __name__ == "__main__":
    unittest.main()
