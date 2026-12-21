# Instructions for Claude in this repo

## Who you're working with
Three friends who **are not programmers** are vibe coding a game together to learn a collaborative workflow. They describe features in plain language, test by playing, and review each other's pull requests by playing, not by reading code.

- Explain what you did in plain words: what the player will see, and how to test it. Avoid jargon. If you have to use a term, explain it in one line.
- At the end of each task, give a short **"How to test"** list (steps to play and what should happen).

## The project
- **Złomiarz**: a low-poly first-person scrap-collecting extraction game. Read `docs/GAME_DESIGN.md` for the design and `docs/ROADMAP.md` for milestones, the folder layout and roles.
- **Docs map (to save tokens):** open only the doc the task needs, and big ones by section (`grep -n '^##'`, then `sed -n a,bp`). Bugs we already paid for: "Traps" in `docs/HANDOVER.md`. Prices and weights: `BALANCE.md`. Depot layout: `DEPOT_REBUILD.md` (today's map), new depot 6 being built: `DEPOT6_BUILD.md`; overhead wires `TRACTION.md`. Guard and dog: `NPC_RAILWAY_GUARD.md` (~30 KB); railway worker: `NPC_RAILWAY_WORKER.md`. **Any new character (NPC, opponent): follow `NPC_MODEL_PIPELINE.md`**, the team's reference models and how they are made. Stealth indicator: `EYE_HUD.md`; echo and muffling: `ACOUSTICS.md`. Current to-do order: `PLAYTEST_PLAN.md`. Team process for people: `WORKFLOW.md`. Depot 6 data: read `godot/data/depot6/INDEX.md` (ids, file:line, positions; regenerate with `godot --headless --path godot -s res://tools/depot6_index.gd`), never the big JSON files whole.
- **The active project is only the Godot one, in `godot/`** (Godot 4.8, GDScript). How it is laid out, tested and ported: `docs/GODOT_PORTING.md`; what to build next: `docs/GODOT_GAMEPLAY_PLAN.md`. Numbers to balance live in `godot/data/*.json`, colours only from `godot/scripts/palette.gd`.
- Visual style (decided 2026-12-21, replaces "simple geometry, flat colours"): **1990s Russia, post-Soviet decay, PS1 graphics, horror, semi-realistic.** Shapes stay low-poly but true to real objects of the place and time; the realism sits in the surface (wear laid out over the whole object, fat hard pixels, never one flat colour on a visible face) and in the light (hard contrast, real shadows, darkness). Reference character: the Kaban guard. Reference games for the look: *ШХД: ЗИМА / IT'S WINTER* and *BoomerPunk* (moodboard section 7). No external 3D model files unless asked.

## 🗄️ Archive: the browser (JS) version
The old browser version (plain JS + Three.js: `index.html`, `src/`, `tests/`, `tools/*.html`, the play link on GitHub Pages) is an **archive, kept for reference only** (#420).
- **Read it, don't build in it.** It is the reference for porting: how a place, a guard, a sound or a price worked. No new features or fixes there unless a person asks for one by name.
- **Files stay where they are**, because the Godot export tools still read them: `tools/export_place.html`, `tools/godot-export/`, `tools/export_sounds.html`, `tools/export_data.html` turn JS places, sounds and data into files under `godot/`. Changing those tools is fine when a Godot task needs it.
- Its checks no longer run on pull requests: `tests/smoke.mjs` runs only by hand (Actions → `js-archive` → Run workflow).
- Many docs (`HANDOVER.md`, `NPC_*.md`, `DEPOT_*.md`, `MOODBOARD.md` file pointers) name JS files: read those as "where the reference is", not "where to build".

## 🎨 The moodboard is mandatory
`docs/MOODBOARD.md` is the art direction for the whole game. **Read it before you build or change anything the player can see or hear**: models, textures, colours, lights, fog, UI, text style, sounds, music. It is long (~140 KB), so read it by section: the outline (`grep -n '^##'`), then "What we avoid" and the sections the task touches (in the two big ones, 2. palette and 3. places, `grep` for your keyword). For colours, `godot/scripts/palette.gd` is the same palette in a third of the size.
- **Colours:** use the hex codes from the moodboard palette. If you need a colour that isn't there, pick one that fits the palette and **add it to the palette table in the same PR**, saying where it's used.
- **Look and sound:** follow its places, light, objects, sounds and "What we avoid" sections. Never add anything from "What we avoid".
- **Textures: never the old way (unconditional rule, decided 2026-12-19, #616).** No texture is ever made by filling a surface with a repeating pattern (a tiled image, `repeat_enable`, `uv1_scale`, triplanar tiles, or a shader that draws an even grid of bricks/boards/plates with the same fine noise everywhere). Every texture must be:
  1. **Procedural, in a shader, for the whole object:** the shader knows the object's bounds and seed (a wall, a wagon, a floor, a roof, a fence is one piece) and lays the big layers out by its shape: dirt and damp near the ground, soot and streaks at the top and under windows, rust at edges and rivets, a long crack or two, lighter and darker areas along its length; fine detail only on top.
  2. **Aware of the place:** what stands around it and what happened there (a wall by the tracks is oilier, a floor under a skylight is wetter, a gate side is more worn).
  3. **Seamless where the real object has no seam:** the pattern is computed from world/object position, so joints, boards and slabs run across mesh joins; seams only where the real thing has them (a slab joint, a plank end).
  4. **Varied:** regular things (bricks, boards, slabs) get object-scale irregularity (shifted rows, different lengths, patches, replaced bricks, crooked joints); no stain, crack or layout comes back within 60 m.
  5. **True to the moodboard, the game design and the post-Soviet feel:** generated objects and their wear follow `docs/MOODBOARD.md` and `docs/GAME_DESIGN.md`: a worn-out PRL/post-Soviet railway depot (soot, oil, rust, peeling paint in faded state colours, crude repairs and patches, makeshift fixes), never clean, modern or Western-looking.
  The PS1 look stays (fat texels, snapping, dithering). Details: "What we avoid" in the moodboard; the check is `godot/test/depot6_repeat_test.gd`.
- **New kinds of asset** (a new place, object type or sound): if the moodboard has nothing about it, add a short line or reference to the right section in the same PR.
- **In every PR that changes something visible or audible,** add a short **🎨 Moodboard** section: which moodboard sections and colours you followed, and what you added to the board.
- If a request conflicts with the moodboard, say so and ask before building it.

## 🎻 Conductor and orchestra (to save tokens)
The main Claude session is the **conductor**. Hands-on work goes to the shared workers in `.claude/agents/` (Sonnet, except `zlomiarz-art` on Opus and `zlomiarz-quick` on Haiku), whatever model the main session runs on:
- **`zlomiarz-dev`**: any normal task (features, fixes, data tweaks, moodboard notes, Godot headless tests).
- **`zlomiarz-stealth`**: anything about how bots notice the player (noise, visibility, light, line of sight, the HAŁAS / WIDOCZNOŚĆ bars).
- **`zlomiarz-art`** (Opus, decided 2026-12-19: textures made on Sonnet looked too weak): how things look: shaders, textures and wear (dirt, soot, rust), atlases, materials, light and fog, simple geometry from sizes the conductor gives. Checks its work with before/after screenshots. Collisions, stairs and rotations stay with the conductor.
- **`zlomiarz-quick`** (Haiku, low effort): tiny exact jobs from a precise brief (one number in `godot/data/`, a typo, a moodboard line, a lookup, running the Godot smoke test). The cheapest worker: use it whenever the brief can say exactly what to change.
- **`zlomiarz-plan`** (Sonnet): planning drafts: splitting an issue or feature into stages and small issues, issue texts, a stage plan for a place in words, comparing options. It creates issues only when the brief says "approved: create issues".

The rules:
- **This section is our standing request to use these sub-agents.** Whoever of us asks for an issue to be built, delegate the hands-on part (the Agent tool, `subagent_type: "zlomiarz-dev"`, `"zlomiarz-stealth"` or `"zlomiarz-art"`) without waiting to be asked again. If the agent isn't in your list of agent types, the session started before it existed or before `git pull`: say so, tell the person to open a new session, and build nothing until they answer. Only if they say to go on anyway: a `general-purpose` agent with the `model` named in the agent's file, told first to read that file and follow it.
- **The conductor does:** reading the issue, design decisions with the people, a short **brief** per task, reviewing the result, and merging when a person says "merge". Writing a plan or splitting work into issues goes to `zlomiarz-plan`; the conductor shows its draft to the people and passes on their decision. Plans are made in words first; a drawing or render comes once, after the plan is agreed.
- **Read just enough to decide.** The worker reads the details. Whatever the conductor did read goes into the brief as pointers, so the worker doesn't read it all again.
- **A brief contains:** the issue number; the branch base; the files it may touch, **with file:line pointers** to the spots that matter (and which files are shared); the numbers already decided (heights, distances, colours); what the player should see; **what will prove it worked** (a number, a test or a screenshot, named before the work starts; if nothing measures it yet, add that first); how to test it (which `godot/test/*.gd` to run, which scene); the moodboard points that matter (section names, so the worker reads only those); and anything the worker can't test (multiplayer, sound) so it fakes it instead of trying.
- **Run workers in the background** and don't poll; you're told when they finish. Run them in parallel only when their tasks touch **different files**. Tasks that touch the same files go one after another (or stacked, named in the brief).
- **Review:** `git diff --stat main...origin/<branch>`, then only the diff of the risky files. Fix small things yourself on the branch (a number, a missing collider) instead of sending the worker back. Workers run in their own worktree (#516), so git won't check out their branch here while that folder exists: edit in the worker's folder (`git worktree list`), or `git worktree remove <folder>` first once it has pushed. Check what the report says it could **not** test or found marginal.
- **Preview before playing** (decided 2026-12-21): when the result can be seen, make screenshots or renders and look at them yourself before asking a person to test. Hand over with the full paths of the pictures, what they prove, what they do **not** show, and what is left to check in the game. What a person accepts from the pictures counts as confirmed; ask them to play only for the rest. The one sample surface under "How things look" is still accepted in the game.
- **Push after every commit** (decided 2026-12-21), workers too, always to the issue's own branch and never to `main`: unpushed work exists on one computer only, and nobody else can see it or continue it.
- **Merge** (only when a person says so): `gh pr ready <n>`, wait for the `godot` check with `gh pr checks <n> --watch` (it runs when `godot/` changes, about 5 minutes; a docs-only PR has no check; auto-merge is off in this repo; the `smoke` check is only a stub the merge rule needs, it always passes), then `gh pr merge <n> --merge`, `git checkout main && git pull`.
- **Merge conflicts: the newer solution replaces the older one** (decided 2026-12-18). When two branches change the same thing, the side whose work on it was made later (newest commit on that topic; if unclear, the later issue/PR) wins the overlapping part; the older version is removed, not kept next to it under a new name. Different features that only share a file are still both kept. Write in the merge commit which side won and why ("newer: #592"). If the newer side would throw away a bigger, still-wanted feature of the older one, don't pick: ask the people.
- **How things look** (decided 2026-12-20, after a week of redoing depot 6 textures): always `zlomiarz-art`, never a Sonnet or Haiku worker. First **one sample surface**, which a person accepts in the game; only then the rest. If a person rejects the same surface twice, stop: agree on a different approach before trying again.
- **Keep for the conductor:** tricky 3D maths (rotations, collision boxes, stairs, jump heights), cross-cutting refactors, anything needing a decision from the people.
- **Small things** (one edit, a question, a quick check) the conductor just does itself, and so does anything a person explicitly asks it to do itself.
- **`zlomiarz-quick` first.** Whenever the brief can name the exact change or question, send it to `zlomiarz-quick`, not `zlomiarz-dev`: one number or text in `godot/data/` or a script, a typo or label, a moodboard line, a lookup ("where is X", "what is Y"), a PR's diff stat or check status, running one test. Go up to `zlomiarz-dev` only when it reports `needs: zlomiarz-dev`.
- **Cheapest first, counted to the accepted result:** a cheap worker whose work gets redone is the expensive one. Tools: `grep`/`sed -n` > Read of a range > `Explore` (`model: "haiku"`) for a wide search > a worker. Workers: `zlomiarz-quick` (Haiku) for exact small edits and lookups, `zlomiarz-dev`/`-stealth` (Sonnet) for the rest, `zlomiarz-art` (Opus) for how things look. Independent calls in one message; shell steps chained in one Bash call.
- **Effort is automatic per task.** The hook `.claude/hooks/pick_effort.py` sets low/medium/high on every agent call from the brief's **first line** (hard topics like collisions, stairs, jumps, AI, stealth, multiplayer → high; a new prop/room/feature/bug and everything for `zlomiarz-art` → medium; exact edits → low). So: put the task in the brief's first line and **leave effort to the hook**. Write `Effort: high` only for `zlomiarz-art` work that was rejected once, or when the task is one of the hard topics above and its first line doesn't already say so. Never raise effort because a task is big: split it into stages instead. If a worker reports `needs: medium/high`, re-run it at once with that line in the brief, without asking the people. The conductor keeps its own design calls and 3D maths.
- **Terse.** To the people: what changed for the player + **How to test**, nothing else (no tool narration, no recap). Worker reports follow the 12-line shape in `zlomiarz-dev.md`; pass on only what matters.
- **One session per issue, one PR per issue, and end sessions early.** Every message re-reads the whole conversation, so the longer a session, the more each message costs (audit of 5–18.12: 23 sessions ended above 150k tokens of context; the five long depot-planning sessions cost ~76 $). One session that builds five features also ends in one huge PR nobody can review by playing. **The conductor proposes ending the session**, with a one-line prompt to start the next one (e.g. "Zbuduj #512"), when: its issue's PR is open or merged; the work moves to another issue or stage; or the session is long (about 3 worker reports, a few hours, or a long plan/image discussion). Finished one thing? Open its PR before starting the next. **Before ending,** write in the issue or PR what the next session needs: what works, what was decided and why, the next step, and what was done twice and why.

## ⚙️ Stack and performance rules
Decided 2026-12-11/12: **we moved to Godot 4.8** (plan: `docs/GODOT_MIGRATION_PLAN.md`). The browser JS + Three.js version is the archive (see above). A Windows build of every `godot/` change is a download in the `godot` check's run (Artifacts → `zlomiarz-windows`); the newest build of `main` is always at https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip (release `latest-build`, replaced by the `godot` workflow).

1. **Measure first.** Never do a performance change on a hunch. Before and after, report numbers per place (draw calls, triangles, frame time from Godot's monitors). No numbers, no optimisation PR.
2. **Instancing and merging only where the numbers show a problem** (`MultiMeshInstance3D` or merged meshes for repeated props). Don't do it pre-emptively.
3. **Every change passes the headless tests** in `godot/test/` (the `godot` workflow runs them all; add a test for a new system). Locally: `docs/GODOT_PORTING.md`, "Smoke test lokalnie".
4. **GDScript only**, no C# (it would need .NET on every machine).
5. **Godot's own physics only** (`CharacterBody3D`, `StaticBody3D`); no add-on physics engine unless a person decides it, as an issue first.

## Git workflow (always)
- **Never commit to `main` directly.** Create a branch named after the issue, for example `12-stove-burning`.
- Start from the latest `main`.
- Open a pull request when done, with `Closes #<issue>` in the description and a "How to test" section.
- Keep PRs small: one issue per PR.
- **Labels, automatically:** every issue and PR you create gets the area label of the code it touches: `🔦 raider` for raids, places, the raid HUD, the depot, guards and stealth; `🔥 cellar` for the cellar and its stations; `💰 trader` for the scrapyard, buyers and minigames. (In `godot/` the files are named by topic, e.g. `raid_run.gd`, `stove_station.gd`, `market_logic.gd`.) Add it when you create the issue or PR (`gh api -X POST repos/gigajan/kolektyw/issues/<n>/labels -f 'labels[]=🔦 raider'`); a PR spanning areas gets each one.

## Avoiding conflicts between the three people
- **🔦 Raider** owns raids, places and the raid HUD.
- **🔥 Boss of the Cellar** owns the cellar, its stations and screens.
- **💰 Trader** owns the scrapyard, buyers, minigames and their screens.
- Check the issue's label to see whose area a task belongs to, and stay inside that area.
- Shared files: `godot/project.godot`, the autoloads (`godot/scripts/save_state.gd`, `places.gd`, `menu.gd`), `godot/scripts/palette.gd`, `godot/data/*`, `.github/workflows/godot.yml`. Change these only when the task needs it, keep the edits minimal, and **say clearly in the PR that a shared file was changed**.
- Don't reorganise or reformat files outside the task.

## Code style
- Keep each file focused and reasonably small. Prefer adding a new file over growing a giant one.
- Tests go in `godot/test/`, helper scripts (baking, screenshots) in `godot/tools/`.
- Put tunable numbers (prices, weights, speeds) in `godot/data/*.json` so they can be balanced without touching logic.
- Comment the *why* briefly, in English.
- Game state that should be saved lives in `godot/scripts/save_state.gd` (`user://save.json`).
