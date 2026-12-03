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

## 🔒 Privacy (this repo is PUBLIC)
Full rules: `docs/PRIVACY.md`. Short version:
- **Never commit personal data:** faces or recognisable people, number plates, readable shop signs or house numbers, names, e-mails, phone numbers, GPS coordinates, photo metadata (EXIF), tokens. Photos from the private moodboard repo (`zntk-*`, `osiedle-*`, anything with people) **never** get copied here as files: only describe what we take from them.
- **At the start of a session** run `git config core.hooksPath`. If it doesn't print `.githooks`, run `sh tools/install-hooks.sh` (turns on the commit and push check).
- **Before committing a new image:** strip metadata (`convert in.jpg -strip out.jpg`), make sure nothing in it identifies a person, and add a row to the photo register in `docs/PRIVACY.md`.
- **If `node tools/privacy-check.mjs` fails, fix the cause.** Never use `--no-verify`, and never put a file in `.privacy-allow` without a person's OK and a real reason.
- **If something leaked:** follow "If something leaked" in `docs/PRIVACY.md` and tell the people.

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
