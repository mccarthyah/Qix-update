# Independent design brief — bank the wake

**Behavioral brief · 2026-12-10.** Implemented as the **Wake Duel** playtest, alongside the original **Free Trace** control mode. *Wakewright* is the cabinet's working title for the experiment; a permanent name and any clearance decision are still open. [Play](https://mccarthyah.github.io/Qix-update/) · [Controls and checks](../README.md) · [Asset register](asset-provenance.md)

## The hook

**Your trail is an obstacle until you bring it home. Then it becomes the road.**

Pilot a little shuttle that moves continuously over a field. Leave your safe rail, steer around a rival, and latch onto a different point on your rail. The newly enclosed ground changes ownership, and its perimeter becomes part of your route for the next pass. Short cuts are easy to bank; a long cut wins more ground but leaves a longer wall to avoid on the way home.

### One playable experiment

- **Steer, don't stop.** One head advances one grid edge per beat. A left or right input queues a 90° turn for the next junction; no instant reversal. On the rail, commit to a departure when ready. Start with one speed, one arena, and one rival.
- **Give trails two distinct jobs.** Your unbanked wake and the rival's last few seconds of wake are solid to either head. Hit a live wake and the rider that hit it stalls or loses a life. If the rival drives into *your* wake, the rival stalls; your cut isn't erased. Mark fading rival segments with gaps, not color alone.
- **Bank at home.** Re-enter a safe rail without crossing a live wake. Flood the open field from the rival's head (its last position while stalled), using only owned land and your completed cut as boundaries. Claim the cells the flood cannot reach. Rival wakes affect driving, **not** the flood: a temporary wall expiring must never undo ownership.
- **Make the next lap different.** The banked wake stops being a crash hazard and joins the safe rail. The rival stays in unclaimed space. For the first test, win by claiming 75% before losing three lives. No network play or new progression system is needed to test the idea.

For example, a rival is sweeping east. Turn north from the bottom rail, cut west for a few beats, then turn south. Reach the rail before the rival blocks your exit and the rectangle between your entry and exit is yours. Launch the next cut from its north edge instead of riding back to the original rim.

A visual direction that stands on its own: an overhead **electric loom**. A shuttle lays filament, open wakes look taut and bright, and banked territory fills with woven hatching. Stretch a plucked-string tone as a cut gets longer; resolve it into a chord when the cut banks. No motorcycle silhouette, film costume, franchise terminology, recognizable score, or copied arena layout is needed.

### Implementation and playtest

`game/lattice_run.gd` owns the 96 × 44 cell grid and capture flood. `game/wake_run.gd` advances both riders by one edge at 14 beats per second. Each beat expires old rival strands, reads both proposed moves against the **same** snapshot, resolves hits, then moves the survivors and tests a latch. The flood starts at the rival's new vertex, or its last free vertex when stopped. Rival strands last 42 beats; an impact stalls the rival for 16 beats before it tries a free exit. Woven cells do not unweave.

`tests/wake_suite.gd` exercises the collision and ownership examples above; `tests/run_tests.gd` retains the comparison mode's regression checks. The starting speed, trail lifetime and stall length are playtest parameters, not new progression systems.

### Patrols and the rider’s-eye playtest

Wake Duel now keeps the original field pressure **in addition to** the rival. A twisting ripple wanders and reflects off the rim and the weave. It can cut any part of a live player filament. Two sparks move clockwise and counterclockwise on the outer rectangle. Meet either on an unshielded outer rail and you lose a life. These hits resolve before a latch awards territory. The rival **still** seeds the flood: if a bank catches the ripple on the owned side, it resurfaces in an open pocket rather than changing which cells were won. Free Trace still protects the ripple’s side.

Compare the overhead view with **C / Chase cam** during the *same cut*. In chase the camera follows behind the player and eases around turns. The two turn inputs are relative to the rider; overhead inputs stay compass-based. A north-up tactical plot keeps the far rim, rival and field hazard readable. The 3D shuttle is a split loom shuttle with a copper bobbin; the walls are translucent filament, not a separate arena. Camera preference is shared between modes; scores are not.

**Questions for a first session:** Can you tell when it is safe to cross a fading wake? After your first bank, can you spot a new place to launch? Do the roaming ripple and approaching rim spark change where you latch? Can you find them on the tactical plot after a chase turn? Does the moving rival change which cut you attempt? Try Free Trace on the same cabinet to compare; the two scoreboards are deliberately separate.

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
