# Instructions for Claude in this repo

## Who you're working with
Three friends who **are not programmers** are vibe coding a game together to learn a collaborative workflow. They describe features in plain language, test by playing, and review each other's pull requests by playing, not by reading code.
- Explain in plain words what the player will see and how to test it. Avoid jargon; if you must use a term, explain it in one line.
- End each task with a short **"How to test"** list (steps to play and what should happen).

## The project
**Złomiarz**: a low-poly first-person scrap-collecting extraction game (design `docs/GAME_DESIGN.md`; milestones, folders, roles `docs/ROADMAP.md`).
- **The only active project is Godot, in `godot/`** (4.8, GDScript). Layout, testing, porting: `docs/GODOT_PORTING.md`; what to build next: `docs/GODOT_GAMEPLAY_PLAN.md`.
- **The browser JS version is an archive** (`index.html`, `src/`, `tests/`, `tools/*.html`): read it, don't build in it, unless a person asks for a fix or feature there by name. Keep the files; the Godot export tools read them and may be changed for a Godot task. Details: `docs/RULE_DETAILS.md`, "Archive".
- **Visual style: 1990s Russia, post-Soviet decay, PS1 graphics, horror, semi-realistic.** No external 3D model files unless asked. Details: `docs/RULE_DETAILS.md`, "Visual style".

**Docs map:** open only what the task needs, big docs by section (`grep -n '^##'`, then `sed -n a,bp`). All in `docs/`:
- Bugs already paid for: "Traps" in `HANDOVER.md`. To-do order: `PLAYTEST_PLAN.md`. Team process for people: `WORKFLOW.md`. Prices and weights: `BALANCE.md`.
- Depot (only depot 6): `DEPOT6_BUILD.md`; old layout `DEPOT_REBUILD.md`; overhead wires `TRACTION.md`. Depot data: `godot/data/depot6/INDEX.md`, never the big JSON files whole.
- Guard and dog `NPC_RAILWAY_GUARD.md`; worker `NPC_RAILWAY_WORKER.md`; **any new character: follow `NPC_MODEL_PIPELINE.md`**.
- Stealth indicator `EYE_HUD.md`; echo and muffling `ACOUSTICS.md`.

## 🎨 The moodboard is mandatory
- **Read `docs/MOODBOARD.md` before you build or change anything the player can see or hear**, by section, never whole: the outline, then "What we avoid" and the sections the task touches (how: `docs/RULE_DETAILS.md`, "Moodboard").
- **Never add anything from "What we avoid".** Follow its places, light, objects and sounds.
- **Colours** come from its palette (`godot/scripts/palette.gd` is the short copy), in code only through `palette.gd`. A new colour goes into the palette table in the same PR, with where it's used.
- **Textures cover the whole object**, never a repeating tile.
- A new kind of asset the board says nothing about: add a line to it in the same PR.
- A PR that changes anything visible or audible has a **🎨 Moodboard** section (sections and colours followed, what you added).
- A request that conflicts with the moodboard: say so and ask before building.

## 🎻 Conductor and orchestra
The main session is the **conductor**; hands-on work goes to the workers in `.claude/agents/`. **If you are the conductor, read `docs/CONDUCTOR.md` before your first brief, review or merge** (briefs, effort, review, watchdog, merge, ending sessions).
- **The task watchdog watches every session and worker** (loops, failures, slowness, duplicate briefs); `python .claude/hooks/task_status.py` shows the state. Details: `docs/CONDUCTOR.md`, "Watchdog".
- **This section is our standing request to use these sub-agents.** Whoever of us asks for an issue to be built, delegate the hands-on part without waiting to be asked again. Agent not in your list: say so, tell the person to open a new session, and build nothing until they answer. Only if they say to go on anyway: a `general-purpose` agent with the `model` from the agent's file, told first to read that file and follow it.
- **Which worker:** `zlomiarz-quick` whenever the brief can name the exact change or question (try it first); `zlomiarz-dev` normal tasks; `zlomiarz-stealth` anything about bots noticing the player; `zlomiarz-art` anything about how things look (always, never a Sonnet or Haiku worker); `zlomiarz-plan` plans and issue splitting.
- **The conductor keeps** design decisions with the people, 3D maths, cross-cutting refactors and small things (one edit, a quick check, anything a person asks it to do itself).
- Effort is set by a hook from the brief's first line: put the task there.
- **How things look:** one sample surface accepted in the game first, then the rest; rejected twice: stop and agree a new approach.
- **Terse.** To the people: what changed for the player + **How to test**, nothing else.
- One session per issue, one PR per issue; propose ending the session early.

