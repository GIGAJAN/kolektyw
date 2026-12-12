<p align="center">
  <img src="docs/img/banner.svg" alt="Złomiarz: a night skyline of chimneys, a panel block and a flashlight beam" width="100%">
</p>

<p align="center">
  <b>A low-poly, first-person scrap-collecting extraction game<br>set in a collapsed post-Soviet republic in the late 1990s.</b>
</p>

<p align="center">
  <a href="https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip"><b>⬇️ Download the game (Windows)</b></a> ·
  <a href="https://gigajan.github.io/kolektyw/">Old browser version (archive)</a> ·
  <a href="docs/GAME_DESIGN.md">Game design</a> ·
  <a href="docs/ROADMAP.md">Roadmap</a> ·
  <a href="https://github.com/GIGAJAN/kolektyw/issues">Issues</a>
</p>

---

> **🛠️ The game now lives in [`godot/`](godot/) (Godot 4.8).** That is the only active project. The browser version below (JS + Three.js in `src/`) is an **archive, kept for reference**: it still runs at the link above, but nothing new is built in it. **[⬇️ Download the newest version (Windows)](https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip)**, unzip it and run `zlomiarz.exe`. The link always gives the latest build of `main`.

## 🔥 What is Złomiarz?

*Złomiarz* is Polish for "the scrapper".

The factories have closed, the state has fallen apart and the trains run twice a week. You live in a damp **cellar under a panel block** and make your living the only way left: **scrapping metal**.

At night you raid abandoned boiler houses, railway depots, telephone exchanges and military bases with a flashlight and a bag. You look for the good cable, dodge a drunk railway guard and his dog, and drive home before your battery dies. Back in the cellar you **burn** the cable (fast, smoky) or **strip** it (slow, pays better), then sell at the **skup złomu** (scrapyard) when the price board says copper is up.

Everyone else is leaving by train, by bus or across the border. **You're leaving by building a space elevator out of scrap** in the courtyard of your panel block. It's absurd, it's obsessive, and it gives every kilogram a purpose: copper you sell is money for tools, copper you keep is a metre of tether. Build it and see what happens.

> It plays like an extraction game: **going in is easy, getting out with a full bag is the hard part.**

## 📸 In the game

<p align="center">
  <img src="docs/img/screenshots/cellar.jpg" alt="The cellar: a fire pit under a hood, a barrel stove, shelves of jars and light falling through barred windows" width="100%">
  <br><sub><b>The cellar.</b> Your home base under the panel block: barrel stove, fire, stripping bench, and the shop buttons top right.</sub>
</p>

<table>
  <tr>
    <td width="50%"><img src="docs/img/screenshots/boiler-house.jpg" alt="An abandoned brick boiler house with rubble on the floor and a copper cable coil"><br><sub><b>The boiler house.</b> Rubble, brick and a copper coil waiting by the door. Your first raid.</sub></td>
    <td width="50%"><img src="docs/img/screenshots/depot.jpg" alt="The railway depot at night: the guard in his cap stands by the tracks and asks for a bribe in Russian"><br><sub><b>The depot at night.</b> «Протокол — это бумага. Бумага — это время.» (Paperwork is paper. Paper is time.) He'll take 40 roubles.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/img/screenshots/courtyard.jpg" alt="The courtyard of the panel block at night with a steel lattice tower and a capsule under construction"><br><sub><b>The courtyard.</b> The elevator grows here, stage by stage, under the neighbours' windows.</sub></td>
    <td width="50%"><img src="docs/img/screenshots/title.jpg" alt="The title screen over the boiler house: Złomiarz, space elevator from scrap, with New game, Settings and Credits"><br><sub><b>The title screen.</b> «Winda kosmiczna ze złomu»: a space elevator from scrap.</sub></td>
  </tr>
</table>

<sub>Screenshots of the archived browser version (taken by <code>tests/smoke.mjs</code>).</sub>

## 🔁 The loop

<p align="center">
  <img src="docs/img/core-loop.svg" alt="The core loop: plan, raid, extract, process, sell, upgrade" width="85%">
</p>

## 🎮 What the browser version had (archive)

Everything below describes the **archived browser version**, the reference for what the Godot version is catching up to (order: [`docs/GODOT_GAMEPLAY_PLAN.md`](docs/GODOT_GAMEPLAY_PLAN.md)). Open **https://gigajan.github.io/kolektyw/**. It runs in the browser with nothing to install, and your game **saves itself** (autosave when you come home and after selling).

### Goal
Build the **space elevator** in your courtyard: six stages (foundation, tower, power, tether, control electronics, launch), each needing specific metals and, at the end, money. Every stage is visible in the courtyard. What happens at the top is for you to find out.

