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
7. **Merge** once it's approved. The change goes into `main` and onto the live link.

## The automatic check

Every pull request runs the **`smoke`** check (a GitHub Action, `tests/smoke.mjs`). It opens the game in a headless browser, visits every place and **fails on any red console error**. It also saves screenshots, which you can download from the run's *Artifacts* and which feed the README. `main` is protected: **nothing merges until `smoke` is green.** If it fails, copy the error to Claude and ask for a fix. If it was only cancelled on a time-out, re-run it.

## How the lead and helper waves work

For bigger pushes we use **waves** (the log is in [#66](https://github.com/GIGAJAN/kolektyw/issues/66)):
1. The **lead** (Claude Opus) turns the plan into small issues, one or more per role.
2. **Helpers** (Claude Sonnet, one per role) build in parallel, each on its own branch and pull request, each in its own folder, so they don't collide.
3. Each pull request passes the automatic check and a review.
4. After the wave, **all three of us play `main`** and report what feels wrong, and the lead re-plans. Any of us can stop a merge with the `do-not-merge` label.

## Saving tokens with Agent R1

Type `/agent-r1` and the task (an issue number or plain words) in your Claude chat. **Agent R1** splits it into parts, marks how hard each part is, and gives easy parts to a cheap model (Haiku), normal ones to Sonnet and only the hard ones (3D maths, multiplayer, mystery bugs) to Opus. It shows you the plan as a small table first. Want only the plan? Type `/agent-r1 plan …`.

## Golden rules

- 🚫 **Never push straight to `main`.** Always use a branch and a PR.
- 🧩 **Small tasks.** One issue = one feature = one PR. Small PRs are easy to review and rarely conflict.
- 📁 **Stay in your folder.** 🔦 Raider: `src/raid/`. 🔥 Boss of the Cellar: `src/cellar/`. 💰 Trader: `src/market/` and `src/minigames/`. If you need to change a **shared file** (`state.js`, `data/*`, `main.js`, `index.html`), tell the other two first.
- 🎨 **The moodboard is the law for assets.** Anything you can see or hear (models, colours, lights, UI, sounds) follows [MOODBOARD.md](MOODBOARD.md). Something new that isn't on the board? Add it to the board in the same PR. Reviewers: if it doesn't look or sound like the board, say so.
- 🔄 **Start from fresh `main`.** Before a new task, ask Claude: "Update to the latest main first."
- 💬 **Talk.** A quick message ("I'm changing how items work") saves an hour of untangling.

## When things go wrong

- **"Merge conflict":** two people changed the same lines. Ask Claude: "Resolve the merge conflict with main and keep both features." Then test again.
- **The game shows a black screen:** press F12 in the browser, open the *Console* tab, copy the red error and paste it to Claude.
- **Something broke after a merge:** ask Claude: "The last merge broke X. Find out which change caused it and fix it." Everything in git can be undone.

## How to test before merging

Ask Claude in your chat: "How do I run this branch locally?" The usual answer is the **Live Server** extension in VS Code, or one command in the terminal. After a merge, the live link updates within a minute or two: https://gigajan.github.io/kolektyw/

## Good prompts for Claude

- Describe **what the player sees and does**, not the code: "When I walk up to a cable and press E, it disappears and my bag weight goes up."
- Give **how to test it**: "I should be able to pick up 3 cables, and the 4th should say 'bag full'."
- Point to the design: "Follow docs/GAME_DESIGN.md section 5 for the stove."
- Point to the look: "Use the moodboard palette and the 'Light and weather' section for the depot at night."
- When it's wrong, describe **what happened vs what you expected**.
