# novel-multi-agent-simulation-tool

This repository holds **Ripple**, a Claude Code plugin that shows which of your real results changed after each request, and makes Claude explain any it did not mention.

```
claude plugin marketplace add dayyan8629-sudo/novel-multi-agent-simulation-tool
claude plugin install ripple@ripple-market
```

It also holds **[Save Forge](plugins/save-forge)**, which finds out how a Roblox game loses player data by running its real save script against crashes, teleports, outages and old saves:

```
claude plugin install save-forge@ripple-market
```

And **[Cheat Forge](plugins/cheat-forge)**, which plays a cheater against your own Roblox game, offline, and shows what they would get:

```
claude plugin install cheat-forge@ripple-market
```

For Ripple, open a project and say "set up ripple". Needs Node 18 or newer. How it works, safety and limits: [plugins/ripple/README.md](plugins/ripple/README.md).

## Where the idea came from

Four agents acted out real work with Claude and logged where it went wrong. Their files are in [simulations](simulations). All people, customers, prices and invoices in them are made up, and each agent played both the user and Claude. The projects are left as the agents left them, including their bugs.

| Simulation | Notes |
|---|---|
| [Coding over several days](simulations/coding-over-several-days) | `friction.log` |
| [Beginner making a game](simulations/beginner-making-a-game) | `log.md`, playable `game.html` |
| [Reviewing a big finished task](simulations/reviewing-a-big-task) | `SUMMARY.md` is what the user was told, `audit.py` checks it (kept as a record; it points at folders that no longer exist) |
| [Running a small business](simulations/running-a-small-business) | `friction_log.md` |

The same problem came up in all four: a result the user relied on changed, and nobody noticed.

## License

[PolyForm Noncommercial 1.0.0](LICENSE). You may use, change and share this for free for noncommercial purposes. You may not sell it or use it commercially. Save Forge and Cheat Forge have an [additional permission](plugins/save-forge/ADDITIONAL-PERMISSION.md): you may use them on games that earn money.
