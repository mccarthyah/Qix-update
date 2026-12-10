# Independent design brief — bank the wake

**Behavioral brief · 2026-12-10.** Implemented as the **Wake Run** playtest, alongside the original **Free Trace** control mode. *Wakewright* is the cabinet's working title for the experiment; a permanent name and any clearance decision are still open. [Play](https://mccarthyah.github.io/Qix-update/) · [Controls and checks](../README.md) · [Asset register](asset-provenance.md)

## The hook

**Your trail is an obstacle until you bring it home. Then it becomes the road.**

Pilot a single shuttle that moves continuously over a field. Leave your rail, route your live wake away from the roaming ripple, and latch onto a different point on the rail. The ground you bank changes where you can launch your next cut. Short cuts are quick to close; a long cut leaves more filament for the ripple to hit.

### One playable experiment

- **Steer, don't stop.** Coast one edge per beat at 14 beats per second. Tap a perpendicular direction to turn; no braking or instant reversal. Follow the rail around corners until you deliberately turn into open space.
- **Read three enemies.** The ripple roams in open territory and rebounds from the weave. It can sever any part of an exposed cut. Two sparks circle the outside rim in opposite directions. A spark can intercept the shuttle as it tries to latch. Your own unbanked wake is also solid to you.
- **Bank at home.** At a new rail point, resolve hits before awarding land. Flood open cells from the ripple’s current cell; your completed cut and already woven land are the boundaries. The ripple’s side stays open, even when it is smaller. No enemy is moved to make a bank work.
- **Ride what you build.** Once banked, the cut is no longer a hazard. Ride its border, then turn off it to start the next cut. Bank 75% before losing three lives. For example, turn up from the bottom rail, left for a few beats, then down before a spark reaches your exit.

The visual direction is an **electric loom**: a split shuttle with a copper bobbin lays bright filament, and banked territory fills with woven hatching. A plucked-string tone resolves into a chord when the cut banks. No motorcycle silhouette, film costume, franchise terminology, recognizable score or copied arena layout is needed.

### Implementation and playtest

`game/patrolled_run.gd` supplies both modes with the ripple, the rim sparks and the protected flood seed. `game/lattice_run.gd` owns the 96 × 44 cell grid and capture flood. `game/wake_run.gd` advances hazards and the player on fixed beats. The earlier Wake Duel experiment had a second shuttle and a temporary enemy wake; neither is part of this solo ruleset. Existing Wake records stay on the same ledger.

Compare overhead and **C / Chase cam** during the *same cut*. In chase the camera follows the player and eases around turns. Turn inputs are rider-relative; overhead inputs stay compass-based. A north-up tactical plot keeps the far rim and moving enemies readable. Camera preference is shared between modes; scores are not.

**Questions for a session:** After your first bank, can you spot a new place to launch? Do the ripple and approaching rim sparks change where you latch? Can you find them on the map after a chase turn? Try Free Trace on the same cabinet to compare stop-and-draw controls.

## Working-title shortlist

| Candidate | What it promises |
| --- | --- |
| **Wakewright** | You build the arena with the wake you leave. Strong fit for the core rule. |
| **Hemrunner** | The border is a hem you can race along. Fits the electric-loom art direction. |
| **Latchline** | Names the satisfying moment your live line clicks back into safety. |
| **Margin Burn** | Short, fast, and less craft-themed; puts the emphasis on racing the edge. |
| **Cutline Relay** | A sportier identity in which each bank sets up your next run. |

These are brainstorming candidates, **not** trademark-, storefront-, or domain-cleared names. The playtest uses original lettering, terminology and a migrated profile. Check name availability before a permanent public rebrand.

## Independent-development boundaries

- Start new work from a dated, behavior-level brief like this one: inputs, state changes, outcomes, and observable tests. Keep possible inspirations separate from implementation inputs. Don't work from another game's source, disassembly, ROMs, extracted tables, audio, sprites, traced screenshots, or level geometry.
- Create new terminology, silhouettes, audio cues, field designs, and marketing copy. Keep editable generators or source files for original assets. For contributions, record **who made it, its source, its license/permission if third-party, and where it is used**. Don't add assets of uncertain origin.
- **Existing provenance:** the initial design discussion used a public gameplay description of the 1981 arcade game. The simulation is in `game/`; the vector art and sound generators are `tools/make_art.py`, `tools/make_loom_art.py` and `tools/make_sounds.py`. The engine is Godot (MIT and bundled third-party notices in `licenses/`); the licensed fonts have OFL notices in `assets/fonts/`. Keep those notices with exports.
- Independent authorship is not the same as proof of a formal, historically segregated clean room. Do not claim the original prototype went through a two-team process. If formal separation is required, use a documented specification-only handoff and independent implementers **before** work on the new ruleset. A new name alone is not clearance.
