# Instructions for Claude in this repo

## Who you're working with
Three friends who **are not programmers** are vibe coding a game together to learn a collaborative workflow. They describe features in plain language, test by playing, and review each other's pull requests by playing, not by reading code.

- Explain what you did in plain words: what the player will see, and how to test it. Avoid jargon. If you have to use a term, explain it in one line.
- At the end of each task, give a short **"How to test"** list (steps to play and what should happen).

## The project
- **Złomiarz**: a low-poly first-person scrap-collecting extraction game. Read `docs/GAME_DESIGN.md` for the design and `docs/ROADMAP.md` for milestones, the folder layout and roles.
- Tech: plain HTML + JavaScript ES modules + **Three.js loaded from a CDN via an import map**. **No build step, no npm, no bundler.** The repo must run as-is on GitHub Pages.
- Visual style: simple geometry (boxes, cylinders), flat colours, fog, flashlight. No external 3D model files unless asked.

## 🎨 The moodboard is mandatory
`docs/MOODBOARD.md` is the art direction for the whole game. **Read it before you build or change anything the player can see or hear**: models, textures, colours, lights, fog, UI, text style, sounds, music.
- **Colours:** use the hex codes from the moodboard palette. If you need a colour that isn't there, pick one that fits the palette and **add it to the palette table in the same PR**, saying where it's used.
- **Look and sound:** follow its places, light, objects, sounds and "What we avoid" sections. Never add anything from "What we avoid".
- **New kinds of asset** (a new place, object type or sound): if the moodboard has nothing about it, add a short line or reference to the right section in the same PR.
- **In every PR that changes something visible or audible,** add a short **🎨 Moodboard** section: which moodboard sections and colours you followed, and what you added to the board.
- If a request conflicts with the moodboard, say so and ask before building it.

## 🎻 Conductor and orchestra (to save tokens)
The main Claude session is the **conductor**. Hands-on work goes to the shared Sonnet worker **`zlomiarz-dev`** (`.claude/agents/zlomiarz-dev.md`), whatever model the main session runs on.
- **The conductor does:** reading the issue, design decisions, splitting work, a short **brief** per task, reviewing the result (diff + a quick look in the browser), and merging when a person says "merge".
- **zlomiarz-dev does:** one task per brief: code, browser test, commit, draft PR, short report.
- **A brief contains:** the issue number, the branch base, the files it may touch (and which are shared), what the player should see, how to test it, and the moodboard points that matter.
- **Run workers in parallel** only when their tasks touch **different files**. Tasks that touch the same files go one after another (or stacked, named in the brief).
- **Keep for the conductor:** tricky 3D maths (rotations, collision boxes, stairs), cross-cutting refactors, anything needing a decision from the people.
- **Small things** (one edit, a question, a quick check) the conductor just does itself, and so does anything a person explicitly asks it to do itself.
- **Prefer a fresh session per issue** over one endless session: long sessions are the biggest token cost.

### 🤖 Agent R1 (token saver)
`/agent-r1 <task>` (or "R1, …") runs **Agent R1** (`.claude/skills/agent-r1/SKILL.md`): it splits a task into parts, rates each one 0–4 and sends it to the cheapest worker that can do it well:
- **0 Mikro:** the conductor does it itself, no worker.
- **1 Łatwe:** `zlomiarz-lekki` (Haiku): numbers in `src/data/`, texts, palette colours, docs.
- **2 Średnie:** `zlomiarz-dev` (Sonnet): normal features and clear bugs.
- **3 Trudne:** `zlomiarz-ciezki` (Opus): 3D maths, collisions, `src/net/` sync, refactors, unknown bugs.
- **4 Decyzja:** ask the people first.
If a worker fails, R1 moves the part up one level. `/agent-r1 plan <task>` only shows the plan.

## Git workflow (always)
- **Never commit to `main` directly.** Create a branch named after the issue, for example `12-stove-burning`.
- Start from the latest `main`.
- Open a pull request when done, with `Closes #<issue>` in the description and a "How to test" section.
- Keep PRs small: one issue per PR.

## Avoiding conflicts between the three people
- **🔦 Raider** owns `src/raid/` and the raid HUD.
- **🔥 Boss of the Cellar** owns `src/cellar/` and the cellar screens.
- **💰 Trader** owns `src/market/`, `src/minigames/`, and the scrapyard and minigame screens.
- Check the issue's label to see whose area a task belongs to, and stay inside that area.
- Shared files: `index.html`, `src/main.js`, `src/state.js`, `src/data/*`. Change these only when the task needs it, keep the edits minimal, and **say clearly in the PR that a shared file was changed**.
- Don't reorganise or reformat files outside the task.

## Code style
- Keep each file focused and reasonably small. Prefer adding a new file over growing a giant one.
- Put tunable numbers (prices, weights, speeds) in `src/data/` so they can be balanced without touching logic.
- Comment the *why* briefly, in English.
- Game state that should be saved lives in `src/state.js`.
