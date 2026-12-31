#!/usr/bin/env python3
"""Save Forge: find out how a Roblox game loses player data, before players do.

  save.py setup                      fetch Lune once (runs Luau outside Roblox)
  save.py test <game>                <game>: .rbxl/.rbxlx place, Rojo project, folder, or one script
      --old <older version>          also test that the update still reads old saves
      --config save-test.luau        how to read the game's number (found by itself next to the game)
      --only teleport                run only the tests whose name has this word
      --verbose                      show everything that happened
"""
import os, platform, subprocess, sys, urllib.request, zipfile
from pathlib import Path

LUNE = "0.9.4"
EXE = ".exe" if os.name == "nt" else ""
TOOLS = Path(os.environ.get("SAVE_FORGE_HOME") or Path.home() / ".cache" / "save-forge")
BIN = TOOLS / f"lune-{LUNE}{EXE}"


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


def main():
    args = sys.argv[1:]
    if args[:1] == ["setup"]:
        return setup()
    if args[:1] != ["test"] or len(args) < 2:
        sys.exit(__doc__)
    if not BIN.exists():
        sys.exit("Run `save.py setup` first.")
    script = Path(__file__).resolve().parent / "saveforge.luau"
    try:
        sys.exit(subprocess.run([str(BIN), "run", str(script), "--", *args[1:]], timeout=300).returncode)
    except subprocess.TimeoutExpired:
        sys.exit("Save Forge stopped after 5 minutes. A script in the game probably loops without task.wait().")


if __name__ == "__main__":
    main()
