# Wakewright — playable experiment

**[Play in your browser](https://mccarthyah.github.io/Qix-update/)** · [Build checks](https://github.com/mccarthyah/Qix-update/actions/workflows/arcade.yml) · [Design brief](docs/design-direction.md)

Your trail is an obstacle until you bring it home. Then it becomes the road. **Wake Duel** is a single-player territory race on an electric loom: one arena, one speed, one rival, a roaming ripple and two rim patrols. **Free Trace** keeps the original stop-and-draw capture game alongside it for comparison. *Wakewright* is the working title for this playtest, not a final or cleared name.

Both modes run in **Godot 4.7.2** on Windows x64 and the Web. The browser cabinet sends inputs to the same Godot model and displays its scores; it is not a JavaScript reimplementation.

## Make your first cut

1. Select **Wake Duel** and **Launch duel** (or press **Enter**). Your mint shuttle starts coasting right on the bottom rail. It takes corners on its own.
2. Tap **↑**, let it travel a few beats, tap **←**, then **↓**. There is no draw button and you cannot stop or instantly reverse. On a touchscreen, tap the direction pad with one finger.
3. Latch onto the rail at a **different** point. The region the rival can't reach becomes woven ground. Its perimeter becomes a rail: ride it to launch the next cut from farther inside the field.
4. Watch the amber rider. Both heads can hit either live wake. An impact costs **you** a life or stalls **the rival**; a rival hitting your cut doesn't erase it. A head-on tie or edge swap hits both riders. Broken segments of the rival's wake are ageing, but still solid until they disappear. They never decide who owns ground.
5. Keep the pink **ripple** away from your exposed wake, not just your shuttle. Two gold **sparks** patrol the outside rim in opposite directions. Either can intercept you as you try to latch.

Bank **75%** before losing three lives to win. A bank scores one point per newly owned cell; finishing the duel adds 500. The field key and **How to play** change with the mode.

### Switch to chase cam

Overhead is the default. Press **C** or select **Chase cam** below the field to ride behind the shuttle. Switch back at any time, even mid-cut: no restart, new score, or lost filament. The north-up corner map shows owned ground, both wakes, the ripple, both sparks and the riders, including threats behind you.

- **Wake Duel:** tap **A/D** or **←/→** to turn left/right relative to the shuttle. On touch, use the two curved-arrow buttons. From the east-facing start, the first cut above is **three spaced left turns**. The shuttle still coasts and cannot reverse.
- **Free Trace:** hold **W/S** or **↑/↓** to move forward/back. Hold **A/D** or **←/→** to turn once and move straight on that bearing. Release to stop; the usual Draw and precision controls still apply.
- Back overhead, directions are absolute again: up is always the top of the field. Changing lenses preserves the current heading and the same collision, banking and scoring rules.

### Free Trace

Select **Free Trace** above the arena. Move the tracer with **WASD / arrows**; hold **Space** to leave safety. Return to the rim or claimed land to bank the region without the roaming ripple. The ripple can cut an exposed line, and sparks patrol the outside rim. Hold **Shift + Space** for an entire cut to draw slower and score double. On touch, hold **Draw** or **2× draw** while steering with the other hand. Capturing 75% advances a sector; scores and the 500-point clear bonus scale with the sector number.

**Shared controls:** **Enter** starts, continues or replays. **P / Esc** pauses or resumes; **M** toggles sound, **F** fullscreen, **R** opens restart confirmation. Opening a guide or records panel, or losing focus, pauses a live run. Changing mode during a run asks for confirmation.

Each mode has its own personal best and top five. Finished runs and runs ended by restart or mode change are recorded locally. The camera, selected mode and mute preference persist on this device. Existing profiles start overhead. A v1 profile is imported into **Free Trace**, not mixed into duel scores. No account or server is needed; browser records are local to the origin and may be erased by private browsing or clearing site data.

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
- **Windows (local build):** run `python tools/export.py windows`, then launch `build/windows/Wakewright.exe`; the game pack is embedded. Keep the exported graphics libraries and license notices beside it. There is no hosted Windows download.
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

The headless suite covers both rule sets and profile migration. Duel cases include simultaneous head-on hits and edge swaps, a collision on the last edge before banking, stalls, wake expiry, flood-fill on either side of the rival, using a newly built rail, interceptions by both rim sparks, the ripple severing an older segment on the banking beat, relocation into open ground, and a full win against all moving enemies. Camera tests check actual follow position and bearing, live-cut preservation and lens-relative steering. To exercise the exported Web game with Chromium and Node.js:

```sh
npm ci --prefix tests/browser
CHROME_BIN=/path/to/chromium npm --prefix tests/browser test
```

The browser test plays the **real WASM** under a nested URL without cross-origin isolation. It switches cameras mid-cut, banks with keyboard and touch, coasts into a real rim patrol, tests mode confirmation, pause/restart/fullscreen, and reloads separate scoreboards and camera preferences from the local profile.

## Project map

- `game/lattice_run.gd` — shared vertex/edge grid, ownership flood, scoring and run lifecycle.
- `game/wake_run.gd` — fixed beats, simultaneous move resolution, queued steering, rival and expiring wake. Rival strands never enter the ownership walls array.
- `game/patrolled_run.gd` — shared roaming ripple, opposed rim sparks, contact geometry and heading.
- `game/run.gd` — Free Trace movement and precision drawing.
- `game/field.gd` — overhead field, animated enemies, woven land, camera switch and tactical map.
- `game/chase_view.gd`, `game/loom_mesh.gd`, `game/ripple_shape.gd` and `game/*.gdshader` — the optional 3D view: rider-following camera, procedural hulls, ribbons, machines and grid. The renderer reads the simulation; it has no separate gameplay physics.
- `game/main.gd`, `game/profile.gd`, `game/native.gd` — input/audio, local ledgers, native cabinet and web bridge.
- `web/` — responsive HTML cabinet, dialogs, keyboard/touch controls and locally served fonts.
- `assets/`, `tools/make_{art,loom_art,sounds}.py` — original vector artwork and synthesized cues with editable generators. Regeneration is optional.

## Provenance

The [dated brief](docs/design-direction.md) records the behavior-level design inputs and clean-room boundaries. The earlier capture prototype was inspired by a [public description of Qix](https://en.wikipedia.org/wiki/Qix); no original arcade or film code, assets, soundtrack or level data were used. This is an independent project, not an official release or a claim of a formal two-team clean room.

The [asset register](docs/asset-provenance.md) identifies original work, third-party authors, sources and licenses. Godot notices and the licensed fonts' OFLs accompany both exports.
