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

> **🛠️ The game lives in [`godot/`](godot/) (Godot 4.8).** That is the only active project. The old browser version (JS + Three.js in `src/`) is an **archive, kept for reference**. **[⬇️ Download the newest version (Windows)](https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip)**, unzip it and run `zlomiarz.exe`. The link always gives the latest build of `main`.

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

<sub>Screenshots of the archived browser version (taken by <code>tests/smoke.mjs</code>). The Godot version looks different: newer screenshots are welcome.</sub>

## 🔁 The loop

<p align="center">
  <img src="docs/img/core-loop.svg" alt="The core loop: plan, raid, extract, process, sell, upgrade" width="85%">
</p>

## 🎮 What already works (Godot version)

The game is built in **Godot 4.8** in [`godot/`](godot/). What you can play today in the [Windows download](https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip):

### 🔦 Raids
| | |
|---|---|
| 🗺️ **Map on the cellar wall** | Pick where to go. Travel takes game time; some pins open only with the right vehicle |
| 🚂 **The railway depot (night)** and **Depot 6** | Night-only places (the map won't let you go between 4:00 and 21:00). Depot 6 is the new, bigger depot: brick halls, tracks, a VL10 locomotive, sodium street lamps, a bike as the way out |
| 🏚️ **Test building** | The small first raid: cables on the walls and things on the floor |
| 🧲 **Loot** | Look at it and press `E`. Wall cables are torn off by holding `E` (noisy!). Everything weighs something, and the bag has a weight limit |
| ⏱️ **Raid timer** | A raid lasts 30 minutes of game time and ends 20 minutes before dawn. Reach your vehicle in time and you keep the whole bag; if time runs out you lose part of it |
| 💂 **The guard and his dog** (Depot 6) | The guard patrols, notices you, checks, chases and searches. If he catches you there is a cuffing scene. The dog smells and hears you, barks and sends the guard to check |
| 👁️ **Stealth** | A **noise bar** and **the drunk's eye** (how visible you are): light, lamps, your own torch, crouching and the floor under your feet all count. Hold `Q` to throw a stone and lure a guard to the noise |
| 🧗 **Movement** | Walk, sprint with stamina, crouch, slide, jump, lean round corners, climb ladders, pull yourself up onto ledges (up to 1.8 m) and **vault low walls** (but never grab a thin rail) |

### 🔥 The cellar
Barrel **stove** (burn cable to metal, but smoke raises **Heat**), **stripping bench** with a timing minigame, **bed** (sleep until a chosen hour), **radio** (news that moves prices), **stash** shelf, **phone** on the wall and the **space elevator panel**. The **world clock** runs: day and night, new prices at midnight. If Heat gets too high, the **militia raid your cellar** and take part of your stash.

### 💰 Money
The **scrapyard** with daily prices, the **pawnshop** and **Wiktor's shady garage** (pays more, sometimes short-weighs you), all reached by **phone** from the cellar. Wiktor also sells vehicles: **bicycle → Łada 2105 → UAZ van**; a bigger vehicle carries more and reaches farther places.

### 🛰️ The goal
The **space elevator** in the courtyard of your panel block: put metal and money into its stages and watch it grow.

### 👥 Play with friends (up to 3)
Pause → **Gra ze znajomymi**. One of you sets up a room, the others join by the host's address.
- **Joint raid:** everyone votes for where to go and waits for the others before leaving.
- **Shared cellar:** the host's save is everyone's cellar (money, metal, stash, elevator). A friend's own save comes back when they leave.
- **Shared loot:** a piece one of you picks up is gone for everybody; things you drop show up for the others.
- **Boost:** stand on a crouching friend's back to reach a higher ledge.

Details: [`docs/GODOT_MULTIPLAYER.md`](docs/GODOT_MULTIPLAYER.md).

### Controls (change them in Settings)
| Key | Action |
|---|---|
| `W` `A` `S` `D` | Walk |
| `Shift` | Sprint, while you have breath |
| `Space` | Jump; at a ledge or low wall: climb up / over |
| `Ctrl` (hold) / `C` (toggle) | Crouch. While sprinting: slide |
| `Alt` + direction | Lean round a corner |
| `E` | Use: doors, loot, the map, a torch on the ground. Hold it to tear a cable |
| `F` | Torch on / off |
| `G` | Put the torch down (it keeps shining) |
| `Q` (hold) | Throw a stone: hold longer to throw farther |
| `X` (hold) | Show the ways out and how far they are |
| `Tab` | Backpack |
| `Esc` | Pause menu, close any screen |

### Not built yet in Godot
Other raid places (kolkhoz, panel block, telephone exchange, radar base), lying down and crawling, fall injuries, hiding in wardrobes, electronics and chemistry benches, special orders. The order is in [`docs/GODOT_GAMEPLAY_PLAN.md`](docs/GODOT_GAMEPLAY_PLAN.md) and [`docs/PLAYTEST_PLAN.md`](docs/PLAYTEST_PLAN.md).

## 🗄️ The browser version (archive)
Before Godot, the game was written in plain JavaScript with Three.js (`index.html`, `src/`). That version is an **archive, kept for reference only**: we read it to see how a place, a guard or a price worked, and port it to Godot. Nothing new is built in it. It still runs at **https://gigajan.github.io/kolektyw/** and its full feature list is in [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md).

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
| 🔦 **Raider** | Raids, places, loot, the raid HUD, the depot, guards and stealth |
| 🔥 **Boss of the Cellar** | The cellar, its stations and screens, Heat and the militia |
| 💰 **Trader** | The scrapyard, buyers, prices, minigames and their screens |

Every issue and pull request carries the label of its area (`🔦 raider`, `🔥 cellar`, `💰 trader`), so you can see whose it is.

## 🤖 How we work

- **One issue, one branch, one pull request.** Nobody commits to `main` directly. A pull request says `Closes #<issue>` and has a "How to test" section.
- **Review by playing.** Every change to `godot/` gets an automatic check: Godot's headless tests (`godot/test/`) run, and a Windows build of that pull request appears as a download (Actions → the `godot` run → Artifacts → `zlomiarz-windows`). Download it, play it, say what felt wrong.
- **The moodboard is mandatory.** Everything you can see or hear follows [`docs/MOODBOARD.md`](docs/MOODBOARD.md).
- **Conductor and orchestra.** The main Claude session reads the issue, decides and writes a short brief; cheaper Claude workers (in `.claude/agents/`) build it and open the pull request. A person says "merge" when it is good.

The full process for people is in [`docs/WORKFLOW.md`](docs/WORKFLOW.md); the rules every Claude session follows are in [`CLAUDE.md`](CLAUDE.md). The progress log of the browser version's waves is in [#66](https://github.com/GIGAJAN/kolektyw/issues/66).

## 📚 Docs
| Doc | What's inside |
|---|---|
| [Game design](docs/GAME_DESIGN.md) | The full idea: loop, locations, cables, cellar stations, market, minigames, the elevator |
| [Godot gameplay plan](docs/GODOT_GAMEPLAY_PLAN.md) | What gets built next in Godot, stage by stage |
| [Playtest plan](docs/PLAYTEST_PLAN.md) | The current to-do order |
| [Godot porting](docs/GODOT_PORTING.md) | How `godot/` is laid out, how to run the tests, how JS is ported |
| [Multiplayer](docs/GODOT_MULTIPLAYER.md) | Rooms, the shared cellar, shared loot |
| [Roadmap](docs/ROADMAP.md) | Milestones and the three roles |
| [How we work](docs/WORKFLOW.md) | Branches, pull requests, reviewing, prompting Claude |
| [Moodboard](docs/MOODBOARD.md) | The look, sound and feeling of the game (mandatory) |
| [Balance notes](docs/BALANCE.md) | Prices, weights, why the numbers are what they are |
| [Depot 6](docs/DEPOT6_BUILD.md) · [Overhead wires](docs/TRACTION.md) | The new depot and its catenary |
| [The railway guard](docs/NPC_RAILWAY_GUARD.md) · [Railway worker](docs/NPC_RAILWAY_WORKER.md) · [NPC models](docs/NPC_MODEL_PIPELINE.md) | Characters: looks, behaviour, how their models are made |
| [Stealth eye](docs/EYE_HUD.md) · [Acoustics](docs/ACOUSTICS.md) | Visibility indicator; echo and muffling |
| [Test range](docs/TEST_RANGE.md) | Design of a debug place for testing movement, light and interaction |
| [Handover](docs/HANDOVER.md) | Bugs we already paid for ("Traps") |
| [CLAUDE.md](CLAUDE.md) | Rules that every Claude chat follows in this repo |

## 🛠️ Tech
**[Godot 4.8](https://godotengine.org/)** with GDScript only, and Godot's own physics. Tunable numbers (prices, weights, speeds) live in `godot/data/*.json`, colours only in `godot/scripts/palette.gd`. To run from source, open `godot/project.godot` in Godot 4.8. The newest Windows build of `main` is always at the [download link](https://github.com/GIGAJAN/kolektyw/releases/download/latest-build/zlomiarz-windows.zip).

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