## ⚙️ Stack and performance rules
Details, links and the Windows build: `docs/RULE_DETAILS.md`, "Stack and performance".
1. **Measure first:** no performance change without before/after numbers per place (draw calls, triangles, frame time).
2. **Instancing and merging only where the numbers show a problem.**
3. **Godot never shows up on a person's screen:** tests with `--headless`; anything needing a window through `python godot/tools/quiet.py <the same Godot arguments>`. `QUIET_SHOW=1` only when a person asks to watch.
4. **Every change passes the headless tests** (`python godot/test/run_tests.py`). A new system gets a test **and a line in `godot/test/ci_tests.txt`**, not a workflow step.
5. **GDScript only**, no C#.
6. **Godot's own physics only** (`CharacterBody3D`, `StaticBody3D`); an add-on engine needs a person's decision, as an issue first.

## Git workflow (always)
- **Never commit to `main` directly.** Branch from the latest `main`, named after the issue (`12-stove-burning`).
- **Push after every commit** (workers too), to the issue's own branch, never to `main`.
- Open a PR when done, with `Closes #<issue>` and "How to test". Small PRs: one issue per PR.
- **Merge only when a person says so** (steps and conflicts: `docs/CONDUCTOR.md`, "Push, merge and merge conflicts"). In a conflict the newer solution replaces the older one; if that would drop a bigger, still-wanted feature, ask.
- **Label every issue and PR you create** by the code it touches (several areas: each one): `🔦 raider` raids, places, raid HUD, depot, guards, stealth; `🔥 cellar` the cellar and its stations; `💰 trader` scrapyard, buyers, minigames. (`gh api -X POST repos/gigajan/kolektyw/issues/<n>/labels -f 'labels[]=🔦 raider'`)

## Avoiding conflicts between the three people
- **🔦 Raider** owns raids, places and the raid HUD; **🔥 Boss of the Cellar** the cellar, its stations and screens; **💰 Trader** the scrapyard, buyers, minigames and their screens.
- The issue's label says whose area a task is: stay inside it.
- **Someone else is working there? Ask before you build.** Before the first edit or brief, and again if the task spreads to a new area, compare the person you work for (`gh api user --jq .login`; unclear: ask who they are) with who is active in the same place, station, system or files:
  - open PRs by another login, updated in the last 7 days: `gh api "repos/gigajan/kolektyw/pulls?state=open&per_page=100" --jq '.[]|[.number,.user.login,.updated_at[:10],.title]|@tsv'` (files of a likely one: `pulls/<n>/files`);
  - the task's own issue: opened by or assigned to another login.

  On a match, say who, which PR or issue and what overlaps, ask **"Are you sure you want to continue?"** (in the person's language) and change nothing until they say yes. One yes covers that overlap for the whole task. A shared label alone is not a match. Workers don't ask: they stop and report it to the conductor.
- **Shared files:** `godot/project.godot`, the autoloads (`godot/scripts/save_state.gd`, `places.gd`, `menu.gd`), `godot/scripts/palette.gd`, `godot/data/*`, `.github/workflows/godot.yml`. Change only when the task needs it, minimally, and **say so clearly in the PR**.
- Don't reorganise or reformat files outside the task.

## Code style
- Small, focused files; prefer a new file over growing a giant one.
- Tests in `godot/test/`, helper scripts in `godot/tools/`.
- Tunable numbers (prices, weights, speeds) in `godot/data/*.json`; saved game state in `godot/scripts/save_state.gd` (`user://save.json`).
- Comment the *why* briefly, in English.
