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
  data/                 ← tables of items, metals, locations, upgrades   (shared: easy to edit, just numbers and names)
    items.js
    metals.js
    locations.js
    upgrades.js
  raid/                 ← 🔦 Raider
  cellar/               ← 🔥 Boss of the Cellar
  market/               ← 💰 Trader
  minigames/            ← 💰 Trader (one file per minigame)
  ui/                   ← shared pieces of the interface (each person owns the screens for their own area)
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

Each milestone ends with something **playable**. Don't start the next milestone until the current one works.

### 🧱 M0: Foundations (all three together, one person driving, the others watching)
- [ ] #2 Project skeleton: `index.html`, Three.js, a grey 3D room you can see
- [ ] #3 Turn on GitHub Pages so the game has a public link
- [ ] #4 Agree on the **item format** and create `state.js` + `data/items.js`

**Done when:** all three of you open the link and see a 3D room.

### 🔁 M1: The smallest playable loop
| 🔦 Raider | 🔥 Boss of the Cellar | 💰 Trader |
|---|---|---|
| #5 First-person controls (WASD + mouse) | #9 Cellar scene with a barrel stove | #11 Scrapyard screen: sell copper at a fixed price + money counter |
| #6 A test building with cables you can pick up (E) | #10 Put cable in the stove → get burnt copper | #12 Switching scenes (cellar ↔ raid ↔ scrapyard) |
| #7 Bag with a weight limit + raid HUD | | |
| #8 Extraction: walk to your car and press E | | |

**Done when:** you can walk in, grab a cable, leave, burn it, sell it and see your money go up.

### 💰 M2: Choices and economy
| 🔦 Raider | 🔥 Boss of the Cellar | 💰 Trader |
|---|---|---|
| #13 4–5 cable types with different metals and weights | #17 Stripping bench: bright copper vs burnt copper | #16 Prices change every day + price board with history |
| #14 Inspect cable (F) to see copper vs aluminium | #18 Heat meter (smoke from burning) | #40 Cable stripping minigame (used by the stripping bench) |
| #15 Raid timer (flashlight battery / nightfall) | #19 Upgrade shop for stations (level 2) + save/load | |

**Done when:** choosing what to carry, and when to sell, actually matters.

### 🏚️ M3: Random buildings
| 🔦 Raider | 🔥 Boss of the Cellar | 💰 Trader |
|---|---|---|
| #20 Level generator from room templates | #23 Location map in the cellar to choose a raid | #25 Radio with market news events |
| #21 Loot tables per location type | #24 Garage: vehicles (carry capacity, which locations you can reach) | |
| #22 Panel block + telephone exchange locations | | |

### ⚡ M4: Danger
| 🔦 Raider | 🔥 Boss of the Cellar | 💰 Trader |
|---|---|---|
| #26 Live wires + fuse box | #29 Police raid on the cellar when Heat is too high | #30 Shady buyer + pawnshop |
| #27 Guard with a patrol route and flashlight cone + noise meter | | |
| #28 Failing a raid drops part of the bag | | |

### 💎 M5: Electronics and rare metals
| 🔦 Raider | 🔥 Boss of the Cellar | 💰 Trader |
|---|---|---|
| #31 Electronics as loot (TVs, radios, military boards) | #35 Chemical lab | #34 Electronics dismantling minigame |
| #32 Tool gating: bolt cutters, angle grinder, gloves | | #36 Rare metals on the market (gold, palladium, platinum) |
| #33 Military radar base location | | |

### 🎨 M6: Atmosphere and polish (all three, pick what you like)
#37 Sound, #38 visual atmosphere, #39 the game's goal/ending. Plus anything else: more locations, winter weather, catalytic converters, scrapyard reputation and special orders.

> The Raider has the most tasks, but they're mostly small. If you finish early, help whoever is behind or pick up an M6 task.

---

All of these tasks are also on the GitHub **Issues** tab, labelled by role (🔦 raider / 🔥 cellar / 💰 trader / 🤝 together) and grouped by milestone. Pick an issue, assign it to yourself, and go.
