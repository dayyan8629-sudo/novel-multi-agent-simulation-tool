#!/usr/bin/env python3
"""Cheat Forge: play a cheater against your own Roblox game, offline.

  cheat.py setup                   fetch Lune once (runs Luau outside Roblox)
  cheat.py test <game>             <game>: .rbxl/.rbxlx place, Rojo project, folder, or one script
      --config cheat-test.luau     what a player owns, if it is not in leaderstats (found by itself)
      --only Buy,Sell              only these remotes
      --skip Chat                  leave these out
      --calls 1000                 more different calls for each remote (normally 400)
"""
import os, platform, queue, subprocess, sys, threading, urllib.request, zipfile
from pathlib import Path

LUNE = "0.9.4"
EXE = ".exe" if os.name == "nt" else ""
TOOLS = Path(os.environ.get("SAVE_FORGE_HOME") or Path.home() / ".cache" / "save-forge")  # shared with Save Forge
BIN = TOOLS / f"lune-{LUNE}{EXE}"
STUCK = 12  # seconds one call may take before the server counts as frozen


def setup():
    if not BIN.exists():
        TOOLS.mkdir(parents=True, exist_ok=True)
        system = {"Darwin": "macos", "Windows": "windows"}.get(platform.system(), "linux")
        arch = "aarch64" if platform.machine().lower() in ("arm64", "aarch64") else "x86_64"
        z = TOOLS / "lune.zip"
        urllib.request.urlretrieve(f"https://github.com/lune-org/lune/releases/download/v{LUNE}/lune-{LUNE}-{system}-{arch}.zip", z)
        with zipfile.ZipFile(z) as f:
            BIN.write_bytes(f.read("lune" + EXE))
        z.unlink()
        BIN.chmod(0o755)
    print("ready:", BIN)


def limit_memory():
    import resource
    resource.setrlimit(resource.RLIMIT_AS, (4 << 30, 4 << 30))


def attack(args):
    """Run once. Returns (exit code or None if it froze, output, last call)."""
    script = Path(__file__).resolve().parent / "cheatforge.luau"
    p = subprocess.Popen([str(BIN), "run", str(script), "--", *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                         encoding="utf-8", errors="replace", preexec_fn=limit_memory if sys.platform == "linux" else None)
    out, lines, last, noise = [], queue.Queue(), None, []
    reader = threading.Thread(target=lambda: out.append(p.stdout.read()), daemon=True)
    reader.start()

    def pump():
        for line in p.stderr:
            lines.put(line)
        lines.put(None)
    threading.Thread(target=pump, daemon=True).start()
    while True:
        try:
            line = lines.get(timeout=STUCK)
        except queue.Empty:
            p.kill()
            p.wait()
            reader.join()
            return None, "".join(out), last
        if line is None:
            break
        if line.startswith("~"):
            last = line[1:].rstrip("\n").split("\t", 1)
        else:
            noise.append(line)
    code = p.wait()
    reader.join()
    if code not in (0, 1, 2):  # ran out of memory: the same as frozen for the players
        return None, "".join(out), last
    if noise:
        print("".join(noise[-10:]), file=sys.stderr)
    return code, "".join(out), last


def main():
    args = sys.argv[1:]
    if args[:1] == ["setup"]:
        return setup()
    if args[:1] != ["test"] or len(args) < 2:
        sys.exit(__doc__)
    if not BIN.exists():
        sys.exit("Run `cheat.py setup` first.")
    args, frozen, skip = args[1:], [], []
    for _ in range(20):
        extra = ["--nohuge", ",".join(f[0] for f in frozen)] if frozen else []
        code, out, last = attack(args + extra)
        if code is not None:
            break
        if last is None:
            sys.exit("The game froze while starting, before any attack. A script probably loops without task.wait().")
        if any(f[0] == last[0] for f in frozen):  # freezes even without huge numbers
            print(out)
            sys.exit(f"{last[0]} freezes the server again with: {last[1]}\nStopped. Fix it, or leave it out with --skip.")
        frozen.append(last)
    # a remote that freezes the server is not OK, whatever the milder calls did
    print("\n".join(l for l in out.rstrip().split("\n") if not any(l.startswith(("  OK ", "  NONE ")) and l[10:].startswith(f[0] + ":") for f in frozen)))
    for path, call in frozen:
        print(f"\n  BAD     {path}: one call freezes the whole server for everybody\n          Cheat: {call}\n"
              "          Fix: check the number before looping over it: whole, at least 1, and below a sensible maximum.")
    if frozen:
        print(f"\n{len(frozen)} more serious problem{'s' if len(frozen) > 1 else ''} (freezing), not counted above.")
    sys.exit(1 if frozen else code)


if __name__ == "__main__":
    main()
