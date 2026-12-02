# Roadmap and work split

## How the game is built (tech, in plain words)

- **It runs in the web browser.** Nothing to install and nothing to buy. You open a link and play.
- **3D comes from [Three.js](https://threejs.org/),** a free library loaded straight from the internet. It's very well known, so Claude writes good code for it.
- **No build tools.** Just plain `.html` and `.js` files. What's in the repo *is* the game.
- **GitHub Pages** hosts the game for free at `https://gigajan.github.io/kolektyw/`, so anyone with the link can play.
- **Saving** happens in the browser (localStorage), so there's no server to run.

## Folder layout: who owns what

The game is split into folders so that **each of you mostly edits different files**. That's the number one way to avoid merge conflicts.

```
index.html              ← the page that loads the game                  (shared, rarely changes)
src/
  main.js               ← starts the game, switches between scenes      (shared, small)
  state.js              ← the save game: money, inventory, upgrades, day (SHARED CONTRACT, be careful)
  data/                 ← tables of items, metals, locations, upgrades   (both: easy to edit, just numbers and names)
    items.js
    metals.js
    locations.js
    upgrades.js
  raid/                 ← 🔦 RAIDER: everything that happens inside a building
  cellar/               ← 🔥 BOSS OF THE CELLAR: home base, stations, processing
  market/               ← 🔥 BOSS OF THE CELLAR: scrapyard, prices, selling
  minigames/            ← both: each minigame is its own file
  ui/                   ← HUD and menus (raid HUD → Raider, cellar/market UI → Boss of the cellar)
docs/                   ← design docs (this file)
```

### The contract between the two halves
The raid and the cellar only talk to each other through **`state.js`** and **`data/items.js`**:
- The raid **adds items** to the inventory (`state.inventory`).
- The cellar **reads, transforms and sells** items from the inventory.

So once the item format is agreed (Milestone 0), you can each work on your own half without waiting for the other.

---

## The two roles

| | 🔦 **Raider** | 🔥 **Boss of the Cellar** |
|---|---|---|
| **Owns** | `src/raid/`, the raid HUD | `src/cellar/`, `src/market/`, cellar/market UI |
| **Builds** | First-person movement, buildings, level generator, loot spawning, cable types, dangers (live wires, guards, dogs), extraction | Home base, stove, stripping bench, upgrades, inventory screen, scrapyard, fluctuating prices, radio news, Heat and police raids |
| **Minigames** | Cable inspection | Electronics dismantling, chemical lab, smelting |
| **Feels like** | Level design and action | Economy and management |

Decide together who takes which role. You can also **swap roles every milestone** so you both learn both sides.

---

## Milestones

Each milestone ends with something **playable**. Don't start the next milestone until the current one works.

### 🧱 M0: Foundations (do it together, one person driving, the other watching)
- [ ] Project skeleton: `index.html`, Three.js, a grey 3D room you can see
- [ ] Turn on GitHub Pages so the game has a public link
- [ ] Agree on the **item format** and create `state.js` + `data/items.js`

**Done when:** you both open the link and see a 3D room.

### 🔁 M1: The smallest playable loop
| 🔦 Raider | 🔥 Boss of the Cellar |
|---|---|
| First-person controls (WASD + mouse) | Cellar scene with a barrel stove |
| A test building with cables you can pick up (E) | Put cable in the stove → get burnt copper |
| Bag with a weight limit + raid HUD | Scrapyard screen: sell copper at a fixed price |
| Extraction: walk to your car and press E | Money counter + switching scenes (cellar ↔ raid ↔ scrapyard) |

**Done when:** you can walk in, grab a cable, leave, burn it, sell it and see your money go up.

### 💰 M2: Choices and economy
| 🔦 Raider | 🔥 Boss of the Cellar |
|---|---|
| 4–5 cable types with different metals and weights | Prices change every day + price board with history |
| Inspect cable (F) to see copper vs aluminium | Stripping bench: bright copper vs burnt copper |
| Raid timer (flashlight battery / nightfall) | Heat meter (smoke from burning) |
| | Upgrade shop for stations (level 2) + save/load |

**Done when:** choosing what to carry, and when to sell, actually matters.

### 🏚️ M3: Random buildings
| 🔦 Raider | 🔥 Boss of the Cellar |
|---|---|
| Level generator from room templates | Location map in the cellar to choose a raid |
| Loot tables per location type | Vehicles in the garage (carry capacity, which locations you can reach) |
| Panel block + telephone exchange locations | Radio with market news events |

### ⚡ M4: Danger
| 🔦 Raider | 🔥 Boss of the Cellar |
|---|---|
| Live wires + fuse box | Police raid on the cellar when Heat is too high |
| Guard with a patrol route and flashlight cone + noise meter | Shady buyer + pawnshop |
| Failing a raid drops part of the bag | Station upgrades level 3 |

### 💎 M5: Electronics and rare metals
| 🔦 Raider | 🔥 Boss of the Cellar |
|---|---|
| Electronics as loot (TVs, radios, military boards) | Electronics dismantling minigame |
| Tool gating: bolt cutters, angle grinder, gloves | Chemical lab minigame |
| Military radar base location | Rare metals on the market (gold, palladium, platinum) |

### 🎨 M6: Atmosphere and polish (pick what you like)
Sounds, fog, posters, the radio, more locations, winter weather, catalytic converters, scrapyard reputation and special orders, an ending or goal.

---

All of these tasks are also on the GitHub **Issues** tab, labelled by role and milestone. Pick an issue, assign it to yourself, and go.
