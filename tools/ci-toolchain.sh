#!/usr/bin/env bash
# Linux x86_64, for the Actions runner. Verify both official release archives.
set -euo pipefail
version=4.7.2
cache_dir="${GODOT_TOOLCHAIN:-$HOME/.cache/vector-arcade/godot-$version}"
templates="$HOME/.local/share/godot/export_templates/$version.stable"
mkdir -p "$cache_dir" "$templates"
if [[ ! -f "$cache_dir/verified" ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  base="https://github.com/godotengine/godot-builds/releases/download/$version-stable/Godot_v$version-stable"
  curl --fail --location --retry 3 --silent --show-error "${base}_linux.x86_64.zip" -o "$tmp/editor.zip"
  curl --fail --location --retry 3 --silent --show-error "${base}_export_templates.tpz" -o "$tmp/templates.tpz"
  (cd "$tmp" && sha256sum --check <<'DIGESTS'
cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  editor.zip
f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.tpz
DIGESTS
  )
  unzip -p "$tmp/editor.zip" "Godot_v${version}-stable_linux.x86_64" > "$cache_dir/godot"
  chmod +x "$cache_dir/godot"
  # Cache only the two export targets, rather than 1+ GB of unused platforms.
  python3 - "$tmp/templates.tpz" "$cache_dir" <<'PY'
import shutil, sys, zipfile
from pathlib import Path
out = Path(sys.argv[2]) / 'templates'
with zipfile.ZipFile(sys.argv[1]) as archive:
    for item in archive.infolist():
        name = Path(item.filename)
        if name.parent != Path('templates') or item.is_dir():
            continue
        if name.name == 'web_nothreads_release.zip' or name.name.startswith('windows_') or name.suffix in ('.dll', '.txt'):
            out.mkdir(exist_ok=True)
            with archive.open(item) as src, (out / name.name).open('wb') as dst:
                shutil.copyfileobj(src, dst)
for expected in ('web_nothreads_release.zip', 'windows_release_x86_64.exe'):
    if not (out / expected).is_file():
        sys.exit(f'Missing release template: {expected}')
PY
  touch "$cache_dir/verified"
fi
cp -a "$cache_dir/templates/." "$templates/"
if [[ -n "${GITHUB_PATH:-}" ]]; then echo "$cache_dir" >> "$GITHUB_PATH"; fi
"$cache_dir/godot" --headless --version
