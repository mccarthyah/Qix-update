#!/usr/bin/env python3
"""Install a pinned stock Godot editor and the CI host's release template.

Only verified upstream tools go in the Actions cache, never a project or export.
The Linux job exports Web; the Windows job builds and runs its own native game.
"""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

VERSION = "4.7.2"
PREFIX = f"Godot_v{VERSION}-stable"
BASE_URL = f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}-stable"
EDITORS = {
    "linux": ("linux.x86_64", "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4"),
    "win32": ("win64.exe", "731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953"),
}
TEMPLATES_SHA256 = "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"


def verified_download(directory, filename, expected):
    path = directory / filename
    subprocess.run([
        "curl.exe" if os.name == "nt" else "curl", "--fail", "--location", "--retry", "3",
        "--silent", "--show-error", "--output", str(path), f"{BASE_URL}/{filename}",
    ], check=True)
    digest = hashlib.sha256()
    with path.open("rb") as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != expected:
        raise SystemExit(f"Checksum mismatch: {filename}")
    return path


def copy_member(archive, name, destination):
    with archive.open(name) as src, destination.open("wb") as dst:
        shutil.copyfileobj(src, dst)


def main():
    if sys.platform not in EDITORS:
        raise SystemExit("This installer is for Linux and Windows x64 CI runners.")
    windows = sys.platform == "win32"
    suffix, editor_hash = EDITORS[sys.platform]
    home = Path.home()
    cache = home / ".cache" / "vector-arcade" / "toolchain" / f"{VERSION}-{sys.platform}"
    stock = cache / "templates"
    stock.mkdir(parents=True, exist_ok=True)
    editor = cache / ("godot.exe" if windows else "godot")
    required = "windows_release_x86_64.exe" if windows else "web_nothreads_release.zip"
    marker = cache / "verified"
    if not (marker.exists() and editor.is_file() and (stock / required).is_file()):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            editor_name = f"{PREFIX}_{suffix}"
            with zipfile.ZipFile(verified_download(tmp, editor_name + ".zip", editor_hash)) as archive:
                copy_member(archive, editor_name, editor)
            editor.chmod(0o755)
            with zipfile.ZipFile(verified_download(tmp, f"{PREFIX}_export_templates.tpz", TEMPLATES_SHA256)) as archive:
                copy_member(archive, "templates/" + required, stock / required)
                if windows:
                    # The Compatibility renderer may also export stock graphics libraries.
                    for info in archive.infolist():
                        parts = info.filename.split("/")
                        if len(parts) == 2 and parts[0] == "templates" and parts[1].endswith(".dll"):
                            copy_member(archive, info, stock / parts[1])
        marker.touch()
    data = Path(os.environ["APPDATA"]) / "Godot" if windows else home / ".local" / "share" / "godot"
    shutil.copytree(stock, data / "export_templates" / f"{VERSION}.stable", dirs_exist_ok=True)
    with open(os.environ["GITHUB_PATH"], "a", encoding="utf-8") as env_path:
        print(cache, file=env_path)
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as env:
        print(f"GODOT_BIN={editor}", file=env)
    subprocess.run([str(editor), "--headless", "--version"], check=True)


if __name__ == "__main__":
    main()
