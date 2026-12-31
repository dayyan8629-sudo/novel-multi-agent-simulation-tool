---
name: setup
description: Set up or query Ripple, which re-runs the user's real commands before and after each request and reports which results changed. Use when the user says "set up ripple", "watch this result", "what changed in my results", "which request changed this number", or when they complain that something that used to be right changed.
---

The tool is `node "${CLAUDE_PLUGIN_ROOT}/ripple.mjs"`. Run it from the project root.

- `watch "<command>" --name "<plain name>"` starts watching a result
- `unwatch "<plain name>"`, `list`
- `check` shows what this request has changed so far
- `log` shows past changes; `why "<text>"` finds which request changed a value

## Setting up

1. Find 1 to 5 commands whose output the user actually relies on: a report, a total, a generated page, a simulation score. Prefer real data over test suites.
2. Only pick commands that finish in under 20 seconds and stay inside the project folder. Ripple runs them in throwaway copies, but it cannot undo anything outside the folder. Never watch a command that sends, posts, deploys, pays, deletes, or writes to a remote database.
3. `.env` files are not copied, so commands that need them will fail. Pick others.
4. Tell the user in plain words what you plan to watch and get their OK before the first `watch`.
5. If no such command exists (for example a browser game), offer to write a small read-only script that prints the numbers the user cares about.

## When Ripple reports a change you did not mention

Do not defend it. For each result say what it was, what it is now, and whether the request called for it. If it did not, fix it, or ask if you cannot tell. Never edit the watched command to silence a report.
