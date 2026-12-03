# Roadmap and work split

## How the game is built (tech, in plain words)

- **It runs in the web browser.** Nothing to install and nothing to buy. You open a link and play.
- **3D comes from [Three.js](https://threejs.org/),** a free library loaded straight from the internet. It's very well known, so Claude writes good code for it.
- **No build tools.** Just plain `.html` and `.js` files. What's in the repo *is* the game.
- **GitHub Pages** hosts the game for free at `https://gigajan.github.io/kolektyw/`, so anyone with the link can play.
- **Saving** happens in the browser (localStorage), so there's no server to run.

## The team: three roles

| | 🔦 **Raider** | 🔥 **Boss of the Cellar** | 💰 **Trader** |
|---|---|---|---|
| **In one line** | Everything *out there* | Everything *at home* | Everything about *money and fiddly hands-on work* |
| **Owns folders** | `src/raid/` | `src/cellar/` | `src/market/`, `src/minigames/` |
| **Builds** | First-person movement, buildings, level generator, loot, cable types, dangers (live wires, guards, dogs), extraction | Cellar scene, stove, stripping bench, chemical lab, upgrades, garage and vehicles, location map, Heat and police raids, saving | Scrapyard, fluctuating prices and price board, radio news events, shady buyer and pawnshop, rare metals, minigames (stripping, dismantling electronics) |
| **Owns the UI for** | The raid HUD (bag, timer, noise) | Cellar screens (upgrades, map, Heat) | Scrapyard screens, minigame screens |
| **Feels like** | Level design and action | Base building and management | Economy and puzzles |

Decide together who takes which role. You can also **rotate roles every milestone** so everyone learns every part.

## Folder layout: who owns what

The game is split into folders so that **each of you mostly edits different files**. That's the number one way to avoid merge conflicts.

```
index.html              ← the page that loads the game                  (shared, rarely changes)
src/
  main.js               ← starts the game, switches between scenes      (shared, small)
  state.js              ← the save game: money, inventory, upgrades, day (SHARED CONTRACT, be careful)
  data/                 ← tables of items, metals, loot, vehicles, tools, upgrades, elevator, orders, news, sounds
                          (shared: easy to edit, just numbers and names; balance notes in BALANCE.md)
  raid/                 ← 🔦 Raider
  cellar/               ← 🔥 Boss of the Cellar
  market/               ← 💰 Trader
  minigames/            ← 💰 Trader (one file per minigame)
  ui/                   ← shared pieces of the interface: title screen, pause menu, settings, retro picture pass
  net/                  ← 🤝 playing with friends: room code, friends' figures (shared)
docs/                   ← design docs (this file)
```

### The contract between the three areas
The three areas only talk to each other through **`state.js`** and the **`data/`** files:
- 🔦 The raid **adds items** to the inventory (`state.inventory`).
- 🔥 The cellar **transforms items** (cable → copper) and spends money on upgrades.
- 💰 The market **turns metal into money**, and the minigames **turn items into better items**.

So once the item format is agreed (Milestone 0), all three of you can work at the same time without waiting for each other.

---

## Milestones

**Status: all milestones M0-M6 are built.** The work after M1 ran as parallel waves, see [#66](https://github.com/GIGAJAN/kolektyw/issues/66) and [WORKFLOW.md](WORKFLOW.md). Links below are the merged pull requests.

### 🧱 M0: Foundations ✅
- [x] #2 Project skeleton: [#42](https://github.com/GIGAJAN/kolektyw/pull/42)
- [x] #3 GitHub Pages: the live link
- [x] #4 Item format, `state.js`, `data/items.js`: [#45](https://github.com/GIGAJAN/kolektyw/pull/45)

### 🔁 M1: The smallest playable loop ✅
- [x] Raider: controls [#44](https://github.com/GIGAJAN/kolektyw/pull/44), test building [#48](https://github.com/GIGAJAN/kolektyw/pull/48), bag and HUD [#51](https://github.com/GIGAJAN/kolektyw/pull/51), extraction [#52](https://github.com/GIGAJAN/kolektyw/pull/52)
- [x] Cellar: scene [#47](https://github.com/GIGAJAN/kolektyw/pull/47), stove [#53](https://github.com/GIGAJAN/kolektyw/pull/53) and burning cable [#54](https://github.com/GIGAJAN/kolektyw/pull/54)
- [x] Trader: scrapyard [#56](https://github.com/GIGAJAN/kolektyw/pull/56), switching scenes [#49](https://github.com/GIGAJAN/kolektyw/pull/49)

### 💰 M2: Choices and economy ✅
- [x] Raider: cable types [#60](https://github.com/GIGAJAN/kolektyw/pull/60), inspect with F [#61](https://github.com/GIGAJAN/kolektyw/pull/61), raid timer [#62](https://github.com/GIGAJAN/kolektyw/pull/62)
- [x] Cellar: stripping bench [#64](https://github.com/GIGAJAN/kolektyw/pull/64), upgrade shop level 2 and saving [#77](https://github.com/GIGAJAN/kolektyw/pull/77), [#71](https://github.com/GIGAJAN/kolektyw/pull/71)
- [x] Trader: daily prices and board [#63](https://github.com/GIGAJAN/kolektyw/pull/63), stripping minigame [#79](https://github.com/GIGAJAN/kolektyw/pull/79)
- [x] #18 Heat meter: [#116](https://github.com/GIGAJAN/kolektyw/pull/116), building on Maciej's original [#65](https://github.com/GIGAJAN/kolektyw/pull/65)

### 🏚️ M3: Random buildings ✅
- [x] Raider: generator [#99](https://github.com/GIGAJAN/kolektyw/pull/99), loot tables [#100](https://github.com/GIGAJAN/kolektyw/pull/100), panel block and phone exchange [#102](https://github.com/GIGAJAN/kolektyw/pull/102)
- [x] Cellar: location map [#96](https://github.com/GIGAJAN/kolektyw/pull/96), garage [#98](https://github.com/GIGAJAN/kolektyw/pull/98)
- [x] Trader: radio and news events [#86](https://github.com/GIGAJAN/kolektyw/pull/86)

### ⚡ M4: Danger ✅
- [x] Raider: live wires and fuse box [#104](https://github.com/GIGAJAN/kolektyw/pull/104), guard with patrol [#55](https://github.com/GIGAJAN/kolektyw/pull/55), [#78](https://github.com/GIGAJAN/kolektyw/pull/78), failing drops part of the bag [#76](https://github.com/GIGAJAN/kolektyw/pull/76)
- [x] Trader: shady buyer and pawnshop [#97](https://github.com/GIGAJAN/kolektyw/pull/97)
- [x] #29 Police raid on the cellar: [#118](https://github.com/GIGAJAN/kolektyw/pull/118)

### 💎 M5: Electronics and rare metals ✅
- [x] Raider: electronics loot [#108](https://github.com/GIGAJAN/kolektyw/pull/108), tool gating [#110](https://github.com/GIGAJAN/kolektyw/pull/110), radar base [#112](https://github.com/GIGAJAN/kolektyw/pull/112)
- [x] Cellar: chemical lab [#113](https://github.com/GIGAJAN/kolektyw/pull/113), level 3 stations [#111](https://github.com/GIGAJAN/kolektyw/pull/111)
- [x] Trader: dismantling minigame [#106](https://github.com/GIGAJAN/kolektyw/pull/106), rare metals [#107](https://github.com/GIGAJAN/kolektyw/pull/107)

### 🎨 M6: Atmosphere, polish and the goal ✅
- [x] Sound: [#83](https://github.com/GIGAJAN/kolektyw/pull/83), [#87](https://github.com/GIGAJAN/kolektyw/pull/87), [#85](https://github.com/GIGAJAN/kolektyw/pull/85); music [#109](https://github.com/GIGAJAN/kolektyw/pull/109)
- [x] Visual atmosphere [#115](https://github.com/GIGAJAN/kolektyw/pull/115); title screen, settings, credits [#114](https://github.com/GIGAJAN/kolektyw/pull/114)
- [x] The goal and the ending: the space elevator [#101](https://github.com/GIGAJAN/kolektyw/pull/101), [#103](https://github.com/GIGAJAN/kolektyw/pull/103), [#105](https://github.com/GIGAJAN/kolektyw/pull/105)
- [ ] Balance pass (#93) and this docs refresh (#94)
- Not built (ideas only): catalytic converters, abandoned hospital, shop/univermag, power substation, kombinat, winter weather.

### How the waves ran
Phase 0 (automatic check, location registry, autosave, moodboard) then Wave A stakes, B sound, C random levels, D the elevator, E endgame, then polish. See the progress log in [#66](https://github.com/GIGAJAN/kolektyw/issues/66).

---

All of these tasks are also on the GitHub **Issues** tab, labelled by role (🔦 raider / 🔥 cellar / 💰 trader / 🤝 together) and grouped by milestone.
