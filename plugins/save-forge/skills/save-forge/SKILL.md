---
name: save-forge
description: Finds out how a Roblox game loses or duplicates player data by running its real save script outside Roblox against server crashes, shutdowns, teleports, DataStore outages, Robux purchases and old saves. Use when the user mentions Roblox DataStores, saving, data loss, wiped or rolled back progress, duped items, ProfileStore, ProcessReceipt, session locking, or is about to publish or update a Roblox game that saves data, and after writing or changing any save code.
---

# Save Forge

Data loss hardly ever shows up in Studio, because it needs two servers, an outage or
a crash. This tool pretends all of that and runs the game's own script in it.
`save.py` below is `scripts/save.py` in this skill's folder. Needs Python 3.9+; run
`python save.py setup` once.

## Workflow

1. **Get the game.** A `.rbxl` place file (Studio: File > Save to File), a Rojo
   project, a folder of `.luau` files or one script. If they only pasted a script,
   save it as `Data.server.luau`. If you change a game, work on a copy or in git.
2. **Run it:** `python save.py test game.rbxl`. With no setup it follows the first
   number in the player's `leaderstats`.
3. **If it says BROKEN**, nothing was tested. Usually the real number is not in
   leaderstats, or it changes by itself (passive income). Read the save code and write
   `save-test.luau` next to the game (below).
4. **Explain each problem** as something a player would notice ("teleport to a trade
   server and you lose what you just earned"), worst first. The timeline shows how.
5. **Ask before changing the game.** Show the list and the fixes you suggest, and wait
   for their OK. Then fix, run again until it passes, and show before and after.
   For missing session locking, recommend ProfileStore over writing your own; `examples/profilestore` shows it with safe
   purchases. Switching changes how data is stored, so old saves must be moved over:
   always run `--old` with the version that is live now.
6. **Before an update:** `python save.py test new.rbxl --old live.rbxl`.

## save-test.luau

```lua
return {
	-- the number to follow (coins, level, item count); nil until it has loaded
	Get = function(player, ctx)
		local data = ctx.require("ServerScriptService.DataManager").Get(player)
		return data and data.Coins
	end,
	-- how the game really gives some
	Add = function(player, amount, ctx)
		ctx.require("ServerScriptService.DataManager").AddCoins(player, amount)
	end,
	-- optional: run only these scripts, when others need things that are missing here
	Scripts = { "ServerScriptService.Data" },
	-- optional: a developer product, and how much it adds to the number
	Product = { Id = 123456, Gives = 500 },
}
```

`ctx.require(path)` gives the module the game itself is using, `ctx.game` is the game,
`ctx.shared` is its `_G`. With `--old`, the same file is used for both versions; if the
script has another name there, add `OldScripts`. Follow a number that matters, and
repeat with a second one if items are saved apart from coins.

## Be honest about the result

- It is a pretend Roblox, with bad luck on purpose. A failure means "this can happen",
  not "this happens every time". A pass means these situations are safe, not that data
  can never be lost.
- Pass on every "Not tested" line and every "not pretended here" line it prints.
- Not covered: trades between two players, DataStore version history, the
  4 MB limit, and DataStores that slow down because of too many requests (it only
  counts them). After a fix, still test once in a private published place.
