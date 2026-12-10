#!/usr/bin/env python3
"""Export one or both platforms using the installed Godot editor and templates."""
import argparse
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"


def copy_notices(destination):
    notices = destination / "licenses"
    shutil.copytree(ROOT / "licenses", notices, dirs_exist_ok=True)
    for license_file in (ROOT / "assets/fonts").glob("*OFL.txt"):
        shutil.copy2(license_file, notices)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=("web", "windows", "all"), nargs="?", default="all")
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    args = parser.parse_args()
    godot = [args.godot, "--headless", "--path", str(ROOT)]
    BUILD.mkdir(exist_ok=True)
    (BUILD / ".gdignore").touch()
    subprocess.run(godot + ["--import"], check=True)
    if args.platform in ("web", "all"):
        site = BUILD / "web"
        engine = site / "engine"
        engine.mkdir(parents=True, exist_ok=True)
        subprocess.run(godot + ["--export-release", "Web", str(engine / "index.html")], check=True)
        shutil.copytree(ROOT / "web", site, dirs_exist_ok=True, ignore=shutil.ignore_patterns(".gdignore"))
        # This directory is generated; don't ship retired sprites on repeat exports.
        art = site / "art"
        if art.exists():
            shutil.rmtree(art)
        shutil.copytree(ROOT / "assets/art", art, ignore=shutil.ignore_patterns("*.import"))
        copy_notices(site)
        (site / ".nojekyll").touch()
        for name in ["index.wasm", "index.js", "index.pck"]:
            if not (engine / name).is_file():
                raise SystemExit(f"Missing exported runtime: {name}")
        print(f"Web cabinet: {site / 'index.html'}")
    if args.platform in ("windows", "all"):
        windows = BUILD / "windows"
        windows.mkdir(parents=True, exist_ok=True)
        exe = windows / "Wakewright.exe"
        subprocess.run(godot + ["--export-release", "Windows Desktop", str(exe)], check=True)
        if not exe.is_file():
            raise SystemExit("Windows executable was not created")
        copy_notices(windows)
        print(f"Windows cabinet: {exe}")


if __name__ == "__main__":
    main()
