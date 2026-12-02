<p align="center">
  <img src="docs/img/banner.svg" alt="Złomiarz: a night skyline of chimneys, a panel block and a flashlight beam" width="100%">
</p>

<p align="center">
  <b>A low-poly, first-person scrap-collecting extraction game<br>set in a collapsed post-Soviet republic in the late 1990s.</b>
</p>

<p align="center">
  <a href="https://gigajan.github.io/kolektyw/"><b>▶️ Play in your browser</b></a> ·
  <a href="docs/GAME_DESIGN.md">Game design</a> ·
  <a href="docs/ROADMAP.md">Roadmap</a> ·
  <a href="https://github.com/GIGAJAN/kolektyw/issues">Issues</a>
</p>

---

## 🔥 What is Złomiarz?

*Złomiarz* is Polish for "the scrapper".

The factories have closed, the state has fallen apart and the trains run twice a week. You live in a damp **cellar under a panel block** and make your living the only way left: **scrapping metal**.

At night you raid abandoned boiler houses, railway depots, telephone exchanges and military bases with a flashlight and a bag. You look for the good cable, dodge a drunk railway guard and his dog, and drive home before your battery dies. Back in the cellar you **burn** the cable (fast, smoky) or **strip** it (slow, pays better), then sell at the **skup złomu** (scrapyard) when the price board says copper is up.

> It plays like an extraction game: **going in is easy, getting out with a full bag is the hard part.**

## 📸 In the game

<p align="center">
  <img src="docs/img/screenshots/cellar.jpg" alt="The cellar: a fire pit under a hood, a barrel stove, shelves of jars and light falling through barred windows" width="100%">
  <br><sub><b>The cellar.</b> Your home base under the panel block: barrel stove, fire, stripping bench.</sub>
</p>

<table>
  <tr>
    <td width="50%"><img src="docs/img/screenshots/boiler-house.jpg" alt="An abandoned brick boiler house with rubble on the floor and a copper cable coil"><br><sub><b>The boiler house.</b> Rubble, brick and a copper coil waiting by the door.</sub></td>
    <td width="50%"><img src="docs/img/screenshots/depot.jpg" alt="The railway depot at night: the guard in his cap stands by the tracks and asks for a bribe in Russian"><br><sub><b>The depot at night.</b> «Протокол — это бумага. Бумага — это время.» (Paperwork is paper. Paper is time.) He'll take 40 roubles.</sub></td>
  </tr>
</table>

<sub>These screenshots are taken automatically by our check on every change (see <code>tests/smoke.mjs</code>).</sub>

## 🔁 The loop

<p align="center">
  <img src="docs/img/core-loop.svg" alt="The core loop: plan, raid, extract, process, sell, upgrade" width="85%">
</p>

## 🎮 What you can play today

Open **https://gigajan.github.io/kolektyw/**. It runs in the browser with nothing to install.

| | Already in the game |
|---|---|
| 🏚️ **Raid** | A brick boiler house with side rooms full of cable, and a yard with your car |
| 🚂 **Night raid** | A railway depot guarded by a drunk OKT watchman and his dog. He'd rather take a bribe than do paperwork |
| 🧵 **Cable** | Several cable types with different metals and weights. Cut the end to see whether it's copper, aluminium or steel |
| 🎒 **Bag & clock** | A weight limit, a wristwatch, a draining flashlight battery and nightfall |
| 🔥 **Cellar** | A barrel stove for burning cable, a stripping bench for bright copper, and a storage readout |
| 💰 **Scrapyard** | Daily prices that rise and fall, with a price board and history |

### Controls
| Key | Action |
|---|---|
| `W` `A` `S` `D` | Walk |
| `Shift` | Run (loud!) |
| Mouse | Look around (or drag, if the mouse can't be captured) |
| `E` | Pick up / use / drive home |
| `F` | Inspect a cable: cut the end and look at the core |
| `Q` | Throw a sausage to the dog (depot) |
| `Esc` | Pause |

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

**Next up:** the audit and the plan to take the game to the next level with Sonnet helper agents are in [#66](https://github.com/GIGAJAN/kolektyw/issues/66).

## 📚 Docs
| Doc | What's inside |
|---|---|
| [Game design](docs/GAME_DESIGN.md) | The full idea: loop, locations, cables, cellar stations, market, minigames |
| [Roadmap and work split](docs/ROADMAP.md) | Milestones, folder layout, who builds what |
| [How we work](docs/WORKFLOW.md) | Branches, pull requests, reviewing, prompting Claude |
| [The railway guard](docs/NPC_RAILWAY_GUARD.md) | The OKT watchman and his dog: looks, behaviour, every line he says |
| [Moodboard](docs/MOODBOARD.md) | The look, sound and feeling of the game |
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
