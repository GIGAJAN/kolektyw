# Playtest feedback plan (December 2026)

> **Status: PLAN, agreed on 6 December 2026.** A friend played the depot raid and was impressed ("shocking how
> playable it is already"). This file collects his feedback, what we decided about each point, the issue for
> each one, and the order to build them in. Details live in each issue; this page is the map.

> **Status note, 2026-12-21:** this plan was written for the browser (JS) version. File pointers such as
> `src/data/` are only the reference now; the game is built in `godot/`. In Godot:
> 1. More cables: yes, the depot has wall cables (#320 closed).
> 2. Exit markers: yes, hold X (#321).
> 3. Bigger, vertical map: partly, "Depo 6 (test)" is being built.
> 4. The eye: yes (#322), but the noise and visibility bars are there too.
> 5. Throwing stones: yes, hold Q (#323).
> 6. Sausage: no (#324 open).
> 7. Controls screen and rebinding: yes, Menu → Klawiszologia (#325 still open on GitHub).

## 1. The feedback

1. Still **too few cables**, even after #303 / #304.
2. The **exit (exfil) is badly marked**.
3. The **map is too small**; a good size would be Factory from Tarkov, and **more vertical**.
4. Replace the light / noise bars with **one visibility eye in the middle of the screen**.
5. **Distract a guard** by throwing a stone or another item.
6. **Sausage** as an inventory item, with a visible model and a throwing animation.

Added by us in the same conversation:

7. A **controls screen** in the menu, **rebinding keys** in the settings, and **no shortcut line** at the bottom.

## 2. UI reference

Early Unreal Tournament (pre-alpha): https://www.youtube.com/watch?v=vhdv19GP6C4. Two ideas worth taking:

- **Everything important sits at the crosshair** (small numbers under it, nothing in the corners) → the eye (#322).
- **Places marked in the world** with a small label, icon and distance ("Delivery Point", "Plaza") → exits (#321).

We take the **layout**, never the look: the style comes from `docs/MOODBOARD.md`.

## 3. Points, decisions and issues

| # | Point | Issue | Decisions | Area |
|---|---|---|---|---|
| 1 | More cables | [#320](https://github.com/GIGAJAN/kolektyw/issues/320) | About **+50%** on today's ranges, numbers only in `src/data/`. A bike still can't take it all (#304 rule). Only the current depot; the new depot and PGR have their own cable plans. | 🔦 raider |
| 2 | Exit markers | [#321](https://github.com/GIGAJAN/kolektyw/issues/321) | Shown **only while you hold a key** (proposal **X**, free today). A label over each exit: vehicle icon + name + distance, e.g. `Wyjazd: rower · 42 m`. Paper `#e8dfc8` monospace with a soft shadow, no neon, no arrows. | 🔦 raider |
| 3 | Bigger, vertical map | comment on [#311](https://github.com/GIGAJAN/kolektyw/issues/311) | No new issue: the new depot (200 × 196 m, #311–#314) is already bigger than Factory. Asked it for **more vertical play**: climbable roofs and ramps, the footbridge, upper floors of the signal box and hall, ladders, loading ramps. | 🔦 raider |
| 4 | The drunk's eye | [#322](https://github.com/GIGAJAN/kolektyw/issues/322) | One bloodshot, tired eye under the crosshair replaces HAŁAS / WIDOCZNOŚĆ. **About 70% realism** (late PS1), drawn in code, no image files, no gore. 100% realism was rejected (needs a photo, against the moodboard). Full plan: [`EYE_HUD.md`](EYE_HUD.md), preview: `tools/eye-preview.html`. | 🔦 raider (stealth worker) |
| 5 | Throwing stones | [#323](https://github.com/GIGAJAN/kolektyw/issues/323) | One shared throwing system: hold a key to aim, release to throw in an arc (up to about 15 m). Stones to pick up. Where it lands makes noise (loud on metal, quiet on grass); a guard who hears it goes to check. | 🔦 raider (stealth worker) |
| 6 | Sausage item | [#324](https://github.com/GIGAJAN/kolektyw/issues/324) | Built **on #323**. The sausage becomes a real inventory item with weight and an icon; a low-poly model in the hand while G is held; a throw animation; lands where you aim (not always 6 m ahead). The dog still goes for it; multiplayer message `gsausage` kept. | 🔦 raider |
| 7 | Controls screen and rebinding | [#325](https://github.com/GIGAJAN/kolektyw/issues/325) | Remove the `#hint` line at the bottom. New "Klawiszologia" screen in the title and pause menus. Rebinding in the settings, saved in the browser, with "restore defaults" and a warning on a taken key. Most keys are hard-coded across files today, so **two PRs**: (a) move every key into `src/data/controls.js` + the controls screen, (b) rebinding. | 🤝 together |

## 4. Order of work

One session and one PR per issue (CLAUDE.md). Issues that touch **different files** can run at the same time.

| Wave | Issues | Why this order |
|---|---|---|
| 1 | **#320** cables, **#321** exit markers, **#322** the eye | Different files: cable data, a new marker file, a new eye file. Can run in parallel. |
| 2 | **#323** throwing stones | Touches the stealth / guard code, like the eye: after #322 is merged. |
| 3 | **#324** sausage | Needs the throwing system from #323. |
| 4 | **#325 (a)** then **#325 (b)** | Touches shared files and every area's key handling: best when the others are merged, to avoid conflicts. New keys from #321 and #323 then move into `CONTROLS` with the rest. |
| (parallel) | Vertical depot | Part of the depot rebuild (#311–#314), its own sessions. |

## 5. How to test the whole batch (when built)

- Depot (`?debug&scene=depot`): clearly more cables; hold X to see the three exits with distances.
- The eye under the crosshair instead of the bars: slit in shadow, wide open and orange-rimmed when seen.
- Pick up a stone, throw it behind a guard onto metal: he goes to check.
- Open the inventory: a sausage; hold G to see it in your hand, release to throw it to the dog.
- No shortcut line at the bottom; Menu → Klawiszologia lists every key; rebinding a key changes the prompts too.
