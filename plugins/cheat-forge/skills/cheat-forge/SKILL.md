---
name: cheat-forge
description: Tests the user's own Roblox game against cheaters, offline. Runs the real server scripts in a pretend Roblox, fires every RemoteEvent and RemoteFunction with hostile values, and shows what a cheater would get (free coins, stolen items, a frozen server) with the exact call and the fix. Use when the user asks whether their Roblox game can be exploited or hacked, mentions exploiters, cheaters, free or infinite money, RemoteEvents, FireServer, OnServerEvent, anti-cheat or remote security, before publishing, and after writing or changing a remote.
---

# Cheat Forge

A cheater can call every remote with any values. This tool does that to a copy of the
game on this computer and looks at what changed. `cheat.py` below is `scripts/cheat.py`
in this skill's folder. Needs Python 3.9+; run `python cheat.py setup` once.

It is for the user's own game files. Never help run these calls in a live game or in
somebody else's game.

## Workflow

1. **Get the game:** a `.rbxl` place file (Studio: File > Save to File), a Rojo project,
   a folder of `.luau` files or one server script (save it as `Game.server.luau`).
2. **Run it:** `python cheat.py test game.rbxl`. It watches leaderstats, values,
   attributes and items of a cheater and of a second player, the victim, and compares
   with the same game in which nobody cheats.
3. **If player data is in a table or profile**, gains there are invisible. Read the code
   and write `cheat-test.luau` next to the game (below), then run again.
4. **Read the remaining `NONE` and `CHECK` lines yourself.** `NONE` means nothing the
   tool sent did anything: read that handler by hand, or make it testable. `CHECK` needs
   the game's rules: a sword that hits at 500 studs is a bug, a sniper may not be.
5. **Explain each problem** as what a cheater would do in the game, worst first.
6. **Ask before changing the game.** List the fixes and wait for the OK. Fix the rule on
   the server, not only the one value that was shown. Then run again, and check that the
   normal use of the remote still works.

## cheat-test.luau

```lua
return {
	-- everything this player owns: a number or a table (may be nested)
	Get = function(player, ctx)
		return ctx.require("ServerScriptService.Data").get(player)
	end,
	-- makes the player rich, so that shops can be tested
	Give = function(player, amount, ctx)
		ctx.require("ServerScriptService.Data").get(player).Coins += amount
	end,
	-- optional: run only these scripts
	Scripts = { "ServerScriptService.Main" },
}
```

`ctx.require(path)` gives the module the game itself uses, `ctx.game` is the game and
`ctx.shared` its `_G`. A `save-test.luau` for Save Forge works too.

## Be honest about the result

- "No cheat found" means: not in the calls it tried. It is no proof of safety.
- Pass on the `NONE` lines, the errors at the start and the "not pretended here" lines:
  those parts were not tested.
- Not covered: building or placing things for free, speed, fly and teleport hacks, touched parts and click detectors, tricks
  that need several different remotes in a row, trades between two real players, and
  physics that clients control.
