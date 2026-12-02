# Instructions for Claude in this repo

## Who you're working with
Three friends who **are not programmers** are vibe coding a game together to learn a collaborative workflow. They describe features in plain language, test by playing, and review each other's pull requests by playing, not by reading code.

- Explain what you did in plain words: what the player will see, and how to test it. Avoid jargon. If you have to use a term, explain it in one line.
- At the end of each task, give a short **"How to test"** list (steps to play and what should happen).

## The project
- **Złomiarz**: a low-poly first-person scrap-collecting extraction game. Read `docs/GAME_DESIGN.md` for the design and `docs/ROADMAP.md` for milestones, the folder layout and roles.
- Tech: plain HTML + JavaScript ES modules + **Three.js loaded from a CDN via an import map**. **No build step, no npm, no bundler.** The repo must run as-is on GitHub Pages.
- Visual style: simple geometry (boxes, cylinders), flat colours, fog, flashlight. No external 3D model files unless asked.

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
