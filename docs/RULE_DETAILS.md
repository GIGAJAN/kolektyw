# Rule details

Longer wording, reasons and dates for rules that `CLAUDE.md` states briefly (#518). The text is moved unchanged. Open a section when the task touches it.

## Docs map
- **Docs map (to save tokens):** open only the doc the task needs, and big ones by section (`grep -n '^##'`, then `sed -n a,bp`). Bugs we already paid for: "Traps" in `docs/HANDOVER.md`. Prices and weights: `BALANCE.md`. The depot is depot 6 only (the old baked map is gone, #667): `DEPOT6_BUILD.md`; the old layout it grew from: `DEPOT_REBUILD.md`; overhead wires `TRACTION.md`. Guard and dog: `NPC_RAILWAY_GUARD.md` (~30 KB); railway worker: `NPC_RAILWAY_WORKER.md`. **Any new character (NPC, opponent): follow `NPC_MODEL_PIPELINE.md`**, the team's reference models and how they are made. Stealth indicator: `EYE_HUD.md`; echo and muffling: `ACOUSTICS.md`. Current to-do order: `PLAYTEST_PLAN.md`. Team process for people: `WORKFLOW.md`. Depot 6 data: read `godot/data/depot6/INDEX.md` (ids, file:line, positions; regenerate with `godot --headless --path godot -s res://tools/depot6_index.gd`), never the big JSON files whole.

## Visual style
- Visual style (decided 2026-12-21, replaces "simple geometry, flat colours"): **1990s Russia, post-Soviet decay, PS1 graphics, horror, semi-realistic.** Shapes stay low-poly but true to real objects of the place and time; the realism sits in the surface (wear laid out over the whole object, fat hard pixels, never one flat colour on a visible face) and in the light (hard contrast, real shadows, darkness). Reference character: the Kaban guard. Reference games for the look: *ШХД: ЗИМА / IT'S WINTER* and *BoomerPunk* (moodboard section 7). No external 3D model files unless asked.

## Archive: the browser (JS) version
The old browser version (plain JS + Three.js: `index.html`, `src/`, `tests/`, `tools/*.html`, the play link on GitHub Pages) is an **archive, kept for reference only** (#420).
- **Read it, don't build in it.** It is the reference for porting: how a place, a guard, a sound or a price worked. No new features or fixes there unless a person asks for one by name.
- **Files stay where they are**, because the Godot export tools still read them: `tools/export_place.html`, `tools/godot-export/`, `tools/export_sounds.html`, `tools/export_data.html` turn JS places, sounds and data into files under `godot/`. Changing those tools is fine when a Godot task needs it.
- Its checks no longer run on pull requests: `tests/smoke.mjs` runs only by hand (Actions → `js-archive` → Run workflow).
- Many docs (`HANDOVER.md`, `NPC_*.md`, `DEPOT_*.md`, `MOODBOARD.md` file pointers) name JS files: read those as "where the reference is", not "where to build".

## Moodboard
`docs/MOODBOARD.md` is the art direction for the whole game. **Read it before you build or change anything the player can see or hear**: models, textures, colours, lights, fog, UI, text style, sounds, music. It is long (~140 KB), so read it by section: the outline (`grep -n '^##'`), then "What we avoid" and the sections the task touches (in the two big ones, 2. palette and 3. places, `grep` for your keyword). For colours, `godot/scripts/palette.gd` is the same palette in a third of the size.
- **Colours:** use the hex codes from the moodboard palette. If you need a colour that isn't there, pick one that fits the palette and **add it to the palette table in the same PR**, saying where it's used.
- **Look and sound:** follow its places, light, objects, sounds and "What we avoid" sections. Never add anything from "What we avoid".
- **Textures: the whole object, never tile by tile.** Design a texture for the whole object (a wall, a wagon, a building, a floor), not as a small repeating tile. Wear, dirt, soot and rust are laid out over the whole object by its shape, so no grid or repeat is visible. Details: "What we avoid" in the moodboard.
- **New kinds of asset** (a new place, object type or sound): if the moodboard has nothing about it, add a short line or reference to the right section in the same PR.
- **In every PR that changes something visible or audible,** add a short **🎨 Moodboard** section: which moodboard sections and colours you followed, and what you added to the board.
- If a request conflicts with the moodboard, say so and ask before building it.

## Stack and performance
Decided 2026-12-11/12: **we moved to Godot 4.8** (plan: `docs/GODOT_MIGRATION_PLAN.md`). The browser JS + Three.js version is the archive (see above). A Windows build of every `godot/` change is a download in the `godot` check's run (Artifacts → `zlomiarz-windows`); the newest build of `main` is always at https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip (release `latest-build`, replaced by the `godot` workflow).

1. **Measure first.** Never do a performance change on a hunch. Before and after, report numbers per place (draw calls, triangles, frame time from Godot's monitors). No numbers, no optimisation PR.
2. **Instancing and merging only where the numbers show a problem** (`MultiMeshInstance3D` or merged meshes for repeated props). Don't do it pre-emptively.
3. **Godot never shows up on a person's screen** (decided 2026-12-22, #733). On a person's PC: tests with `--headless`, and anything that needs a window (screenshots, `tools/*_shot.gd`) through `python godot/tools/quiet.py <the same Godot arguments>`: invisible desktop, no sound, low priority, 10 min limit. The hook `.claude/hooks/quiet_godot.py` refuses a plain windowed start; `QUIET_SHOW=1` only when a person asks to watch.
4. **Every change passes the headless tests** in `godot/test/` (the `godot` workflow runs them all, split over four machines, from the list `godot/test/ci_tests.txt`: a new system gets a test **and a line in that list**, not a workflow step, #737). Locally: `python godot/test/run_tests.py` runs them all the same way (`python godot/test/run_tests.py stove` just one); `docs/GODOT_PORTING.md`, "Smoke test lokalnie".
5. **GDScript only**, no C# (it would need .NET on every machine).
6. **Godot's own physics only** (`CharacterBody3D`, `StaticBody3D`); no add-on physics engine unless a person decides it, as an issue first.

**One budget for every place** (decided 2026-12-23): at most **2000 draw calls** and **1 M triangles** a frame at every viewpoint, in Forward+ (the same numbers as depot 6, `docs/DEPOT6_BUILD.md` section 2; in data: `limits` in `godot/data/perf_views.json`). Earlier briefs used smaller numbers per place (400 for the plots, 500 for the PGR): those were never a rule and no longer apply. Godot itself has no fixed limit; what decides is the player's graphics card, so the numbers stay provisional until the weakest laptop is measured (#844), and frame time is the real test.

**Performance table of every place** (#843): `python godot/tools/quiet.py -s res://tools/perf_places.gd` prints draw calls, triangles, meshes, lights, frame times and load time per viewpoint, the 3 heaviest, and writes `logs/perf_places.csv` in the game's user folder; the save is not touched. It takes several minutes (longer on a slow machine: set `QUIET_TIMEOUT=3600`). A new place = a new entry in `godot/data/perf_views.json`. With `--headless` only meshes, lights and load time are real. In the cloud there is no graphics card (set `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json` where that file exists), so frame times only compare places.