### Places
| Place | Tier | What's there | Dangers |
|---|---|---|---|
| 🏚️ **Boiler house** | 1 | Your first raid: side rooms full of cable, and a yard with your car | None, it's where you learn |
| 🐄 **Kolkhoz barn** | 1 | A **new generated building every raid** (seeded, so a good map can be repeated) | Stray dogs in the dark |
| 🏢 **Panel block** | 1 | Wiring torn from walls, old TVs and fridges | Residents hear every step and call the militia |
| ☎️ **Telephone exchange** | 2 | Relay halls, trays of thin phone cable | Darkness, rotten floors |
| 🚂 **Railway depot (night)** | 3 | Catenary wire, motors | A drunk OKT watchman and his dog. He'd rather take a bribe than do paperwork |
| 📡 **Radar base** | 4 | Military boards with gold and palladium | Soldiers on patrol, mines, radiation |

Across all places: **live wires and fuse boxes**, locked gates, a **noise meter**, a weight-limited bag, a wristwatch, a draining flashlight battery and nightfall. If you're caught or stay too long, you escape but **drop about half of your bag**.

### Home
| | Already in the game |
|---|---|
| 🔥 **Stove** | Rusty barrel, then brick stove, then a smelting furnace (levels 1-3). Burning is fast and smoky |
| 🔪 **Stripping bench** | Knife, hand stripper, motorised stripper. A timing minigame gives **bright copper**, which pays best |
| 🔧 **Electronics bench** | Screwdriver to full repair bench. A dismantling minigame: screws, desoldering, sorting parts |
| 🧪 **Chemical lab** | Plastic tubs, glass set, fume hood. A recipe minigame with a notebook to recover precious metals |
| ⚡ **Generator** | Petrol and diesel generators power the electric stations |
| 🗺️ **Map** | On the cellar wall: pick your raid. Locked places tell you which vehicle you need |
| 🚗 **Garage** | **Rower** (bicycle), **Łada 2105**, **Furgon UAZ**: more bag capacity and farther places |
| 🛰️ **Courtyard** | The elevator build site: donate metal to a stage, watch it grow |

### Tools
Bolt cutters (locked gates), angle grinder (thick cable), insulated gloves (live cable) and a voltage tester (shows which cable is live). Bought in the cellar's upgrade shop. You also **inspect cable with `F`** to see whether the core is copper, aluminium or steel.

### Money
| | Already in the game |
|---|---|
| 💰 **Scrapyard (skup złomu)** | Daily prices with a price board and history. Selling a lot lowers the price |
| 📻 **Radio** | News events that move prices. Some are false rumours |
| 💍 **Pawnshop** | Valuables, with haggling |
| 🕶️ **Shady garage buyer** | Pays more, sometimes short-weighs you |
| 📋 **Special orders and reputation** | The scrapyard owner asks for specific metals by a deadline. Reputation gives better prices |
| 💎 **Rare metals** | Silver, gold, palladium: sold in grams, with limited demand |

### Feel
- 🔊 **Sound and music:** everything is generated in code. 3D footsteps, the guard's keys, dogs, wind, a crackling fire, radio static, and a quiet score. `M` mutes sound, `N` toggles music.
- 🕹️ **Retro look:** a low-res, dithered PS1-style picture with fog (can be switched off in settings).
- 🧭 **Title screen, pause menu, settings and credits:** continue or start a new game, volume sliders, mouse sensitivity, invert Y, retro switch.

### Heat and the militia
🌡️ **Heat** is the neighbours' suspicion. Burning smoke, the shady buyer, chemistry-lab fumes and elevator stages all raise it (the brick stove halves the smoke), and it cools each night. At 75 or more, the **militia raid your cellar** when you come home and confiscate 25-60% of your stored scrap. Locked cabinets (storage level 3) protect precious metals. The radio warns you from Heat 50, and a police scanner from 35.

### Not built
Ideas we left out: catalytic converters, the abandoned hospital, winter weather. See the [game design](docs/GAME_DESIGN.md).

### 👥 Play with friends
Up to 3 people, each in their own browser. Pause (`Esc`) → **Gra ze znajomymi**.
1. One of you picks **Załóż pokój** and gets a 4-letter code, e.g. `KXQP`.
2. The others type the code and pick **Dołącz**.
3. When you're in the same place you see each other (a figure with a name). In a random building you all get the same building, and a cable one of you picks up is gone for the others.
4. **The cellar is shared: it's your hub.** You all play on the host's save: one storage, one pile of money, the same upgrades, tools and space elevator. Whatever anyone brings home lands in the same cellar. A friend's own save is left alone and comes back when they leave the room.

