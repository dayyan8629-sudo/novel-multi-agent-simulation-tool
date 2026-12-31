"""python plugins/cheat-forge/test/test_cheat_forge.py   (needs `cheat.py setup`)"""
import filecmp, re, shutil, subprocess, sys, tempfile, unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
SKILL = HERE.parent / "skills/cheat-forge"
CHEAT, EX = SKILL / "scripts/cheat.py", SKILL / "examples"


def run(game, *args):
    p = subprocess.run([sys.executable, CHEAT, "test", game, *args], capture_output=True, text=True, timeout=120)
    found = {}
    for level, path, text in re.findall(r"^  ([A-Z]+) +([\w.]+(?: \(#\d+\))?): (.*)$", p.stdout, re.M):
        found.setdefault(path.split(".")[-1], []).append((level, text))
    return p.returncode, found, p.stdout + p.stderr


class T(unittest.TestCase):
    def test_leaky(self):
        code, found, out = run(EX / "leaky", "--skip", "Crates")
        self.assertEqual(code, 1)
        for remote, level, text in [
            ("BuyPotion", "BAD", "negative number"), ("BuySword", "BAD", "decides the price"), ("Reward", "BAD", "how much it gets"),
            ("Click", "CHECK", "no limit"), ("Gift", "BAD", "another player loses"), ("Remove", "BAD", "deletes"), ("Attack", "CHECK", "500 studs"),
        ]:
            self.assertTrue(any(l == level and text in t for l, t in found[remote]), (remote, out))

    def test_freeze(self):
        code, found, out = run(EX / "leaky", "--only", "Crates")
        self.assertEqual((code, [l for l, _ in found["Crates"]]), (1, ["BAD"]), out)
        self.assertIn("freezes the whole server", out)

    def test_safe(self):
        code, found, out = run(EX / "safe")
        self.assertEqual(code, 0, out)
        self.assertEqual({k: v[0][0] for k, v in found.items()}, {"Attack": "NONE", "BuyItem": "OK", "BuyPotion": "OK", "Click": "OK"}, out)

    # Take one check out of the safe game: exactly that remote must be reported.
    def test_each_removed_check_is_noticed(self):
        for a, b, remote, level in [
            ("if not whole(amount, 100) then return end", "", "BuyPotion", "BAD"),
            ("player.leaderstats.Coins.Value < price then", "false then", "BuyItem", "BAD"),
            ('if ready(player, "click", 0.2) then player.leaderstats.Coins.Value += 1 end', "player.leaderstats.Coins.Value += 1", "Click", "CHECK"),
            (".Magnitude < 8", ".Magnitude < 1e9", "Attack", "CHECK"),
        ]:
            with self.subTest(remote), tempfile.TemporaryDirectory() as d:
                g = Path(d) / "game"
                shutil.copytree(EX / "safe", g)
                f = g / "ServerScriptService/Game.server.luau"
                s = f.read_text()
                assert a in s, a
                f.write_text(s.replace(a, b))
                _, found, out = run(g)
                self.assertEqual({k for k, v in found.items() if v[0][0] in ("BAD", "CHECK")}, {remote}, out)
                self.assertEqual(found[remote][0][0], level, out)

    def test_data_in_a_module(self):
        _, found, out = run(HERE / "cases/module_data")
        self.assertEqual({k: v[0][0] for k, v in found.items()}, {"Redeem": "CHECK", "Sell": "OK"}, out)

    # Written by a separate critic. Secure games end in _safe, the others have a hole.
    def test_critic_games(self):
        games = sorted(p for p in (HERE / "cases").iterdir() if p.name.endswith(("_safe", "_hole")))
        self.assertGreater(len(games), 30)
        missed = {"plot_free_hole"}  # building for free is not covered; it must say NONE, not OK
        with ThreadPoolExecutor(6) as pool:
            for g, (code, found, out) in zip(games, pool.map(run, games)):
                levels = {l for v in found.values() for l, _ in v}
                with self.subTest(g.name):
                    self.assertNotIn("stopped", out)
                    self.assertTrue(levels, out)
                    if g.name in missed:
                        self.assertEqual(levels, {"NONE"}, out)
                    elif g.name.endswith("_safe"):
                        self.assertNotIn("BAD", levels, out)
                    else:
                        self.assertTrue(levels & {"BAD", "CHECK"}, out)

    def test_same_pretend_roblox_as_save_forge(self):
        other = HERE.parents[1] / "save-forge/skills/save-forge/scripts"
        for f in ("world.luau", "source.luau"):
            self.assertTrue(filecmp.cmp(SKILL / "scripts" / f, other / f, shallow=False), f)


if __name__ == "__main__":
    unittest.main()
