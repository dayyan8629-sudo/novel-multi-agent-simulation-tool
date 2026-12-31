# Cheat Forge

Play a cheater against your own Roblox game, before a real one does.

Cheaters can call every RemoteEvent in your game with any values they like. Cheat Forge
runs your real server scripts in a pretend Roblox on your computer, tries hundreds of
those calls on every remote, and shows what a cheater would **get**:

```
  BAD     ReplicatedStorage.Remotes.BuyPotion: a negative number turns paying into earning (leaderstats.Coins: 10000 -> 60000)
          Cheat: ReplicatedStorage.Remotes.BuyPotion:FireServer(-1000)
          Fix: Refuse anything that is not a whole number of at least 1: ...
```

It finds negative amounts, rewards and prices chosen by the client, missing cooldowns,
stealing from or kicking other players, deleting objects, debts, infinite and NaN money,
attacks from across the map, and single calls that freeze the server.

## Install

```
claude plugin marketplace add dayyan8629-sudo/novel-multi-agent-simulation-tool
claude plugin install cheat-forge@ripple-market
```

Needs Python 3.9 or newer. Then give Claude your `.rbxl` file (Studio: File > Save to
File) and ask *"can my game be exploited?"*

Without Claude:

```
python skills/cheat-forge/scripts/cheat.py setup
python skills/cheat-forge/scripts/cheat.py test game.rbxl
```

If your player data is not in leaderstats, values or attributes, see `cheat-test.luau` in
[SKILL.md](skills/cheat-forge/SKILL.md).

## How far to trust it

- `BAD` was replayed in a fresh game and happened again. `CHECK` depends on your rules.
- `NONE` means nothing it sent did anything, so that remote was not really tested.
- No findings is no proof of safety. Free building, speed and fly hacks, and tricks that need several
  remotes in a row, are not covered.
- It cannot reach live games. It does run the scripts in the file you give it, inside
  Lune's Luau sandbox, so only test games you trust.

## Tests

`python plugins/cheat-forge/test/test_cheat_forge.py`

## License

[PolyForm Noncommercial 1.0.0](LICENSE) with an [additional permission](ADDITIONAL-PERMISSION.md):
use it on any game, including ones that earn money, but do not sell the tool.