The raid bag and the guards are separate for each player. It works browser to browser (WebRTC via [PeerJS](https://peerjs.com)); PeerJS's free public server is only used so the browsers can find each other.

### Controls
| Key | Action |
|---|---|
| `W` `A` `S` `D` | Walk |
| `Shift` | Run (loud!). Uses stamina: run dry and you can't sprint for a while, and you pant (guards hear it). A heavy bag slows you down |
| Mouse | Look around (or drag, if the mouse can't be captured) |
| `F` | Pick up / use / talk / drive home / ride the elevator |
| `R` | Inspect a cable: cut the end and look at the core |
| `C` | Crouch / stand up: slower, much quieter, harder to see (watch the light gem at the bottom) |
| `V` | Lie down / get up: crawl very slowly and almost silently. You fit under the depot's wagons, and in their shadow a guard walks right past (getting up needs room above you) |
| `F` at a ladder | Grab it, then `W` climbs up and `S` climbs down. The depot wagons have one at the end: from the roof you see far, but against the sky you're easier to spot. Walking off the roof is a 3.6 m fall |
| `F` at a window or low fence | Climb through / over it (under a second, a bit noisy). Generated buildings have broken windows in some outside walls, and their yards a low plank fence |
| `F` at a door | Open / close it. Hinges creak (neighbours and soldiers hear it); crouched (`C`) you open it slowly and quietly. A closed door blocks eyes; a soldier who saw a door shut and later sees it open comes to check |
| `F` at a wardrobe, locker or wagon door | Hide inside: you peek out through a crack and guards walk past. Panting still gives you away, and a dog can smell you. `F` or any walking key to step out (a small creak) |
| `Space` | Jump: up onto crates and low things. Landing is loud. A fall from 2.5 m or more hurts your leg: you limp slower; the third bad fall in one raid sends you home |
| `Alt` | Slow, quiet walk (quieter than walking, faster than crouching). Floors matter: glass, metal grating and puddles are loud, wood creaks, dirt and sand are quiet |
| `L` | Flashlight on / off (buy a headlamp and coloured bulbs in the cellar shop, swap bulbs in the backpack). Off saves the battery, and guards only spot you when you are closer |
| `Q` / `E` (hold) | Lean left / right to peek round a corner (your feet stay behind cover) |
| `G` | Throw a sausage to the dog (depot) |
| `Esc` | Pause menu, and close any screen |
| `I` / `Tab` | Open the backpack: see what you carry, drop things you don't want |
| `M` | Sound on/off |
| `N` | Music on/off |
| `T` / `Y` | Confirm the ride up when the elevator is finished (`N` or `Esc` to stay) |

### 🧪 Debug links (for testers)
Add these to the address. They only work with `?debug`, except `?newgame`.

| Link | What it does |
|---|---|
| `?debug` | Shows a skip button (cellar to raid and back) |
| `?debug&scene=<id>` | Start straight in a place: `cellar`, `building`, `depot`, `kolkhoz`, `panelBlock`, `phoneExchange`, `radarBase`, `courtyard` |
| `&seed=<n>` | With `scene=kolkhoz`: repeat the same generated building |
| `&elevator=<0-6>` | Set the elevator to that many finished stages |
| `&rich` | 50 000 roubles and plenty of every metal the elevator needs |
| `&ending` | In the courtyard: jump to the ending |
| `?newgame` | Wipe the save and start fresh (works without `?debug`) |

Example: `?debug&scene=courtyard&elevator=6&rich`.

## 🖼️ Inspiration

The mood we're chasing: brick, concrete, rust, fog and things nobody has looked after for ten years. These photos are references for the **atmosphere only**. All places in the game are made up.

<table>
  <tr>
    <td width="33%"><img src="docs/img/inspiration/railway-depot.jpg" alt="Abandoned round railway depot with brick arches"><br><sub><b>The depot.</b> A roundhouse where the trains stopped coming.</sub></td>
    <td width="33%"><img src="docs/img/inspiration/boiler-house.jpg" alt="Abandoned boiler house with two brick chimneys"><br><sub><b>The boiler house.</b> Our first raid location.</sub></td>
    <td width="33%"><img src="docs/img/inspiration/factory.jpg" alt="Black-and-white abandoned brick factory behind bare trees"><br><sub><b>The kombinat.</b> Industrial cable, motors, guards with dogs.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/img/inspiration/panel-block.jpg" alt="Five-storey Soviet panel apartment block behind trees"><br><sub><b>The panel block.</b> Home: your cellar is underneath.</sub></td>
    <td><img src="docs/img/inspiration/soviet-electronics.jpg" alt="Pile of wrecked Soviet electronic equipment"><br><sub><b>Electronics.</b> Gold pins and palladium capacitors, late game.</sub></td>
    <td><img src="docs/img/inspiration/radar-base.jpg" alt="Giant over-the-horizon radar array above a forest"><br><sub><b>The radar base.</b> The richest, most dangerous place.</sub></td>
  </tr>
</table>

### Games, films and looks that inspire us
Only as a reference for the **feel**. We don't copy their characters, art, music or levels.

- **Extraction games** (*Escape from Tarkov*, *Hunt: Showdown*): the "is it worth staying longer?" tension of carrying out what you found.
- ***Lethal Company***: collecting scrap in a dark, abandoned place to meet a money target.
- ***Thief: The Dark Project***: stealth driven by light and sound. Listen before you move.
- ***S.T.A.L.K.E.R.*** and Tarkovsky's ***Stalker*** (1979): the post-Soviet ruin mood, quiet and heavy.
- ***Papers, Please***: Eastern Bloc bleakness with a dry sense of humour, and money that never quite stretches.
- ***Hardspace: Shipbreaker***: the joy of knowing which material is worth what.
- **The PS1 horror look**: low polygons, fog, limited colours and a flashlight doing all the work.

More in the [moodboard](docs/MOODBOARD.md). Add yours!

## 👥 The team

Three friends who **don't write code** are learning to build a game together by *vibe coding*. We describe features in plain words, Claude builds them, and we test and review each other's pull requests **by playing**.

| Role | Owns |
|---|---|
| 🔦 **Raider** | The world, buildings, loot, dangers and extraction (`src/raid/`) |
| 🔥 **Boss of the Cellar** | Home base, processing stations, upgrades, vehicles (`src/cellar/`) |
| 💰 **Trader** | Scrapyard, metal prices, buyers, minigames (`src/market/`, `src/minigames/`) |

## 🤖 How it was built

Three friends and **Claude Code**. After the first playable loop we ran the rest as **waves**: a lead Claude (Opus) split each wave into issues, then **three Sonnet helpers worked in parallel**, one per role, each on its own branch and pull request. Every pull request had to pass an **automatic check** (the game loads in a headless browser, walks every place and fails on any red console error, and takes the screenshots above), and every change you can see or hear had to follow the **mandatory [moodboard](docs/MOODBOARD.md)**. After each wave the three of us played `main` and told the lead what felt wrong. The whole progress log is in [#66](https://github.com/GIGAJAN/kolektyw/issues/66); how we work is in [WORKFLOW.md](docs/WORKFLOW.md).

## 📚 Docs
| Doc | What's inside |
|---|---|
| [Game design](docs/GAME_DESIGN.md) | The full idea: loop, locations, cables, cellar stations, market, minigames, the elevator |
| [Roadmap and work split](docs/ROADMAP.md) | Milestones, folder layout, who builds what |
| [How we work](docs/WORKFLOW.md) | Branches, pull requests, reviewing, prompting Claude |
| [The railway guard](docs/NPC_RAILWAY_GUARD.md) | The OKT watchman and his dog: looks, behaviour, every line he says |
| [Moodboard](docs/MOODBOARD.md) | The look, sound and feeling of the game |
| [Balance notes](docs/BALANCE.md) | Why the numbers are what they are: elevator stages, orders, reputation |
| [CLAUDE.md](CLAUDE.md) | Rules that every Claude chat follows in this repo |

## 🛠️ Tech
Plain HTML and JavaScript, with **[Three.js](https://threejs.org/)** loaded from a CDN. There's **no build step**: what's in the repo *is* the game, served by GitHub Pages. To run it locally, use `python3 -m http.server` in the repo folder and open `http://localhost:8000/`. Double-clicking `index.html` won't work, because browsers block modules over `file://`.

## 📸 Photo credits
All photos are from [Wikimedia Commons](https://commons.wikimedia.org), resized and cropped.

| Photo | Author | Licence |
|---|---|---|
| [Malaya Vishera abandoned railway depot](https://commons.wikimedia.org/wiki/File:Malaya_Vishera_abandoned_railway_depot_(28203943080).jpg) | Artem Svetlov | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0) |
| [Former Karosta Boiler House](https://commons.wikimedia.org/wiki/File:Former_Karosta_Boiler_House_-_panoramio.jpg) | ---=XEON=--- | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0) |
| [St. Petersburg. The old abandoned factory 6](https://commons.wikimedia.org/wiki/File:St._Petersburg._The_old_abandoned_factory_6_(49904218327).jpg) | Sergei F | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0) |
| [Khrushchyovka in Kyiv](https://commons.wikimedia.org/wiki/File:Khrushchyovka_in_Kyiv.jpg) | Dio vinogradoff | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) |
| [Duga radar system: wreckage of electronic devices](https://commons.wikimedia.org/wiki/File:Duga_radar_system-_wreckage_of_electronic_devices_(37885983754).jpg) | Jorge Franganillo | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0) |
| [DUGA Radar Array near Chernobyl, Ukraine 2014](https://commons.wikimedia.org/wiki/File:DUGA_Radar_Array_near_Chernobyl,_Ukraine_2014.jpg) | Ingmar Runge | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0) |

The banner and loop diagram are our own.
