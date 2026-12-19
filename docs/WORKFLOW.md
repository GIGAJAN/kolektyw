# How we work together (vibe coding edition)

None of us writes code by hand. We describe what we want, Claude builds it, and **we test, review and steer**. These rules keep three people (and their three Claudes) from stepping on each other.

## The cycle for every task

1. **Pick an issue** on GitHub (Issues tab) and **assign it to yourself**, so the others know you're on it.
2. **Start a Claude chat** linked to this repo and say something like:
   > "Work on issue #12. Make a new branch, build it, and open a pull request."
3. **Claude makes a branch,** a private copy of the game where your changes live until they're approved.
4. **Test it yourself.** Play it. Does it do what the issue says? If not, tell Claude what's wrong in plain words: "The stove is floating in the air", "I can walk through walls".
5. **Claude opens a pull request (PR).** Put "Closes #12" in the description so the issue closes automatically.
6. **One teammate reviews it.** Add them under **Reviewers** in the PR's right sidebar. **Take turns** so everyone reviews everyone (for example, Raider → Boss of the Cellar → Trader → Raider). The reviewer doesn't read the code. They **play it** and comment:
   - ✅ "Works, approved."
   - 💬 "Works, but the cable is hard to see. Can it be brighter?"
   - ❌ "When I pick up the cable the game freezes."
7. **Merge** once it's approved. The change goes into `main`, and a few minutes later the download link has the new version: https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip

## The automatic check

Every pull request that changes `godot/` runs the **`godot`** check (a GitHub Action). It starts the game headless, runs the tests in `godot/test/` and **fails on any script error**. It also builds the game: download **zlomiarz-windows** from the run's *Artifacts*, unzip it and play `zlomiarz.exe`, that is how you test a PR. **Don't merge until `godot` is green.** If it fails, copy the error to Claude and ask for a fix.

The old browser version is an archive (#420). Its `smoke` check (`tests/smoke.mjs`) no longer runs on pull requests; it can be started by hand (Actions → `js-archive` → Run workflow).

## How the lead and helper waves work

For bigger pushes we use **waves** (the log is in [#66](https://github.com/GIGAJAN/kolektyw/issues/66)):
1. The **lead** (Claude Opus) turns the plan into small issues, one or more per role.
2. **Helpers** (Claude Sonnet, one per role; the graphics helper `zlomiarz-art` runs on Opus) build in parallel, each on its own branch and pull request, each in its own folder, so they don't collide.
3. Each pull request passes the automatic check and a review.
4. After the wave, **all three of us play `main`** and report what feels wrong, and the lead re-plans. Any of us can stop a merge with the `do-not-merge` label.

## Golden rules

- 🚫 **Never push straight to `main`.** Always use a branch and a PR.
- 🧩 **Small tasks.** One issue = one feature = one PR. Small PRs are easy to review and rarely conflict.
- 📁 **Stay in your folder.** 🔦 Raider: `src/raid/`. 🔥 Boss of the Cellar: `src/cellar/`. 💰 Trader: `src/market/` and `src/minigames/`. If you need to change a **shared file** (`state.js`, `data/*`, `main.js`, `index.html`), tell the other two first.
- 🎨 **The moodboard is the law for assets.** Anything you can see or hear (models, colours, lights, UI, sounds) follows [MOODBOARD.md](MOODBOARD.md). Something new that isn't on the board? Add it to the board in the same PR. Reviewers: if it doesn't look or sound like the board, say so.
- 🔄 **Start from fresh `main`.** Before a new task, ask Claude: "Update to the latest main first."
- 💬 **Talk.** A quick message ("I'm changing how items work") saves an hour of untangling.

## When things go wrong

- **"Merge conflict":** two people changed the same lines. Ask Claude: "Resolve the merge conflict with main." Two different features are both kept; if both sides changed the same thing, the **newer** solution replaces the older one (Claude asks first if that would throw away a bigger feature). Then test again.
- **The game shows a black screen or crashes:** open the failed `godot` check (or run the game from the Godot editor, the *Output* panel at the bottom) and paste the red error to Claude.
- **Something broke after a merge:** ask Claude: "The last merge broke X. Find out which change caused it and fix it." Everything in git can be undone.

## How to test before merging

Download the PR's build: open the PR's `godot` check → *Summary* → *Artifacts* → **zlomiarz-windows**, unzip, run `zlomiarz.exe`. Or open the `godot/` folder in the Godot editor and press F5. (The old browser version at https://gigajan.github.io/kolektyw/ is an archive and no longer changes.)

## Good prompts for Claude

- Describe **what the player sees and does**, not the code: "When I walk up to a cable and press E, it disappears and my bag weight goes up."
- Give **how to test it**: "I should be able to pick up 3 cables, and the 4th should say 'bag full'."
- Point to the design: "Follow docs/GAME_DESIGN.md section 5 for the stove."
- Point to the look: "Use the moodboard palette and the 'Light and weather' section for the depot at night."
- When it's wrong, describe **what happened vs what you expected**.
