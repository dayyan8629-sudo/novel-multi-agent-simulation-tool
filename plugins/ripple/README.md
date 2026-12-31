# Ripple

After every request, Ripple re-runs the commands whose results you care about on your project **before and after** Claude's work, and shows you what changed:

```
Ripple: this request changed 4 lines in your results
Billing report
    2026-11-03 acme 60m kickoff call  ->  2026-11-03 acme 50m kickoff call
    ...
    TOTAL 2.75h $220.00  ->  TOTAL 2.18h $174.67
```

If a result changed and Claude did not say so, Claude is stopped once and has to tell you what it was, what it is now, and whether you asked for it. When nothing changed, Ripple says nothing.

## Install

Needs Node 18 or newer. Git is not required.

```
claude plugin marketplace add dayyan8629-sudo/novel-multi-agent-simulation-tool
claude plugin install ripple@ripple-market
```

Then open a project in Claude Code and say **"set up ripple"**.

## Use

Ask Claude, or run `node ripple.mjs <command>` from your project:

| Command | What it does |
|---|---|
| `watch "<command>" --name "<name>"` | watch a result |
| `list`, `unwatch "<name>"` | manage watches |
| `check` | what has this request changed so far? |
| `log` | past changes, with the request that caused each |
| `why "174.67"` | which request changed this value? |

## Safety

- Watched commands run in temporary copies, so they cannot change the files in your project folder. **This is not a full sandbox**: a command that sends email, calls an API or writes outside the folder really does that, several times. Only watch commands that are safe to repeat.
- `node_modules` and virtual environments are linked, not copied. `.env` files are never copied.
- Watches are stored in your home folder (`~/.ripple`), so a project you download cannot make Ripple run anything.
- Ripple itself makes no network requests. Your requests and changed results are logged in `~/.ripple` as plain text.

## Limits

- It needs a command that prints or writes a result. For a browser game, that means a small script first.
- "Did Claude mention it?" is a text check on the numbers or words that changed. It can be wrong both ways. The list you see is always complete up to its length limit, whatever Claude said.
- Edits you make yourself while Claude is working count toward that request.
- Projects over 100 MB or 10,000 files, and commands over 20 seconds, are not checked. Ripple tells you when that happens.

Tests: `node --test test/*.test.mjs`

## License

[PolyForm Noncommercial 1.0.0](LICENSE). You may use, change and share this for free for noncommercial purposes. You may not sell it or use it commercially.
