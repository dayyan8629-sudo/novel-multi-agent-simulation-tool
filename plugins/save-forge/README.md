# Save Forge

Find out how your Roblox game loses player data, before your players do.

Save bugs hardly ever show up in Studio, because they need a crash, an outage or two
servers. Save Forge runs your game's own save script in a pretend Roblox, makes all of
that happen in about a second, and shows what went wrong:

```
  OK      Leave and come back: kept 100
  LOST    Teleport to another server: should have 150, has 50. The two servers overwrote each other.
          Fix: Use session locking (ProfileStore does this for you): the new server must wait until the old one has saved.
          01:19  Server 1  player leaves
          01:20  Server 2  player joins
          01:20  Server 2  read "1" -> nothing saved
          01:20  Server 1  saved "1" = 100
          01:35  Server 2  the new server loaded OLD data
```

## What it tries

Leaving and coming back, a shutdown with 10 players, a server crash, teleporting, going to
another server and back, a DataStore outage while joining and while playing, leaving before
the data has loaded, a failed save, and a save that worked but reported an error. Also, if
you tell it how: Robux purchases (crash right after paying, outage while paying, the same
purchase sent twice) and players from an older version joining your update.

## Install

```
claude plugin marketplace add dayyan8629-sudo/novel-multi-agent-simulation-tool
claude plugin install save-forge@ripple-market
```

Needs Python 3.9 or newer. Then ask Claude: *"check my save script"* or *"is this update
safe for old saves?"*, and give it your `.rbxl` file (Studio: File > Save to File) or your script.

Without Claude:

```
python skills/save-forge/scripts/save.py setup
python skills/save-forge/scripts/save.py test game.rbxl
python skills/save-forge/scripts/save.py test new.rbxl --old live.rbxl
```

If your number is not in `leaderstats`, or you want purchases tested, see `save-test.luau`
in [SKILL.md](skills/save-forge/SKILL.md).

## How far to trust it

It is a pretend Roblox with bad luck on purpose. A failure means it *can* happen, not that
it happens every time. A pass covers these situations only. It never touches your real
DataStores, and nothing is uploaded. It does run the scripts in the file you give it on
your computer, inside Lune's Luau sandbox, so only test games you trust.

## Tests

`python plugins/save-forge/test/test_save_forge.py`. They take one protection at a time out
of a good script and check that exactly the right test notices, run
scripts in many styles, and check that
[ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) passes everything.

## License

[PolyForm Noncommercial 1.0.0](LICENSE) with an [additional permission](ADDITIONAL-PERMISSION.md):
use it on any game, including ones that earn money, but do not sell the tool.
