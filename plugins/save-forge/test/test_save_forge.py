"""python -m unittest discover plugins/save-forge/test   (needs `save.py setup`; fetches ProfileStore once)"""
import json, re, shutil, subprocess, sys, tempfile, unittest, urllib.request
from pathlib import Path

SKILL = Path(__file__).resolve().parents[1] / "skills/save-forge"
SAVE, EX = SKILL / "scripts/save.py", SKILL / "examples"
sys.path.insert(0, str(SKILL / "scripts"))
import save

TMP = Path(tempfile.mkdtemp())
PS = TMP / "ProfileStore.luau"


def run(game, *args):
    p = subprocess.run([sys.executable, SAVE, "test", game, *args], capture_output=True, text=True, timeout=60)
    found = dict((name, status) for status, name in re.findall(r"^  ([A-Z]+) +([^:\n]+):", p.stdout, re.M))
    return p.returncode, found, p.stdout + p.stderr


def bad(found):
    return {k for k, v in found.items() if v != "OK"}


def game(example, change=None):
    d = Path(tempfile.mkdtemp(dir=TMP)) / "game"
    shutil.copytree(EX / example, d)
    if example == "profilestore":
        if not PS.exists():
            urllib.request.urlretrieve("https://raw.githubusercontent.com/MadStudioRoblox/ProfileStore/main/ProfileStore.luau", PS)
        (d / "ServerStorage").mkdir(exist_ok=True)
        shutil.copy(PS, d / "ServerStorage")
    f = next(d.rglob("Data.server.luau"))
    for a, b in change or []:
        s = f.read_text()
        assert a in s, a
        f.write_text(s.replace(a, b))
    return d


HOP = "Teleport to another server"
OUTAGE = "DataStore is down for 6 minutes, later a crash"


class T(unittest.TestCase):
    def test_careless(self):
        code, found, _ = run(game("careless"))
        self.assertEqual(code, 1)
        self.assertEqual(len(bad(found)), 7)

    def test_tutorial_only_lacks_a_lock(self):
        self.assertEqual(bad(run(game("tutorial"))[1]), {HOP})

    def test_profilestore_passes(self):
        code, found, out = run(game("profilestore"))
        self.assertEqual((code, len(found)), (0, 13), out)

    # Take one protection out of a good script: exactly that test must notice.
    def test_each_removed_protection_is_noticed(self):
        for change, expect in [
            ([("task.wait(180)", "task.wait(1e9)")], {"Server crashes after 20 minutes", OUTAGE}),
            ([("while left > 0 do task.wait() end\n\ttask.wait(2)", "")], {"Server shuts down with 10 players"}),
            ([("if not ok then player:Kick(", "if false then player:Kick(")], {"DataStore is down while joining"}),
            ([("for i = 1, 5 do", "for i = 1, 1 do")], {"A save fails when leaving"}),
        ]:
            with self.subTest(str(expect)):
                self.assertEqual(bad(run(game("tutorial", change))[1]), {HOP} | expect)

    def test_purchase_mistakes(self):
        granted_early = [("if not saved then", "if false then"), ("return if saved then", "return if true then")]
        forgets_receipt = [("if not table.find(receipts, info.PurchaseId) then", "do")]
        self.assertIn("Buys with Robux, then the server crashes", bad(run(game("profilestore", granted_early))[1]))
        self.assertIn("Roblox sends the same purchase twice", bad(run(game("profilestore", forgets_receipt))[1]))

    def test_update(self):
        name = "Player from the old version joins the update"
        old = game("tutorial")
        self.assertEqual(run(game("tutorial"), "--old", old)[1][name], "OK")
        renamed = game("tutorial", [('"Player_" ..', '"User_" ..')])
        self.assertEqual(run(renamed, "--old", old)[1][name], "LOST")

    # Scripts in many styles, written by a reviewer who tried to fool the tool.
    def test_cases(self):
        for start, expect in {
            "01": set(), "03": set(), "04": set(), "05": set(), "06": set(), "07": set(), "13": set(), "14": set(), "26": set(),
            "02": {"Leave and come back"}, "22": {"Leave and come back"},  # number changes by itself: says so
            "10": {"Leave and come back"},  # writes a property that does not exist
            "08": {HOP}, "12": {HOP}, "09": {"Goes to another server and back"}, "11": {HOP, OUTAGE},
        }.items():
            case = next((Path(__file__).parent / "cases").glob(start + "_*"))
            with self.subTest(case.name):
                _, found, out = run(case)
                self.assertTrue(found, out)
                self.assertEqual(bad(found), expect, out)
                if start in ("02", "22"):
                    self.assertIn("changes by itself", out)

    def test_unknown_only(self):
        self.assertEqual(run(game("tutorial"), "--only", "telport")[0], 2)

    def test_too_many_requests(self):
        code, found, out = run(game("tutorial", [("task.wait(180)", "task.wait(0.5)")]))
        self.assertIn("BUSY", out)

    def test_place_file_and_rojo_project(self):
        d = game("tutorial")
        (d / "default.project.json").write_text(json.dumps({"name": "x", "tree": {"$className": "DataModel", "ServerScriptService": {"Data": {"$path": "Data.server.luau"}}}}))
        self.assertEqual(bad(run(d)[1]), {HOP})
        make = d / "make.luau"
        make.write_text('local r, fs = require("@lune/roblox"), require("@lune/fs")\nlocal g = r.Instance.new("DataModel")\nlocal s = r.Instance.new("Script")\ns.Name = "Data"\ns.Source = fs.readFile("Data.server.luau")\ns.Parent = g:GetService("ServerScriptService")\nfs.writeFile("game.rbxl", r.serializePlace(g))\n')
        subprocess.run([save.BIN, "run", make], cwd=d, check=True)
        self.assertEqual(bad(run(d / "game.rbxl")[1]), {HOP})

    def test_does_not_claim_success_when_it_cannot_see_the_number(self):
        d = Path(tempfile.mkdtemp(dir=TMP))
        (d / "Data.server.luau").write_text('print("no saving here")')
        code, found, out = run(d)
        self.assertEqual(code, 2)
        self.assertIn("Nothing else was checked", out)


if __name__ == "__main__":
    unittest.main()
