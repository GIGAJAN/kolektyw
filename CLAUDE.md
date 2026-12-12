# Instructions for Claude in this repo

## Who you're working with
Three friends who **are not programmers** are vibe coding a game together to learn a collaborative workflow. They describe features in plain language, test by playing, and review each other's pull requests by playing, not by reading code.

- Explain what you did in plain words: what the player will see, and how to test it. Avoid jargon. If you have to use a term, explain it in one line.
- At the end of each task, give a short **"How to test"** list (steps to play and what should happen).

## The project
- **Złomiarz**: a low-poly first-person scrap-collecting extraction game. Read `docs/GAME_DESIGN.md` for the design and `docs/ROADMAP.md` for milestones, the folder layout and roles.
- **Docs map (to save tokens):** open only the doc the task needs, and big ones by section (`grep -n '^##'`, then `sed -n a,bp`). Bugs we already paid for: "Traps" in `docs/HANDOVER.md`. Prices and weights: `BALANCE.md`. Depot layout: `DEPOT_REBUILD.md` (today's map), new depot 6 being built: `DEPOT6_BUILD.md`; overhead wires `TRACTION.md`. Guard and dog: `NPC_RAILWAY_GUARD.md` (~30 KB); railway worker: `NPC_RAILWAY_WORKER.md`. **Any new character (NPC, opponent): follow `NPC_MODEL_PIPELINE.md`**, the team's reference models and how they are made. Stealth indicator: `EYE_HUD.md`; echo and muffling: `ACOUSTICS.md`. Current to-do order: `PLAYTEST_PLAN.md`. Team process for people: `WORKFLOW.md`.
- Tech: plain HTML + JavaScript ES modules + **Three.js loaded from a CDN via an import map**. **No build step, no npm, no bundler.** The repo must run as-is on GitHub Pages.
- Visual style: simple geometry (boxes, cylinders), flat colours, fog, flashlight. No external 3D model files unless asked.

## 🎨 The moodboard is mandatory
`docs/MOODBOARD.md` is the art direction for the whole game. **Read it before you build or change anything the player can see or hear**: models, textures, colours, lights, fog, UI, text style, sounds, music. It is long (~90 KB), so read it by section: the outline (`grep -n '^##'`), then the palette, "What we avoid" and the sections the task touches.
- **Colours:** use the hex codes from the moodboard palette. If you need a colour that isn't there, pick one that fits the palette and **add it to the palette table in the same PR**, saying where it's used.
- **Look and sound:** follow its places, light, objects, sounds and "What we avoid" sections. Never add anything from "What we avoid".
- **New kinds of asset** (a new place, object type or sound): if the moodboard has nothing about it, add a short line or reference to the right section in the same PR.
- **In every PR that changes something visible or audible,** add a short **🎨 Moodboard** section: which moodboard sections and colours you followed, and what you added to the board.
- If a request conflicts with the moodboard, say so and ask before building it.

## 🎻 Conductor and orchestra (to save tokens)
The main Claude session is the **conductor**. Hands-on work goes to the shared Sonnet workers in `.claude/agents/`, whatever model the main session runs on:
- **`zlomiarz-dev`**: any normal task (features, fixes, data tweaks, moodboard notes, browser tests).
- **`zlomiarz-stealth`**: anything about how bots notice the player (noise, visibility, light, line of sight, the HAŁAS / WIDOCZNOŚĆ bars).
- **`zlomiarz-quick`** (Haiku, low effort): tiny exact jobs from a precise brief (one number in `src/data/`, a typo, a moodboard line, a lookup, running the smoke check). The cheapest worker: use it whenever the brief can say exactly what to change.

The rules:
- **This section is our standing request to use these sub-agents.** Whoever of us asks for an issue to be built, delegate the hands-on part (the Agent tool, `subagent_type: "zlomiarz-dev"` or `"zlomiarz-stealth"`) without waiting to be asked again. If the agent isn't in your list of agent types, the session started before it existed or before `git pull`: say so, tell the person to open a new session, and build nothing until they answer. Only if they say to go on anyway: a `general-purpose` agent with `model: "sonnet"`, told first to read the agent's file and follow it.
- **The conductor does:** reading the issue, design decisions, splitting work, a short **brief** per task, reviewing the result, and merging when a person says "merge".
- **Read just enough to decide.** The worker reads the details. Whatever the conductor did read goes into the brief as pointers, so the worker doesn't read it all again.
- **A brief contains:** the issue number; the branch base; the files it may touch, **with file:line pointers** to the spots that matter (and which files are shared); the numbers already decided (heights, distances, colours); what the player should see; how to test it (place id for `?debug&scene=`); the moodboard points that matter (section names, so the worker reads only those); and anything the worker can't test (multiplayer, sound) so it fakes it instead of trying.
- **Run workers in the background** and don't poll; you're told when they finish. Run them in parallel only when their tasks touch **different files**. Tasks that touch the same files go one after another (or stacked, named in the brief).
- **Review:** `git diff --stat main...origin/<branch>`, then only the diff of the risky files. Fix small things yourself on the branch (a number, a missing collider) instead of sending the worker back. Check what the report says it could **not** test or found marginal.
- **Merge** (only when a person says so): `gh pr ready <n>`, wait for the `smoke` check with `gh pr checks <n> --watch` (about 3–4 minutes; auto-merge is off in this repo), then `gh pr merge <n> --merge`, `git checkout main && git pull`.
- **Keep for the conductor:** tricky 3D maths (rotations, collision boxes, stairs, jump heights), cross-cutting refactors, anything needing a decision from the people.
- **Small things** (one edit, a question, a quick check) the conductor just does itself, and so does anything a person explicitly asks it to do itself.
- **Cheapest first.** Tools: `grep`/`sed -n` > Read of a range > `Explore` (`model: "haiku"`) for a wide search > a worker. Workers: `zlomiarz-quick` (Haiku) for exact small edits and lookups, `zlomiarz-dev`/`-stealth` (Sonnet) for the rest. Independent calls in one message; shell steps chained in one Bash call.
- **Effort is automatic per task.** The hook `.claude/hooks/pick_effort.py` sets low/medium/high on every agent call from the brief's **first line** (hard topics like collisions, stairs, jumps, AI, stealth, multiplayer → high; a new prop/room/feature/bug → medium; exact edits → low). So: put the task in the brief's first line. To override, write `Effort: high` in the brief. If a worker reports `needs: medium/high`, re-run it at once with that line in the brief, without asking the people. The conductor keeps its own design calls and 3D maths.
- **Terse.** To the people: what changed for the player + **How to test**, nothing else (no tool narration, no recap). Worker reports follow the 12-line shape in `zlomiarz-dev.md`; pass on only what matters.
- **One session per issue, one PR per issue.** Long sessions are the biggest token cost, and one session that builds five features ends in one huge PR nobody can review by playing. Finished one thing in a long session? Open its PR before starting the next.

## ⚙️ Stack and performance rules
Decided 2026-12-06: **we stay on plain JavaScript + Three.js in the browser. No engine migration.** It fits three non-programmers who review by playing a link, and everything on the wish list (random levels, cables in walls, a flashlight cone blocked by walls, chess multiplayer) fits the stack. Reconsider only if the goal becomes an open world or streamed outdoor areas, high-fidelity models, many dynamic shadows, a Steam release or server-side multiplayer (Godot would be the target). If a request needs that, say so and ask the people before building.

1. **Measure first.** Never do a performance change on a hunch. Before and after, report numbers per place from a headless browser: draw calls (`renderer.info.render.calls`), triangles and frame time. No numbers, no optimisation PR. A hidden browser draws no frames (see `docs/HANDOVER.md`), so count frames first.
2. **Instancing and merging only where the numbers show a problem** (likely the generated buildings and cable props). Then use `InstancedMesh` or merged geometry for repeated props. Always dispose geometry and textures when a scene ends, and reuse vectors and objects inside per-frame loops (guard AI, sight and audio raycasts) to avoid stutter. Don't do any of this pre-emptively.
3. **No build step for now.** The "no npm, no bundler" rule stands. If the first load gets slow (346+ files over HTTP), do **not** add a bundler yourself: open an issue proposing a small build in a GitHub Action (esbuild or Vite, deploying to Pages) and let the people decide. This is a deploy detail and would not change how they work.
4. **No TypeScript.** Plain JS only. The `smoke` check and playing catch what we need.
5. **No physics library unless a feature truly needs physics** (rope, ragdoll, driving a vehicle). Walking, hand-written collision boxes and cable pulling do not. If one is needed, propose Rapier loaded from a CDN, as an issue first.

## Git workflow (always)
- **Never commit to `main` directly.** Create a branch named after the issue, for example `12-stove-burning`.
- Start from the latest `main`.
- Open a pull request when done, with `Closes #<issue>` in the description and a "How to test" section.
- Keep PRs small: one issue per PR.
- **Labels, automatically:** every issue and PR you create gets the area label of the code it touches: `🔦 raider` for `src/raid/`, the raid HUD, the depot, guards and stealth; `🔥 cellar` for `src/cellar/`; `💰 trader` for `src/market/` and `src/minigames/`. Add it when you create the issue or PR (`gh api -X POST repos/gigajan/kolektyw/issues/<n>/labels -f 'labels[]=🔦 raider'`); a PR spanning areas gets each one.

## Avoiding conflicts between the three people
- **🔦 Raider** owns `src/raid/` and the raid HUD.
- **🔥 Boss of the Cellar** owns `src/cellar/` and the cellar screens.
- **💰 Trader** owns `src/market/`, `src/minigames/`, and the scrapyard and minigame screens.
- Check the issue's label to see whose area a task belongs to, and stay inside that area.
- Shared files: `index.html`, `src/main.js`, `src/state.js`, `src/data/*`. Change these only when the task needs it, keep the edits minimal, and **say clearly in the PR that a shared file was changed**.
- Don't reorganise or reformat files outside the task.

## Code style
- Keep each file focused and reasonably small. Prefer adding a new file over growing a giant one.
- Test and viewer pages (a single model, a test room) go in `tools/`, not the repo root; import from `../src/`.
- Put tunable numbers (prices, weights, speeds) in `src/data/` so they can be balanced without touching logic.
- Comment the *why* briefly, in English.
- Game state that should be saved lives in `src/state.js`.
