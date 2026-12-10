# QIX: Neon Edition

A playable, original-art reimagining of the territory-capture arcade game, built in **Godot 4.7.2** for the web and Windows x64. The animated wireframe Qix, simulation, collision detection, sound effects, and local records are all implemented in Godot. The browser cabinet adds responsive HTML controls around the real WebAssembly export; there is no separate JavaScript game.

**[Play the web cabinet](https://mccarthyah.github.io/Qix-update/)** · **[Build checks](https://github.com/mccarthyah/Qix-update/actions/workflows/arcade.yml)**

The published game is the original territory-capture prototype. See the [independent design brief](docs/design-direction.md) for the proposed continuous-motion trail mode, new title candidates, and asset-provenance rules. The proposed mode and names are not in the current release.

## Play

1. Press **Enter** or **Start game**. The patterned standby field is an attract screen; a new run starts with an empty field and three lives.
2. Move the mint diamond along the rim. Hold **Space** and move into the field to draw a trail. You can release Space after leaving safety.
3. Return to the rim or captured territory. The area **not containing the Qix** fills in and earns points. Protect the entire exposed trail, avoid crossing it, and stay away from the amber Sparx patrolling the rim.
4. Claim **75%** to advance. Each sector increases the challenge. A capture earns one point per cell times the sector number; an entirely slow-drawn line is worth double. Clearing a sector awards a further 500 points times the sector number.

| Control                   | Action                                                                                   |
| ------------------------- | ---------------------------------------------------------------------------------------- |
| Arrow keys / WASD         | Move in four directions                                                                  |
| Space + direction         | Leave the rim and draw                                                                   |
| Shift + Space + direction | Precision draw: slower movement, double points; keep Shift held for the whole cut        |
| Enter                     | Start, pause/resume, reconnect, advance, or replay                                       |
| P / Esc                   | Pause or resume (Esc closes an open dialog or exits fullscreen first)                    |
| M / F / R                 | Toggle audio / fullscreen / confirm a restart                                            |
| Touchscreen web           | Hold **Draw** or **2× draw** with one finger and steer on the direction pad with another |

The best score and sound preference persist locally. Finished and restarted runs populate a five-entry records table. No account or server is needed. Switching away pauses the game. Browser storage is origin-specific; private browsing and clearing site data may erase records.

## Run in Godot

Open `project.godot` in the standard **Godot 4.7.2 stable** editor and press **F6** on `game/cabinet.tscn`, or **F5** to run the project. The desktop build has its own native cabinet, records, guide, and controls. No add-ons, .NET installation, asset downloads, or external services are required.

## Build locally

Install the **matching 4.7.2 export templates** using **Editor → Manage Export Templates**. With `godot` on your PATH and Python 3 installed:

```sh
python tools/export.py all        # or: web / windows
python -m http.server 8000 --directory build/web
```

Open `http://localhost:8000` to play. Serve the web export over HTTP(S), not `file://`. The production cabinet uses relative paths and single-threaded WebAssembly with WebGL 2, so it works under a GitHub Pages project URL without COOP/COEP headers.

- **Web:** publish the **entire** `build/web/` directory, including `engine/`. `index.html` is the accessible web cabinet.
- **Windows (local build):** run `python tools/export.py windows`, then launch `build/windows/Qix-Neon-Edition.exe`; the game pack is embedded. Keep the exported graphics libraries and license notices beside it. There is no hosted Windows download.
- For an editor installed outside PATH, pass `--godot "/path/to/godot"` or set `GODOT_BIN`.
- The **Web** and **Windows Desktop** presets also work in Godot's Export dialog. The Web preset alone produces a standalone Godot-native UI; `tools/export.py` additionally packages the responsive browser shell.

## Automatic publishing

`.github/workflows/arcade.yml` uses separate temporary Linux and Windows runners. Each starts from a fresh source checkout. The dependency cache contains only the verified stock Godot editor and export templates, never project builds.

- **Pull requests to `main`:** test both platforms without publishing or uploading either game export.
- **Windows:** build and launch the executable on the same Windows runner, then discard `build/windows/` even if the smoke test fails. The project executable is never uploaded, cached, or attached to a release.
- **Web:** after both jobs pass on `main`, deploy `build/web/` to GitHub Pages. The workflow's only build artifact is the web-only Pages deployment package, staged for one day. A manual dispatch on `main` can redeploy it.

Pages in this repository uses **Settings → Pages → Build and deployment → Source: GitHub Actions**. Select that setting once when using this project in a new repository. No PAT, deploy key, publishing branch, or committed build outputs are needed.

## Tests

```sh
godot --headless --import
godot --headless --script tests/run_tests.gd
```

The simulation suite checks boundary movement, exact flood-fill area, repeat captures, precision scoring, enemy and self-trail collisions, respawns, game-over, pause and sector transitions. To test an exported web build with Chromium and Node.js:

```sh
npm ci --prefix tests/browser
CHROME_BIN=/path/to/chromium npm --prefix tests/browser test
```

The browser test serves the actual export under a nested URL without cross-origin isolation. It plays a capture with the keyboard and another with simultaneous touch contacts, checks pause/records/restart/fullscreen, and verifies that the best score and mute preference survive a reload.

## Project map

- `game/run.gd` — renderer-independent lattice simulation. Trails block **edges** between cells; a flood from the Qix identifies the region that must stay open.
- `game/field.gd` — animated vector renderer and cached territory geometry.
- `game/main.gd`, `game/native.gd` — input, audio, persistence, native UI, and the small web bridge.
- `web/` — responsive cabinet, accessible dialogs, keyboard and multitouch controls, locally bundled fonts.
- `assets/`, `tools/make_art.py`, `tools/make_sounds.py` — original artwork and synthesized cues. Regeneration is optional.

## Credits

Inspired by [Qix](https://en.wikipedia.org/wiki/Qix), the 1981 arcade game by Randy and Sandy Pfeiffer, published by Taito. This is an independent homage, not an official Taito release. No original game code, sounds, sprites, or cabinet art are used.

Godot is MIT-licensed; its notices are in `licenses/`. Chakra Petch, DM Sans, and IBM Plex Mono are used under the SIL Open Font License; notices are in `assets/fonts/` and included with both exports. Web fonts are locally served Latin subsets, with cabinet-specific internal family names.
