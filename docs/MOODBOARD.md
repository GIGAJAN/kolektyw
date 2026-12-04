# Złomiarz: Moodboard

> The look, sound and feeling we want the game to have. **This board is filled in by us, by hand.** Add whatever makes you think "yes, this is Złomiarz".
> Setting reminder (see [GAME_DESIGN.md](GAME_DESIGN.md)): a made-up post-Soviet republic, late 1990s. Abandoned factories, railway depots, military bases, brick boiler rooms, fog, a flashlight, a cellar with a stove, the scrapyard.

> 🎨 **This board is mandatory.** Every asset in the game (models, colours, lights, UI, sounds, music) follows it, whether a person or Claude builds it. Something new that isn't here? Add it in the same PR. The rule is in [CLAUDE.md](../CLAUDE.md) and [WORKFLOW.md](WORKFLOW.md).

> ✍️ Starter draft written by Claude as a conversation starter — cross out, replace and add your own. This board is ours.

---

## ✍️ How to add things

Edit this file on GitHub (pencil icon ✏️), then open a pull request like with any other change.

**Image (from a link):**
```markdown
![Short description](https://link-to-the-image.jpg)
*Photo: Author name, licence (e.g. CC BY-SA 4.0), [source](https://link-to-the-source-page)*
```

**Image (just a link, no preview):** `[Abandoned boiler room](https://link-to-the-page)`

**Colour swatch** (change both colour codes in the link):
```markdown
![#5a6b4e](https://placehold.co/60x30/5a6b4e/5a6b4e.png) `#5a6b4e` damp moss
```
It looks like this: ![#5a6b4e](https://placehold.co/60x30/5a6b4e/5a6b4e.png) `#5a6b4e` damp moss

**Music or sound:** `[Title – Artist](https://link) – why it fits, in one line`

**⚠️ Image rules**
- **Don't upload photos from stock sites** (iStock, Getty, Shutterstock…) into the repo. They are paid and licensed. A plain link to their page is fine.
- Only show images inline if they have a free licence (e.g. [Wikimedia Commons](https://commons.wikimedia.org), [Unsplash](https://unsplash.com)), and always write the **author and licence** under them.
- Your own photos and sketches are always fine.
- No real brands, logos or real country symbols in our own art. Posters and signs in the game are made up.

---

## 1. The vibe in 3–5 words

**Damp. Quiet. Rusty. Warm cellar.** (Cold outside, one warm stove inside.)

## 2. Colour palette

Taken from what the game really uses today (hex values found in `src/`).

| Swatch | Hex | Where we use it |
|---|---|---|
| ![#2b2d27](https://placehold.co/60x30/2b2d27/2b2d27.png) | `#2b2d27` | Raid fog, "dusty greenish grey, like damp concrete" (`src/main.js`) |
| ![#14160f](https://placehold.co/60x30/14160f/14160f.png) | `#14160f` | Darker fog inside the railway depot (`src/raid/depot.js`) |
| ![#16130f](https://placehold.co/60x30/16130f/16130f.png) | `#16130f` | Warm, smoky cellar fog (`src/cellar/cellarScene.js`) |
| ![#8f8d84](https://placehold.co/60x30/8f8d84/8f8d84.png) | `#8f8d84` | Concrete in the scrapyard (`src/raid/yard.js`); panel-block sides are similar (`src/cellar/room.js`) |
| ![#8a9174](https://placehold.co/60x30/8a9174/8a9174.png) | `#8a9174` | Mossy concrete in the boiler room (`src/testRoom/boiler.js`) |
| ![#8a4a35](https://placehold.co/60x30/8a4a35/8a4a35.png) | `#8a4a35` | Brick of the barrel stove (`src/cellar/barrelStove.js`) |
| ![#5a3a26](https://placehold.co/60x30/5a3a26/5a3a26.png) | `#5a3a26` | Rust, on the boiler and the wrecked car (`src/testRoom/boiler.js`, `src/raid/car.js`) |
| ![#c87533](https://placehold.co/60x30/c87533/c87533.png) | `#c87533` | Copper in every cable model (`src/raid/cableModels.js`) |
| ![#ffe3a8](https://placehold.co/60x30/ffe3a8/ffe3a8.png) | `#ffe3a8` | Flashlight beam (`src/data/guards.js`), also HUD highlights |
| ![#ffd98a](https://placehold.co/60x30/ffd98a/ffd98a.png) | `#ffd98a` | Old-bulb yellow: the beam of the starting hand torch, a cheap 1990s torch (`src/data/flashlight.js`) |
| ![#ff8a3c](https://placehold.co/60x30/ff8a3c/ff8a3c.png) | `#ff8a3c` | Cellar fire light (`src/cellar/fireplace.js`) |
| ![#e8dfc8](https://placehold.co/60x30/e8dfc8/e8dfc8.png) | `#e8dfc8` | Paper-warm UI text (`src/market/scrapyard.js`, `src/raid/depot.js`) |
| ![#9fdc7a](https://placehold.co/60x30/9fdc7a/9fdc7a.png) | `#9fdc7a` | The one "good news" green: price goes up (`src/market/priceBoard.js`) |
| ![#26221b](https://placehold.co/60x30/26221b/26221b.png) | `#26221b` | Dark panel of the 2D screens: scrapyard and upgrade catalogue (`src/market/scrapyard.js`, `src/cellar/upgradeShop.js`) |
| ![#5a4632](https://placehold.co/60x30/5a4632/5a4632.png) | `#5a4632` | Plank wood: cellar shelf, crate, radio table (`src/cellar/props.js`, `src/market/radio.js`) |
| ![#e0b25a](https://placehold.co/60x30/e0b25a/e0b25a.png) | `#e0b25a` | Brass-yellow titles and "buy / sell" buttons on the 2D screens |
| ![#5f5d56](https://placehold.co/60x30/5f5d56/5f5d56.png) | `#5f5d56` | Dark concrete: floors and ceilings of generated buildings, fence seams (`src/raid/generator/`, `src/raid/yard.js`) |
| ![#5b5443](https://placehold.co/60x30/5b5443/5b5443.png) | `#5b5443` | Packed dirt of the yards (`src/raid/yard.js`, `src/raid/generator/yard.js`) |
| ![#7a6c44](https://placehold.co/60x30/7a6c44/7a6c44.png) | `#7a6c44` | Dull straw: hay bales in the kolkhoz barn (`src/raid/generator/props.js`) |
| ![#cdb98a](https://placehold.co/60x30/cdb98a/cdb98a.png) | `#cdb98a` | Yellowed map paper: the raid map on the cellar wall and its 2D screen (`src/cellar/locationMap.js`) |
| ![#a7adaf](https://placehold.co/60x30/a7adaf/a7adaf.png) | `#a7adaf` | Aluminium: the elevator's lattice tower, the capsule hull, the radar dish (`src/cellar/elevatorSite.js`) |
| ![#0e1220](https://placehold.co/60x30/0e1220/0e1220.png) | `#0e1220` | Night sky above the courtyard and behind the credits (`src/cellar/courtyardScene.js`, `elevatorEnding.js`) |
| ![#3b3a42](https://placehold.co/60x30/3b3a42/3b3a42.png) | `#3b3a42` | Dusk horizon: the sky's grey-violet near the ground (`src/cellar/courtyardScene.js`) |
| ![#7f8a82](https://placehold.co/60x30/7f8a82/7f8a82.png) | `#7f8a82` | Grey-green bathroom tile and kitchen walls in the panel block (`src/data/generator.js`, `src/raid/generator/props.js`) |
| ![#3a3d36](https://placehold.co/60x30/3a3d36/3a3d36.png) | `#3a3d36` | Dark floors of the telephone exchange (`src/data/generator.js`) |
| ![#241d15](https://placehold.co/60x30/241d15/241d15.png) | `#241d15` | Rotten floor patches: dark, damp boards (`src/data/hazards.js`) |
| ![#2f2a21](https://placehold.co/60x30/2f2a21/2f2a21.png) | `#2f2a21` | Slightly lighter inset boxes on the dark scrapyard panel: the elevator needs and the "sell it anyway?" question (`src/market/elevatorNeeds.js`, `scrapyard.js`) |
| ![#3d5a3a](https://placehold.co/60x30/3d5a3a/3d5a3a.png) | `#3d5a3a` | Circuit-board green: the board in the electronics dismantling minigame and the little board on the electronics workbench (`src/minigames/dismantling.js`, `src/cellar/electronicsBench.js`). Darker edge `#2f4a2e`. |
| ![#3a3f43](https://placehold.co/60x30/3a3f43/3a3f43.png) | `#3a3f43` | Lighter night sky behind the generated kolkhoz and panel block, so roofs and trees show against it (`src/data/generator.js`) |
| ![#2f322d](https://placehold.co/60x30/2f322d/2f322d.png) | `#2f322d` | Fog of those buildings' yards: a little lighter than the old `#2b2d27`, so depth reads (`src/data/generator.js`) |
| ![#35302a](https://placehold.co/60x30/35302a/35302a.png) | `#35302a` | A filled square in the backpack grid (lighter `#3f382b` under the mouse, `#4a3f2c` when picked); empty squares are the inset `#2f2a21` (`src/raid/inventory.js`) |
| ![#41463a](https://placehold.co/60x30/41463a/41463a.png) | `#41463a` | The backpack's flap and front pocket, a shade darker than its guard-green canvas `#4a4f3f` (`src/raid/inventoryIcons.js`) |
| ![#d9583b](https://placehold.co/60x30/d9583b/d9583b.png) | `#d9583b` | Warning red: a full bag's bar and its strained seams, and the **red flashlight filter** (a dim red beam) (`src/raid/bag.js`, `src/data/flashlight.js`) |
| ![#c8d6e8](https://placehold.co/60x30/c8d6e8/c8d6e8.png) | `#c8d6e8` | Cold pale blue: daylight spilling down the cellar stairs, and the **cold bulb** beam (`src/cellar/cellarScene.js`, `src/data/flashlight.js`) |
| ![#191c18](https://placehold.co/60x30/191c18/191c18.png) | `#191c18` | Depot fog, a touch lighter than before (`src/raid/depot.js`) |
| ![#0b0c0a](https://placehold.co/60x30/0b0c0a/0b0c0a.png) | `#0b0c0a` | Near-black inside a hiding spot: the screen around the vent slits or the wagon door gap (`src/raid/hiding.js`) |
| ![#232a2c](https://placehold.co/60x30/232a2c/232a2c.png) | `#232a2c` | Cold sky behind the depot's fog (`src/raid/depot.js`) |
| ![#262a31](https://placehold.co/60x30/262a31/262a31.png) | `#262a31` | Courtyard dusk haze, slightly lighter (`src/cellar/courtyard.js`) |
| ![#363a46](https://placehold.co/60x30/363a46/363a46.png) | `#363a46` | Dusk sky, top: cold grey, not blue (`src/data/sky.js`) |
| ![#6a6560](https://placehold.co/60x30/6a6560/6a6560.png) | `#6a6560` | Dusk sky, horizon: a dull warm grey, never orange (`src/data/sky.js`) |
| ![#7d8a96](https://placehold.co/60x30/7d8a96/7d8a96.png) | `#7d8a96` | Day sky, top: pale cold grey-blue, nothing like a summer sky (`src/data/sky.js`) |
| ![#b4b8b4](https://placehold.co/60x30/b4b8b4/b4b8b4.png) | `#b4b8b4` | Day sky, horizon (`src/data/sky.js`) |
| ![#8c9094](https://placehold.co/60x30/8c9094/8c9094.png) | `#8c9094` | Overcast: heavy cloud flattens the sky to this grey (`src/data/sky.js`) |
| ![#a9adab](https://placehold.co/60x30/a9adab/a9adab.png) | `#a9adab` | Day cloud; rain cloud is slate `#6a6e70`; night cloud is the place's own night sky a bit lighter (`src/data/sky.js`) |
| ![#dfe3e0](https://placehold.co/60x30/dfe3e0/dfe3e0.png) | `#dfe3e0` | The moon and a faint star `#d7dde8`; the sun is only a vague pale glow `#e8e4d0` (`src/world/sky.js`) |
| ![#9aa4ab](https://placehold.co/60x30/9aa4ab/9aa4ab.png) | `#9aa4ab` | Rain streaks and snow `#d7dde8`, thin and pale (`src/world/precip.js`) |
| ![#262a31](https://placehold.co/60x30/262a31/262a31.png) | `#262a31` | OKT guard's quilted jacket |
| ![#1d2129](https://placehold.co/60x30/1d2129/1d2129.png) | `#1d2129` | railway cap crown |
| ![#6a6054](https://placehold.co/60x30/6a6054/6a6054.png) | `#6a6054` | fake fur: ushanka, jacket collar |
| ![#c9a93a](https://placehold.co/60x30/c9a93a/c9a93a.png) | `#c9a93a` | cheap yellow ОХРАНА patch, armband stripe |
| ![#85837b](https://placehold.co/60x30/85837b/85837b.png) | `#85837b` | Grey silicate brick of the guards' hut, with grey mortar `#5f5d56` (`src/raid/guardHut.js`) |
| ![#2a2926](https://placehold.co/60x30/2a2926/2a2926.png) | `#2a2926` | Tar paper (papa) on the hut roof, seams `#1e1d1b` |
| ![#4f6b4c](https://placehold.co/60x30/4f6b4c/4f6b4c.png) | `#4f6b4c` | Green oil-paint lamperia inside the hut, edged with a dark line `#2f4a2e` |
| ![#b5b1a0](https://placehold.co/60x30/b5b1a0/b5b1a0.png) | `#b5b1a0` | Dirty whitewash above the lamperia and on the hut ceiling |
| ![#5b3a30](https://placehold.co/60x30/5b3a30/5b3a30.png) | `#5b3a30` | Worn sofa fabric in the hut (sat-flat patches `#4a2f27`) |
| ![#8fa3b0](https://placehold.co/60x30/8fa3b0/8fa3b0.png) | `#8fa3b0` | Cold blue-grey glow of the old tube TV when it's on |
| ![#6e3b2c](https://placehold.co/60x30/6e3b2c/6e3b2c.png) | `#6e3b2c` | Oxide-red planks of the covered goods wagons on the depot siding, darker boards `#5c3124` / `#653627` (`src/raid/depotTrain.js`, `depotTextures.js`) |
| ![#3f5a4a](https://placehold.co/60x30/3f5a4a/3f5a4a.png) | `#3f5a4a` | Faded green hood of the old diesel shunter on the siding, eaten by rust `#5a3a26` |
| ![#b39a4a](https://placehold.co/60x30/b39a4a/b39a4a.png) | `#b39a4a` | Faded yellow: the shunter's side stripe and buffer-beam warning stripes (with black `#1e1d1b`), also one graffiti colour |
| ![#a0646a](https://placehold.co/60x30/a0646a/a0646a.png) | `#a0646a` | Faded graffiti on the wagons, with `#6a8aa0`, `#7a9a6a`, `#9a7aa0`, `#b39a4a` and paper `#e8dfc8`: old, washed-out spray, never bright (`src/raid/depotTextures.js`) |
| ![#94543c](https://placehold.co/60x30/94543c/94543c.png) | `#94543c` | Red brick of the goods-shed (пакгауз), with darker bricks `#86452f` / `#7d4230` / `#743c2b`, grey mortar `#5f5d56` and soot `#100f0c` (`src/raid/depotWarehouse.js`) |
| ![#6a675e](https://placehold.co/60x30/6a675e/6a675e.png) | `#6a675e` | Stone plinth under the goods shed, damp patches `#55534c` |
| ![#3a4448](https://placehold.co/60x30/3a4448/3a4448.png) | `#3a4448` | Dirty window glass of the goods shed; darker cab glass `#2a3236` (lorry) and `#1a1f22` (shunter) |
| ![#5e7470](https://placehold.co/60x30/5e7470/5e7470.png) | `#5e7470` | Faded blue-green paint of the dead lorry behind the shed (`src/raid/depotTruck.js`), tyres `#171514` |
| ![#9a978c](https://placehold.co/60x30/9a978c/9a978c.png) | `#9a978c` | Cigarette smoke drifting up from a guard on a smoke break (`src/raid/guardSmoke.js`) |
| ![#ffb060](https://placehold.co/60x30/ffb060/ffb060.png) | `#ffb060` | The papirosa's glowing tip when he draws on it; cools to `#4a1a10` between drags |
| ![#7a7870](https://placehold.co/60x30/7a7870/7a7870.png) | `#7a7870` | Concrete fence posts and slab edges round the goods yard; the slabs themselves are the concrete `#8f8d84`, toned down at night (`src/raid/depotFence.js`) |
| ![#2b2520](https://placehold.co/60x30/2b2520/2b2520.png) | `#2b2520` | Dark dirt in the scrap heaps, under rust `#5a3a26` (`src/raid/depotJunk.js`) |
| ![#3d4232](https://placehold.co/60x30/3d4232/3d4232.png) | `#3d4232` | Dull dark autumn grass over the depot ground, with shades `#434934` / `#383d2e`; bald patches are packed dirt `#5b5443`, the ditch banks mud `#2b2520` (`src/raid/depotGround.js`) |
| ![#5f5d56](https://placehold.co/60x30/5f5d56/5f5d56.png) | `#5f5d56` | Grey gravel along the tracks and the slab road (dark concrete colour reused); right under the tracks darker ballast `#3a3d36` |
| ![#262b22](https://placehold.co/60x30/262b22/262b22.png) | `#262b22` | Still, swampy ditch water beside the main line, with duckweed `#5a6b4e` and dry rushes `#6a6458` with brown heads `#4a3f2e` (`src/raid/depotGround.js`) |
| ![#b5b1a0](https://placehold.co/60x30/b5b1a0/b5b1a0.png) | `#b5b1a0` | Birch bark (dirty whitewash colour reused) with black marks `#1e1d1b`; the last yellowing leaves `#7a6c44` / `#8a9174` (`src/raid/depotTrees.js`) |
| ![#332c24](https://placehold.co/60x30/332c24/332c24.png) | `#332c24` | Dark furrowed bark of the black locust (robinia), its sparse dark leaves `#4a4f3f` / `#3d4232`, hanging pods `#4a3f2e` |
| ![#4a6a8a](https://placehold.co/60x30/4a6a8a/4a6a8a.png) | `#4a6a8a` | The shunting signal's dim blue lens (shunting forbidden); the moon-white lens above is aluminium `#a7adaf`, dark; the head black `#1e1d1b` with a white edge, relay cabinet `#5e6660` (`src/raid/depotSignal.js`) |
| ![#ffb86a](https://placehold.co/60x30/ffb86a/ffb86a.png) | `#ffb86a` | Weak orange-yellow sodium lamp on the goods shed; it warms up from a dull brick pink `#8a4a35` after it drops out (`src/raid/depotLamp.js`) |
| ![#8f8a78](https://placehold.co/60x30/8f8a78/8f8a78.png) | `#8f8a78` | The rotten mattress inside the goods shed: dirty cream ticking with faded blue-grey stripes `#5a6670`, brown stains `#4a3f2e`, mould `#3d4232`, yellowed stuffing `#7a6c44` (`src/raid/depotWarehouseInside.js`) |
| ![#4a3324](https://placehold.co/60x30/4a3324/4a3324.png) | `#4a3324` | Brown beer-bottle glass; also green `#3d5a3a` and clear `#8f948c` bottles, all empty |
| ![#a8a497](https://placehold.co/60x30/a8a497/a8a497.png) | `#a8a497` | Flaking lime whitewash on the goods shed's inner brick walls, with soot `#0c0b09` and damp |
| ![#41352a](https://placehold.co/60x30/41352a/41352a.png) | `#41352a` | Dark old plank wood: the heavy entrance doors, stair risers and cubicle frames of the depot office (`src/raid/depotOffice*.js`); the hut's door shade too |
| ![#4f3d2b](https://placehold.co/60x30/4f3d2b/4f3d2b.png) | `#4f3d2b` | Worn floorboards in the depot office's rooms, with boards `#5a4632` / `#54422f` and nail heads `#332c24` (`src/raid/depotOfficeParts.js`) |

## 3. Places and architecture

- Round brick railway depot, arches, tracks going nowhere. [Malaya Vishera abandoned railway depot](https://commons.wikimedia.org/wiki/File:Malaya_Vishera_abandoned_railway_depot_(28203943080).jpg), Artem Svetlov, CC BY 2.0
- Depot freight wagons (`src/raid/depotWagons.js`): closed boxcars in rust (`#5a3a26`) with darker plank ribs (`#4a3f2e`), dark steel roof, underframe, bogies and ladder (`#2b2d27`), near-black wheels (`#14160f`), a sliding-door outline, buffers. A low dark gap under them you can crawl into (after the ZNTK photos: wagons and bogies to hide behind). Lying down your arms reach forward on the ground, and the light gem says "LEŻYSZ · W CIENIU" under a wagon. No new colours.
- Boost ledge in the depot (`src/raid/depotLedge.js`): an old concrete loading ramp standing alone in the open west of the slab road near the car, 2.2 m high: red-brick plinth (`#94543c`, darker bricks `#743c2b`) under a grey concrete slab (`#8f8d84`) with a dark seam (`#5f5d56`). Too high to climb alone; a crouching friend's back gets you up to the cables on top. Friends' figures show their real pose (lying, leaning, climbing, hiding) with the same meshes and jacket colours. No new colours.
- Ladders (`src/raid/ladders.js`): the wagon end ladder in dark steel (`#2b2d27`), its rails sticking up past the roof edge as a handhold. Climbing is a soft clank of boots and hands on steel rungs (quieter than walking on gravel). Up on the roof you see over the depot, and against the cold sky (`#232a2c`) your outline is easier to spot. No new colours.
- Broken windows and low fences (`src/raid/generator/assemble.js`, `generator/yard.js`): glassless openings in the outside walls of generated buildings, with an old plank-wood frame and sill (`#5a4632`); in the yard a low, uneven plank fence (same wood, two cross rails). Climbing through or over is a quick scrape and a thump on landing. No new colours.
- Doors (`src/raid/doors.js`): plain plank doors (`#5a4632`) with a dark steel handle (`#2b2d27`) in kolkhoz and panel-block doorways; heavy guard-green steel doors (`#4a4f3f`) in the telephone exchange and the radar bunker. Some stand shut, some ajar.
- Hiding spots (`src/raid/hiding.js`): a tall steel locker with dark vent slits (`#14160f`) in offices, stores and bunkers; the flats' wooden wardrobes; the depot wagons' sliding doors left ajar. Inside, the screen goes near-black (`#0b0c0a`) except the vent slits or the door gap, with "W KRYJÓWCE" in paper text (`#e8dfc8`). New colour: `#0b0c0a` (the dark inside a hiding spot).
- Brick boiler house with two chimneys (our first raid location). [Former Karosta Boiler House](https://commons.wikimedia.org/wiki/File:Former_Karosta_Boiler_House_-_panoramio.jpg), ---=XEON=---, CC BY 3.0
- The kombinat: big brick factory behind bare trees. [St. Petersburg. The old abandoned factory 6](https://commons.wikimedia.org/wiki/File:St._Petersburg._The_old_abandoned_factory_6_(49904218327).jpg), Sergei F, CC BY 2.0
- Five-storey panel block, home, with the cellar underneath. [Khrushchyovka in Kyiv](https://commons.wikimedia.org/wiki/File:Khrushchyovka_in_Kyiv.jpg), Dio vinogradoff, CC BY-SA 4.0
- Radar base in the forest: huge steel lattice, the richest and most dangerous place. [DUGA Radar Array near Chernobyl, Ukraine 2014](https://commons.wikimedia.org/wiki/File:DUGA_Radar_Array_near_Chernobyl,_Ukraine_2014.jpg), Ingmar Runge, CC BY 3.0
- Generated buildings (`src/raid/generator/`): the kolkhoz barn is built from grey concrete, moss and brick rooms (hall with pillars, wide corridor with rusty pipes, office with desk and cabinet, storage with shelves, crates and hay bales, a basement with a bricked-up stair run, a toilet with plank-green stalls), a few rubble piles, 4 to 5 dim cold lamps and a concrete-panel fence yard with your car in front. Boxes and cylinders only; a new building every raid.
- Also: military bases, concrete fences with holes, stairwells, pipe corridors.
- Panel block (`src/raid/panelBlockLocation.js`): a stairwell with a blocked-off stair run, landings with neighbours' plank doors (brass number plate, doormat, you can't open them), flats with a kitchen (grey-green walls `#7f8a82`, fridges, a desk), rooms with old tube TVs on stands, radios on little tables and wardrobes, a tiled bathroom with a tub, and wiring ripped out of the plaster with cables hanging from the hole. Boxes and cylinders only. It is cramped like a real khrushchyovka: 3 m rooms, 2.6 m ceilings, ordinary 1.1 m doorways, and the stair run climbs along the wall. It now has a **second floor** (#149): the same flats one storey up, with their own furniture and loot. A real concrete stair run (`#8f8d84`) climbs along the stairwell wall through a hole in the slab, with a rust parapet (`#5a3a26`) round the hole upstairs; from upstairs the old blocked-off run still points to the floors above. Upstairs windows are a 2.8 m drop. No new colours.
- Telephone exchange (`src/raid/phoneExchangeLocation.js`): a lobby, long relay halls with rows of dark steel racks full of small black relay boxes, cableways with trays at head height stuffed with thin cable (copper `#c87533` and rust), cable drums on their sides, and a nearly black vault under it. Lamps are dim and the fog starts close. Rotten floor patches (`#241d15`) with two broken planks across them show where the floor will not hold.
- Generated buildings seen from the yard (`src/ui/decor/place.js`): brick facade (brick-red `#8a4a35` family with grey mortar `#5f5d56`), a low rust-sheet gable roof (`#5a3a26`) on the kolkhoz, a stencilled plate over the door and a small caged lamp beside it (warm `#ffe3a8`, light `#ffb86a`).
- Wall decoration (`src/ui/decor/`, words in `src/data/decor.js`): constructivist-style posters, bold diagonal bands and abstract gears, rays, a factory or an elevator tower, always with an invented Russian slogan and a small Polish line; torn corners and folds. Cyrillic stencil signs (ОПАСНО, НЕ ВХОДИТЬ, ЦЕХ №3, КОТЕЛЬНАЯ, ВЫХОД) on cream, moss or painted straight on the wall; rusty door numbers; a November 1997 calendar in the cellar; a faded concrete hoarding with a mural "ЗАВТРА БУДЕТ ЯСНО" in the courtyard. All made up: no real emblems, leaders or flags.
- The guards' hut (kanciapa) at the depot (`src/raid/guardHut.js`): a 5 × 6 m booth of grey silicate brick (`#85837b`) with a tar-paper mono-pitch roof (`#2a2926`), a plank door left half open, a stencilled ОХРАНА plate, one small window glowing stove-orange. Inside: green oil-paint lamperia to 1.4 m (`#4f6b4c`) under dirty whitewash (`#b5b1a0`), plank floor (`#5a4632`), a koza (small iron stove, `#2b2d27`) with its pipe through the roof and a rusty kettle on top, an old sofa (`#5b3a30`) with a moss blanket, an old wooden tube TV with rabbit ears on a stand (cold `#8fa3b0` glow when on), a plank table with the guard-green radio, a newspaper and — on vodka nights — a bottle, two glasses, bread and a pickle jar, two stools, a calendar on the wall. One warm light (the stove, `#ff8a3c`).
- The depot's administration office, the *kontora* (`src/raid/depotOffice.js` and `depotOffice*.js`, numbers in `src/data/depotOffice.js`): a typical Soviet 1960s-70s two-storey building (8 × 12 m) in the goods yard, south-east of the shed, with a guards' lane all round. Outside: grey silicate brick (`#85837b`, mortar `#5f5d56`) on a concrete plinth strip and a belt course (concrete `#7a7870` and `#8f8d84`), a flat tar-paper roof (`#2a2926`) with a low brick parapet, a TV antenna and a chimney stack, regular windows with dirty cream wooden frames (`#b5b1a0`), concrete sills and lintels, some panes gone, dirty (`#2a3236`) or boarded with planks (`#5a4632`); a concrete canopy on rusty tie rods over a heavy dark-plank double door (`#41352a`, one leaf hanging ajar) with two concrete steps, a faded tin sign «ДЕПО · КОНТОРА» (`#cdb98a` with rust blotches), a rusty drainpipe, a bench and a concrete urn, and a rusty steel fire-escape ladder (`#2b2d27`, rungs `#5a3a26`) up the east wall to the roof. The **sodium lamp** over the door is the same orange-yellow as the shed's (`#ffb86a`): a cobra head on an iron arm, a glowing bowl, a halo and soft orange pools on the wall, the canopy and the slabs. It is a fake glow (no extra real light, so the depot stays fast) that hums and now and then stutters. Inside: **green oil-paint lamperia** (`#4f6b4c`) up to about 1.4 m on every wall, a dark line (`#2f4a2e`), dirty whitewash above (`#b5b1a0`); the toilet has grey-green tile (`#7f8a82`) half-height instead; floors are boards (`#4f3d2b`), dark linoleum in the corridors (`#3a3d36`), grey concrete in the entrance hall and the toilet (`#5f5d56`). Ground floor: entrance hall with a coat hanger board, a notice board of faded invented posters and a fire extinguisher (`#94543c`); a corridor; an accounts office with desks, a typewriter, guard-green steel filing cabinets (`#4a4f3f`) and a dark steel safe (`#2b2d27`, brass dial `#b39a4a`); a canteen with a table, stools, a samovar (aluminium `#a7adaf`), an electric kettle on a hot plate, a crockery cabinet and a faded calendar; a toilet with two cubicles (one door ajar), a sink and a cracked mirror. Upper floor: a waiting hall with a worn sofa (`#5b3a30`, sat-flat patches `#4a2f27`), a low table and a little archive of steel shelves with box files; the manager's office with a large desk, a bookcase, a faded rug, a map of the railway on the wall and a pale rectangle where a picture used to hang (no portrait, no real emblem); a meeting room with a long table, chairs and a chalkboard. Everything is boxes and cylinders in flat moodboard colours; nothing is lit inside, you see it by flashlight.
- The depot siding and goods shed (`src/raid/depotWarehouse.js`, `depotTrain.js`, `depotTruck.js`), about 50 m from the hut: a dead-end siding on weedy ballast with a buffer stop; an old Soviet diesel shunter (in the spirit of the TGM23 — three axles with coupling rods, a long low hood with a cab at one end, no badge, only a made-up number "0417") in faded green `#3f5a4a` with a yellow stripe; two covered goods wagons in oxide red `#6e3b2c` covered in faded graffiti, all three coupled up buffer to buffer (locked couplers, brake hoses joined) (made-up words: ZŁOM, ДЕПО, ТУПИК, SZARIK…). Behind them a late-19th-century Russian red-brick goods shed (пакгауз, dated 1899): arched windows with iron frames and some panes smashed or boarded, brick pilasters, a stepped cornice, a gabled roof of rusty corrugated iron with holes, a stone plinth, a wooden loading platform with a canopy along the tracks. The walls are blackened with soot above every window and under the eaves, with rust and water streaks, damp and moss low down, a ghost of an old painted sign. Behind the shed a dead ZIL-130-style lorry (no badge) in faded `#5e7470`, flat tyres, a cracked windscreen, a side board hanging open, weeds through the wheels. The guards patrol round all of it. A weak sodium lamp (cobra head on a bent pipe) on the north gable throws an orange pool on the end of the road; it hums, stutters and now and then goes out and slowly warms back up.
- Inside the goods shed (`src/raid/depotWarehouseInside.js`): you get in by the back door, which hangs ajar. Brick walls under flaking lime whitewash (`#a8a497`), soot and damp, a few old scratched words (ЦОЙ ЖИВ, ДМБ-89); a cracked concrete floor under dirt and pigeon droppings; wooden king-post trusses, one tie beam rotted through and hanging; moonlight through the holes in the roof and the broken panes. In one corner someone has been sleeping: a rotten striped mattress with a filthy blanket, empty bottles (green, brown, clear) round it, a burnt-out fire drum with ash. Stacks of Soviet freight crates (faded green paint or bare planks, stencilled НЕ КАНТОВАТЬ, ВЕРХ, БРУТТО 46 КГ, ГОСТ numbers, up arrows), one fallen off; an oil drum, a heap of scrap.
- How the siding joins the main line (`src/raid/depotTrack.js`): the main line runs straight through the depot on Russian gauge; far up north a real 1:9 turnout (стрелочный перевод) sends the siding off, and long gentle curves (radius 100 m, nothing sharper, a short straight between them) bring it 16.5 m over to the goods shed, so a real shunter could run it. The map reaches 100 m north to fit it. All the parts are there: switch blades with tie bars, the cast V of the frog, check rails, long shared sleepers, a hand lever with a black ball counterweight and a pale band (`#1e1d1b` / `#e8dfc8`), and a dead switch lamp on a post with milk-white and blue-grey lenses.
- The goods yard's fence (`src/raid/depotFence.js`): the standard Soviet concrete panel fence, 4 × 2.5 m slabs with the raised diamond relief between square posts (`#7a7870`), rain streaks, rust spots, moss and damp at the foot (`#8a9174`, `#4a4f3f`). Neglected: a slab broken through (a jagged hole with rusty rebar you can squeeze through), one lying flat in the weeds, one gone (a heap of rubble), some leaning, small holes here and there. Two gateways with rusty steel gate leaves (`#5a3a26`, bars `#2b2d27`) standing open: a wide one for the two tracks (the siding and the storage track), one for the road. The yard is big now (about 50 × 66 m), with breaches on the west, south and east sides.
- The slab road (`src/raid/depotRoad.js`): from where you park, to the yard gate (exactly as wide as the road), where it turns into the yard's plaza: ONE row of heavy slabs laid crosswise, 3 m across and 1.5 m along the road, following a gentle curve; on the bend they fan out with wedges of earth between them and never ride up on each other. Degraded: dirty grey concrete with tyre grime, the aggregate showing, corners and edges broken off, cracks, oil stains (some fresh and black), the two square lifting pockets on each slab with a rusty rebar loop and rust bleeding out of them, moss and weeds along the edges, one slab broken in two, one gone with a black puddle (`#14160f`). Reference: the classic Soviet country slab road.
- The ground round the depot (`src/raid/depotGround.js`): dull dark autumn grass (`#3d4232`) with bald dirt patches, grey gravel along the tracks and the road, dark ballast under the tracks. Inside the goods yard the ground is a plaza of big cracked concrete slabs (3 × 6 m, laid like brickwork, with the road's tyre grime and lifting pockets), exactly as high as the road's top so there is no step between them, worn away to trodden earth along the guard's beat, round the doors, the gate and the coal heap (`src/raid/depotYardFloor.js`). By the guards' hut a path of trodden bare earth (`#5b5443` / `#4a3f2e`, ragged edge fading into the grass, `src/raid/depotPaths.js`) runs from the door over the plank bridge to the main line.
- The drainage ditch along the main line: a shallow muddy channel full of still, swampy brown-green water with duckweed and dry rushes; two plank bridges where the paths cross it. You can wade through it: knee-deep at most, it slows you down (and the water tints the screen only if your eyes go under, `src/raid/water.js`).
- The storage track and the coal (`src/raid/depotStorage.js`, `depotCoal.js`): a second, dead-end siding (tor odstawczy) leaves the first one a little after the main-line turnout (the same 1:9 turnout, hand lever and curves of 100 m radius) and runs 4.5 m west of it into the goods yard, ending at a buffer stop. Two old open coal wagons (gondolas, rusty plank-brown `#5a3a26` with steel ribs `#4a3f2e`, black wheels, coal heaped over the rim) stand coupled on it. Beside it, at its end, a big irregular heap of coal: lumpy low-poly mounds in coal blacks (`#14160f`, `#1e1d1b`, `#2b2d27`, a few lighter `#2b2d27` faces), lumps rolled off round the foot, a shovel (`#4a3f2e` handle, rusty blade) stuck in it. You can hide behind it. No new colours.
- The water tower (wieża ciśnień, `src/raid/depotWaterTower.js`), north-east of the yard, outside the fence: an eight-sided red-brick shaft (the shed's brick `#94543c`, sooty, damp at the foot, stone plinth `#7a7870`, arched slit windows, some boarded up) under a wider riveted iron tank (rusty `#5a3a26`, steel hoops `#2b2d27`) with a plank gallery and a dark conical roof, a rust-eaten riser pipe and a dead water crane arm. A doorway with a rotten plank door hanging open leads in: inside it is dark, a concrete floor, pipes, bottles and an old rusty boiler you can hide behind (hiding spot, same near-black screen as the wagons). No new colours.
- Groves (`src/raid/depotTrees.js`): self-sown scrub of the kind that takes over railway land, round the tracks and the yard: mostly birches (thin white trunks with black marks, a few yellow leaves left) and black locust / robinia (dark, crooked, furrowed, sparse dark leaves, hanging pods), with low shrubs under them. Late autumn, mostly bare.
- The shunting signal (`src/raid/depotSignal.js`): a Soviet mast-type shunting signal (маневровый светофор) on the siding before the turnout: a tall grey mast with a ladder and a small railing, a black two-lens head with a white edge and long visors, a dim blue lens lit (no shunting), a number plate «М2», a concrete foot and a grey relay cabinet.
- The dog kennel (`src/raid/dogKennel.js`): a plank box (`#5a4632` / `#4a3f2e`) with a tar-paper gable roof, an arched hole, an old quilted jacket for bedding, a dented bowl and a real iron chain (about forty oval links, every other one on edge, ballast-grey `#3a3d36`) from a ring on a stake, hanging and then lying in a lazy curve on the ground to the doorway, round the corner from the hut door. Some nights there is no dog at all.
- Junk in the yard (`src/raid/depotJunk.js`): 200-litre oil drums standing and lying, dented, in faded guard green, blue-green, dark and rust (`#4a4f3f`, `#5e7470`, `#2b2d27`, `#5a3a26`) with black oil stains; plank crates (`#4a3f2e`, `#5a4632`), stacked, one burst open with straw (`#7a6c44`); low heaps of scrap on dark dirt (`#2b2520`): bent pipes, corrugated sheet, beam ends, a wheel rim, a radiator; a broken bicycle lying by the fence: rusty frame, front wheel bent, no saddle, chain hanging. No brands.
- Radar base (`src/raid/radarBaseLocation.js`, `generator/radarYard.js`): a grey concrete bunker (`#8f8d84`, dark floors `#3a3d36`) with a control room (steel consoles with dark screens and one dim green lamp `#3d5a3a`) and racks of military boards, inside a fenced compound: concrete panels with a rust top bar (`#5a3a26`) and a padlocked gate, a gap far away, bare trees outside, a tall four-legged aluminium lattice antenna (`#a7adaf`) lost in the fog. In the field in front of the bunker lie small half-buried mines: dark steel discs (`#2b2d27`) with a rust ring and a dull brass pin (`#e0b25a`) that glints in the flashlight. One hot room (darker floor `#2b2d27`) with a dosimeter. Soldiers are the thin guard model in the same coat (`#4a4f3f`), silent except for boots. No new colours.

## 4. Light and weather

- Fog that eats everything past ten metres.
- A single flashlight cone; the guard's wide, swaying beam.
- The starting torch is a cheap 1990s one: warm yellowish (`#ffd98a`), an uneven beam from a small generated picture (`src/raid/flashlightCookie.js`): a bright hotspot off to one side, a darker ring, a dim soft fringe, faint reflector rings. The headlamp and the cold bulb give a clean even beam. The light comes from the torch in your hand and walls block it. Switched off, the torch is put away; in the cellar and the courtyard you carry none.
- The guard's visible beam is a soft cone, brightest at the lens and fading with distance, with a bright core and no hard edge, in flashlight cream `#ffe3a8`: its brightness is cut into a few dithered steps (PS1) with slow drifting dust, dimmed by fog like everything else. Where it lands on a wall or the ground it leaves a small dithered patch of light (`src/raid/torchBeam.js`).
- Light never goes through walls: brick, concrete, planks and wagons throw shadows (torches, the flashlight, the stove, the moon, lamps); light gets in only through holes, open doors and broken windows, and the guard's visible beam stops where it hits something.
- One weak orange sodium lamp (`#ffb86a`) on the depot's goods shed, humming and flickering, dropping out and warming up again from pink. A second one hangs over the door of the administration office: a fake glow (bowl, halo, additive pools on the wall, canopy and ground), because every extra real light slows the whole depot; it stutters now and then but never drops out.
- Daylight in thin stripes through broken windows and half-open doors.
- Guards switch their torches off when they rest (sitting, asleep, drinking, a smoke break): then the only light on them is the ember of a papirosa.
- The orange glow of the cellar stove, the only warm light in the game.
- Late autumn and winter: wet concrete, grey sky, breath in the air.
- The sky follows the world clock and the weather (`src/world/sky.js`, `precip.js`, numbers in `src/data/sky.js`): a low-poly dome in hard colour steps, cold and grey from night through a dull dusk to a pale day, never a saturated blue. At night a place's own night colour is the sky, with stars (hidden by cloud) and the moon as a disc in its real phase, dim behind cloud. By day only a vague sun glow. Clouds are a few dithered bands that drift with the wind; overcast flattens the sky to grey. Fog gets thicker with the weather's fog and drifts towards the horizon colour by day. Rain is thin pale streaks (snow below 1 °C: slow flakes) round the camera, with a very quiet hush of rain outdoors. The cellar windows show the same sky; the sun and its beams die at night and a little moonlight comes in instead. Rain covers your noise a bit; a bright moon on a clear night makes you a bit easier to see. The radio reads tomorrow's forecast and the moon's phase as text, never as words you can understand.
- Flickering fluorescent tubes in the depot office.
- The PS1 look (Settings: "Styl retro (PS1)", on by default; `src/ui/retroPass.js`): the 3D picture is drawn at about 60% of the window height (clamped to 420–720 px tall, so it reads on laptops and big monitors alike) and blown up with hard pixels, with a light ordered dither and slightly fewer colours. The "Ostrość retro" slider in Settings makes the pixels chunkier or sharper (60–160%). Poster and sign textures use mipmaps and anisotropic filtering so text stays readable at a slant. Menus and the HUD stay crisp. Lighter night skies behind darker fog make far silhouettes (roofs, bare trees) readable.

## 5. Objects and scrap

- Cables: copper, aluminium, lead-sheathed, catenary wire (the core of the game).
- Wrecked Soviet electronics, gold pins, palladium capacitors. [Duga radar system: wreckage of electronic devices](https://commons.wikimedia.org/wiki/File:Duga_radar_system-_wreckage_of_electronic_devices_(37885983754).jpg), Jorge Franganillo, CC BY 2.0
- Barrel stove, kettle, a tin mug, a lamp on a wire.
- Upgrades you can see: the barrel stove gets bricked in with a brick chimney (`#8a4a35`, soot `#2b2725`); a hand cable stripper with brick-red handles lies on the bench next to the knife. Wooden notice board with pinned paper on the cellar wall = the upgrade catalogue.
- The raid map: a yellowed paper sheet (`#cdb98a`) pinned to the cellar's front wall with rust-brick pins (`#8a4a35`) and cream string (`#e8dfc8`). Opened with E it becomes a hand-drawn region map: a moss-green river (`#8a9174`), a dashed ink railway line, dark-green forest blobs (`#4a4f3f`), ink labels (`#26221b`); locked places get a dark pin and a 🔒.
- The old bicycle: thin rust-brown tubes (`#5a3a26`) and dark steel wheels (`#2b2d27`) leaning against the cellar's front wall, with a rear rack. You keep it even after buying a Lada or a UAZ. The garage list on the map screen uses the usual panel (`#26221b`) with brass buy buttons (`#e0b25a`).
- Old radio, tape recorder, a clock that stopped. The cellar radio (`src/market/radio.js`): a small guard-coat-green receiver (`#4a4f3f`) with a cream dial (`#e8dfc8`, glows `#ffe3a8` when on), rust needle (`#8a4a35`) and dark cloth speaker (`#2b2d27`), on a little plank table (wood `#5a4632`) against the back wall.
- The cellar landline phone (`src/cellar/phone.js`): an old Soviet desk phone on a small plank wall shelf (`#5a4632`) on the right wall by the main door, at eye level: dark bakelite body (`#2b2d27`), cream rotary dial (`#e8dfc8`), heavy handset with a curly cord, a brass plate (`#e0b25a`). Its menu is the usual dark panel (`#26221b`) with brass buttons. Sound: dial ticks and a low warbling ring. No new colours.
- The cellar bed (`src/cellar/bed.js`, back wall left of centre): a thin, stained old mattress (`#cdb98a`, stains `#5a4632`) on two plank pallets (`#5a4632`), a rough guard-green blanket (`#4a4f3f`) and a flat cream pillow (`#e8dfc8`). F opens the usual dark "ŚPIJ" panel (`#26221b`, brass buttons); sleeping fades to black with a short cream note. No new colours.
- The cellar stash (`src/cellar/stash.js`, right wall between the door and the chemistry table): a battered old wardrobe in plank brown (`#5a4632`) with darker door panels and cornice (`#3e3022`), two dull brass handles (`#e0b25a`) and a strip of cream paper tape (`#cdb98a`). F opens a read-only overview in the usual dark panel (`#26221b`, brass title `#e0b25a`, cream text `#e8dfc8`): money, items with weights, metal in kg. No new colours.
- The cellar wall calendar (`src/ui/decor/textures.js`): a Soviet tear-off calendar showing the current game date: brick-red month band (`#8a4a35`) with the month and year in cream, a huge ink-dark day number (`#2b2d27`, brick red on Sundays), the weekday under it, a torn bottom edge. Redrawn when the day changes. No new colours.
- The lawn outside the cellar windows (`src/cellar/room.js`): late-autumn, dull dark olive (`#3d4232`, same as the depot grass) with muted brownish-olive blades; never bright green.
- Valuables (`src/data/items.js`): a made-up labour medal (red ribbon, brass disc, no real state symbols), a wristwatch, a handful of old coins, silver teaspoons. Small, dull metal, worth more than their weight.
- The pawnshop (lombard) and the shady garage (`src/market/lombard.js`, `garage.js`): same dark 2D panel as the scrapyard (`#26221b`, brass title `#e0b25a`, cream text `#e8dfc8`); "hot goods" are tagged in warm red `#ff8a6a`, a rip-off message too. Dry-humoured owners (Pan Zdzisław, Wiktor); no new colours.
- Wheelbarrow, rusty car, handcart, railway sleepers.
- Wrenches, bolt cutters, a bag that is always too small.
- Minigame screens (e.g. cable stripping): a dark panel `#2b2d27` over a dimmed game, monospace cream text `#e8dfc8`, copper `#c87533` for the core, green `#9fdc7a` for "good", rust `#8a4a35` for mistakes. No new colours.
- Fuse box (`src/raid/generator/props.js`): a dull steel cabinet on a wall with a rust-brick lever (`#8a4a35`) and a small red lamp (same brick red) that goes dark when you cut the power. Live cables look like any other cable; you only hear and see the danger: a faint hum and a tiny spark in flashlight yellow (`#ffe3a8`).
- The precious metals section of the scrapyard (`src/market/preciousPanel.js`, `priceBoard.js`): same dark panel (`#26221b`), brass title `#e0b25a`, cream text `#e8dfc8`. Everything in grams, a second small price table "metale szlachetne" (rub./g). Dry radio jokes for gold and palladium news. No new colours.
- Scrapyard orders and elevator needs (`src/market/ordersPanel.js`, `elevatorNeeds.js`): the owner's requests are written like a handwritten note with a dry joke ("don't ask what for"); the elevator needs sit in a small inset box with a 🛰 mark, brass title, green when you already have enough. Same dark panel, no new look.
- The electronics workbench (`src/cellar/electronicsBench.js`, left wall): a plank desk (`#5a4632`) with a small green board (`#3d5a3a`), a soldering iron in guard-coat green, three tin sorting cups (brass, grey, dark) and a clamp magnifier lamp with a warm `#ffe3a8` light. The dismantling minigame (`src/minigames/dismantling.js`) is the usual dark panel (`#2b2d27`) over a dimmed game: green board, copper traces `#c87533`, grey solder `#8f8d84`; parts are told apart by shape and colour: brass pins (gold), cream ceramic capacitor (palladium), grey relay contact (silver), moss-grey comb (aluminium heatsink), dark blob with rust edge (plastic). Warnings use the light red `#ff8a6a`. No new colours besides the board green.
- Locked gates (`src/raid/gates.js`): a rusty steel grate (`#5a3a26`) with a small brass padlock (`#e0b25a`) across a doorway; the prompt "Zamknięte — potrzebne nożyce do prętów" uses the usual cream prompt text. The tools (bolt cutters, angle grinder, insulated gloves, voltage tester) are only listed as rows in the dark upgrade catalogue (`#26221b`, brass title `#e0b25a`, green "Masz" `#9fdc7a`); no tool models yet. No new colours.
- Electronics lying on the floor (`src/raid/electronicsModels.js`): a tube TV with a plank-brown case (`#5a4632`) and a dark glass screen (`#14160f`); a small radio with a cream dial (`#e8dfc8`); circuit boards in board green (`#3d5a3a`, military `#2f4a2e` with a brass connector `#e0b25a`); a dull cream fridge (`#cdb98a`) lying on its back with a rusty compressor (`#5a3a26`); a small dark relay block with silver contacts (`#a7adaf`). Heavy things are big and low, small ones tiny. No new colours.
- Level-3 stations (`src/cellar/upgradeVisuals.js`, `generator.js`, `smeltStation.js`): the brick stove gets steel straps, rivets, a dark steel hood and a copper induction coil round the chimney foot, with a thick black cable down to the floor; beside it an iron stand with a brick-lined crucible whose molten copper glows `#ff8a3c` while melting and a tray of copper ingots (`#c87533`). The stripping bench gets a guard-green motor box (`#4a4f3f`) with two steel rollers and a brick-red start lever. The electronics bench gets a solder-wire coil and flux tin (level 2) and a guard-green hot-air station with a warm `#ffe3a8` display (level 3). The generator stands in the back-right corner: petrol is a small steel tube frame with a rust-red fuel can, diesel a heavy guard-green block with a stack; a dark sight tube with a brass column shows the fuel and a small lamp is green with fuel, brick-red when empty. No new colours.
- The chemical lab (`src/cellar/chemLab.js`, front wall by the right corner): a plank desk (`#5a4632`) with three plastic tubs, one per bath (moss `#8a9174`, brass `#e0b25a`, dark `#2b2d27`), a grey jug; level 2 adds pale glass flasks and a beaker with moss-green liquid and a burner stand; level 3 adds a guard-green fume hood with a half-open glass front, an extractor fan with a duct, a warm `#ffe3a8` lamp inside and a black cable down to the floor. The minigame (`src/minigames/chemLab.js`) is the usual dark panel (`#2b2d27`): cream text, brass title and buttons, bath buttons in moss / brass / rust (`#8a4a35`), a small beaker with bubbles and a copper thermometer, green for a clean yield, light red `#ff8a6a` for lost metal and fumes. The recipe notebook is a cream paper box (`#e8dfc8`) with ink-dark text (`#26221b`). Recipes are abstract ("Kąpiel A/B/C"), no real chemistry instructions. No new colours.
- The backpack screen on a raid (`src/raid/inventory.js`, I or Tab): the usual dark panel (`#26221b`, plank border `#5a4632`, brass title `#e0b25a`). On the left a flat drawing of an army-surplus canvas rucksack in guard green (`#4a4f3f`) with leather straps (`#5a4632`), brass buckles and a stitched front pocket; it gets fatter as it fills, the last things you picked peek out under the flap, and the seams show a dashed red strain line when it's nearly full. On the right a grid where bigger things take more squares, each drawn as a small flat picture in the same colours as its 3D model (copper `#c87533` ends, board green `#3d5a3a`, brass valuables). Tools sit in four equipment squares, dimmed until you own them.
- Flashlight gear (`src/data/flashlight.js`, cellar shop → LATARKA): the **headlamp** shines from your forehead and leaves both hands empty; the **red filter** turns the beam dim brick-red (`#d9583b`), the **cold bulb** pale blue-white (`#c8d6e8`); the ordinary bulb stays warm (`#fff2d6`). Each bulb shows as a coloured dot next to its name. Only these three: no bright greens or purples (see What we avoid).
- Your own body in first person (`src/raid/playerBody.js`): plain boxes like the guards: an army-surplus jacket in guard-coat green (`#4a4f3f`), dark trousers and gloves (`#2b2d27`), black boots (`#14160f`), and the flashlight in your right glove with a cream lens (`#ffe3a8`). Switch it off and it disappears into your pocket (the hand hangs free); at home, in the cellar and the courtyard, there is none. The beam comes out of that lens. No head: your eyes are where it would be. No new colours.
- Stamina (`src/raid/playerControls.js`): a thin bar just above the light gem, shown only while it isn't full, in the same colours as the bag bar: dull green `#9fbf6a`, amber `#e0a03a` when you're out of breath, warning red `#d9583b` when you've run dry. Out of breath you hear yourself panting (a short, higher take on the guard's wheeze). No new colours.
- Sneaking (`src/raid/stealth.js`): a small **light gem** at the bottom centre of the raid screen, a diamond that glows from dark concrete `#2b2d27` in the dark to flashlight cream `#ffe3a8` when you're lit, with a plank-brown edge (`#5a4632`) and the word "KUCASZ" under it while you crouch. Over a guard's or soldier's head a **? / !** mark in paper text (`#e8dfc8`) that fills with fire orange (`#ff8a3c`) as he grows sure it's you. Crouched steps are soft, and landing a jump is a heavy thump on concrete or gravel. No new colours. Floor patches in generated buildings (`src/raid/generator/floorPatches.js`): broken glass is a scatter of thin flat shards in aluminium `#a7adaf` and cold blue `#c8d6e8` under office, lobby and control-room windows; puddles are flat black water ovals (`#14160f`) that catch the flashlight, in basements and the exchange vault. Leaning round a corner (hold Q/E) tilts your own body. No new colours.
- Guard speech bubbles (`src/raid/guardBubble.js`): a dark panel bubble (`#26221b`, plank edge `#5a4632`) with a little tail, floating above his cap for about three seconds. His Russian line in paper text (`#e8dfc8`), the Polish one small and grey (`#8e8a7c`) underneath. Shouts (approach, letting the dog go, the chase) get a fire-orange edge and text (`#ff8a3c`). It faces you, shrinks with distance and hides behind walls; past 22 m you only hear him.
- Friends in multiplayer (`src/net/avatars.js`): a plain box figure like the guards, dark trousers (`#2b2d27`), a cap, skin `#8d7059`, a flashlight with a lit glass (`#ffe3a8`) held forward, and a jacket in their room colour: plank brown `#5a4632` (host), board green `#3d5a3a`, brick red `#8a4a35`. Their name floats above the head in bold monospace, in brass `#e0b25a`, green `#9fdc7a` or fire orange `#ff8a3c` to match. The room badge at the top of the view is the usual dark panel with paper text. No new colours.
- The Heat meter (`src/cellar/heat.js`, cellar HUD bottom-left): a thin bar on the dark panel colour (`#26221b`, border plank `#5a4632`) with paper-warm text (`#e8dfc8`). The bar colour says how bad it is using palette colours only: good-news green `#9fdc7a`, brass `#e0b25a`, fire orange `#ff8a3c`, warning red `#ff8a6a`.
- The militia (`src/cellar/policeRaid.js`): three faceless grey figures (`#8f8d84` heads, guard-coat `#4a4f3f`, dark `#2b2d27` trousers and caps) with warm flashlight beams (`#ffe3a8`) sweeping the cellar, and a few splintered planks (`#5a4632`) where the door was. Boxes and cylinders only, no weapons and no violence. The summary is the usual dark panel (`#26221b`, border `#5a4632`) with brass title `#e0b25a`, taken goods in warning red `#ff8a6a`, and what survived in good-news green `#9fdc7a`.

## 6. Music and sounds

### Music

- **Raid:** almost none. Dark ambient drones, low and slow, with long silences.
- **Cellar:** warm, tiny. A far-off accordion or a guitar, a radio tuned between stations.
- **Scrapyard:** a bit of dry humour. A tired brass-band tune, played too slowly.
- **Danger:** not a battle theme. A rising hum and a heartbeat.
- We only link music once we have checked its licence. Until then, genres and moods only.

### Ambient sounds

- Echoes are real, measured from the space you stand in (`src/audio/acoustics/`, `docs/ACOUSTICS.md`): an empty warehouse rings for seconds, a stairwell rings a bit, furnished flats are dead, fields and yards are dry with at most one faint slap-back off a far wall or treeline. Sounds behind a wall are dull and quieter, never silent. Music and menu clicks stay dry.
- Dripping water, steps in puddles
- Distant trains and a horn that never gets closer (trains never come into the yard)
- Stove crackle, kettle starting to sing
- Keys jingling (the guard), a dog panting, a growl behind a fence
- Fluorescent hum, a tube clicking on
- Radio static, a half-heard voice in Russian (the cellar radio: tuning sweep, a warbly four-note shortwave chime, then a murmuring announcer that is never intelligible, over low static)
- Wind in broken windows, a loose metal sheet banging
- Copper cable dropped on concrete: a clean, bright "tink"
- Doors (`raidSounds.js` doorCreak / doorShut): a dry hinge squeal rising as it opens (steel doors: a lower groan), a dull thud and latch click when shut (steel: a ringing clang). Opened crouched it's a slow, faint creak.
- Raid footsteps: dull concrete and rubble in the boiler house, crunching railway ballast in the depot. Running is louder (it is also the noise mechanic).
- Footsteps by floor (`src/raid/sounds/raidSounds.js`, `data/stealth.js` SURFACES): a hollow ring on steel grating (exchange cableways, bunker corridors), a sharp crunch and tinkle on broken glass, a wet slap in puddles, a dull creaky knock on the wooden floors of the panel-block flats, a soft muffled pat on packed dirt (kolkhoz barn, yards) and a whispery hiss on sand. Wading (the depot ditch) is a dull slosh with a muffled thud and a small gurgle, softer in shallow water, with one small splash going in and a smaller one coming out; no bright spray (`'water'` floor, `stepWater` / `splashIn` / `splashOut`). A long fall lands as a heavier thump the higher it was. Never cartoonish.
- The guard's limp: a long step, a short one, keys jingling with each. His muttering is a low murmur, never clear words; a yell when he spots you; wheezing when the chase tires him.
- The dog: panting on the lead, a thin whine when it smells you, hard barks when it is let off, a wet crunch over a sausage. A guard without a dog is silent on that side.
- Raid ambience rule (#189): no constant wind loop (it sounded like waves on a beach). Each place has a *very* quiet, dark, low room tone (inside a hush with a faint mains hum, outside a thin low air) plus rare far-off events from real 3D spots, so the echo and the walls act on them. Steps, guards, dogs and doors must always stay easy to hear. Gusts come and go (a few seconds, then long calm), never swell rhythmically. Late-1990s post-Soviet night: nothing modern.
- Depot night (`src/raid/sounds/trains.js`): a slow freight train rolls along a far line for 20 to 60 s (a rumble, wheel clacks over the rail joints, sometimes a toot; now and then a faster one), couplings banging down a string of shunted wagons, a far horn, the low hum of the overhead wire (louder under it), another dog barking miles off.
- Panel block: a TV or two people muffled through a wall (a murmur, never words), water pipes knocking, a lift motor whirring in the shaft, someone's slow steps on the stairs above, a car passing outside.
- Telephone exchange: relays clicking in bursts, a tired fluorescent tube buzzing, drips, a rat scuttling along a cable tray.
- Kolkhoz barn: creaking beams, gusts through the gaps in the planks, a crow, a dog far off. Radar base: wind over the open field in gusts, a far diesel generator thumping, a soldiers' radio crackling (murmur, never words), an antenna cable pinging in the wind.
- Boiler house: one slow drip, a broken pane whistling only in a gust, a distant metal groan.
- Small actions: the rustle and "tink" of picking up a cable, the snip of cutting its end, a dull thud when the bag is full, the car door and a tired engine starting on the way home. The flashlight switch (L): a dry plastic click.
- Cellar only: a faint 50 Hz mains hum, and now and then the panel block upstairs through the ceiling: a door slam, footsteps on the stairs, a muffled TV or an argument (a murmur, never words). The stove gets a deeper, softer roar once it is brick.
- Pawnshop and garage (`src/market/buyerSounds.js`): a bright door bell when you walk in, a few coins on the counter for a sale, a low rough grumble when the garage scales cheat you.
- Cellar stations: a dull metal clank of the stove hatch, a knife scraping along cable, paper rustle for the catalogue, a low clunk and a few coins for a purchase, a dull thud for "not enough money"
- Live wires: a faint 100 Hz mains buzz you only hear up close, a dry little crackle when a spark jumps, a hard crackle and a thump when you get shocked; the fuse box is a heavy metal clunk with the hum running down after it.
- Panel block raid: a shout from behind a door ("Kto tam łazi?! Cicho!", text only, no real voice yet) when you run or cut cable near a flat; the noise meter uses the depot's bar and colours.
- Telephone exchange: a low creak of the boards when you get close to a rotten patch, a deeper one when it gives way.
- Scrapyard orders (`src/market/orderSounds.js`): accepting is a rubber stamp thumped on paper, delivering a cash-register ding with a few coins, a missed deadline a low thud like a heavy door in the next room. All quiet.
- Electronics dismantling (`src/minigames/dismantlingSounds.js`): a rusty screw squeak, a thin solder hiss while the iron heats, a dry crackle of a burning board, and a small dull clink for a part dropping into a tin bin. All quiet and short.
- Angle grinder (`src/raid/sounds/raidSounds.js`, 'grind'): a short rasping whine with a sputter, loud on purpose; bolt cutters reuse the cable snip.
- Radar base (`src/raid/sounds/raidSounds.js`, `hazards/`): boots on concrete from the patrolling soldiers (so you can hear them coming), a mine going off is one flat crack, a deep thump and a rumble with a white flash (short, no gore), the dosimeter is random dry clicks that get faster near and inside the hot room (the dose bar uses the noise meter's look, green turning rust-red `#c0603f`).
- Generator and furnace (`src/cellar/sounds.js`, `cellarAudio.js`): the petrol generator is a light, quick put-put, the diesel a slow heavy chug, both quiet when idling and swelling for a few seconds when a machine draws power; the smelting furnace roars deeper than the brick stove, with a low blower rumble underneath.
- Chemical lab (`src/minigames/chemLabSounds.js`): bubbling in a plastic tub (little rising bloops), a soft glass clink for a clean yield, a long dull hiss when fumes escape. All quiet.
- The guards' hut (`src/raid/sounds/hutSounds.js`): the koza crackling (always lit), a radio playing a far-off made-up accordion tune under static while someone is inside, snoring when one is asleep, and on vodka nights the TV murmuring to nobody, glasses clinking and a swallow at every glass. Heard from a few metres outside the door.
- Smoke break: a match struck (dry scratch, a flare, then a long tired exhale) when a guard lights up (`src/raid/sounds/raidSounds.js`, 'match').
- Militia raid (`src/cellar/policeRaid.js`): three dull knuckle knocks on wood, a heavy low thud and splintering when the door goes, boots on concrete, and a muffled radio murmur nobody can understand. No shouting voices, only the caption text.

## 7. Inspirations (games, films, photos)

Only as a reference for the **mood**. We don't copy their characters, art, music or levels.

- ***Escape from Tarkov*:** the "is it worth staying longer?" tension of carrying loot out.
- ***Lethal Company*:** scrap hunting in a dark place against a money target.
- ***Thief*:** stealth through light and sound. Listen first, move second.
- ***S.T.A.L.K.E.R.*:** post-Soviet ruins, quiet and heavy, with small human stories.
- **Tarkovsky's *Stalker* (1979):** slow, wet, green-grey; a place that feels alive without anything happening.
- ***Papers, Please*:** Eastern Bloc bleakness with a dry sense of humour, and money that never quite stretches.
- ***Hardspace: Shipbreaker*:** the joy of knowing which material is worth what.
- **PS1 horror look:** low polygons, fog, a few colours, a flashlight doing all the work.

### 📷 Our own photos (private)

Our own reference photos live in a **private** repo that only the co-authors can open: **[Maciej1919/kolektyw-moodboard](https://github.com/Maciej1919/kolektyw-moodboard)** (others get a 404). Nothing from there is copied into this public repo; we only write down here what we take from it.

- **ZNTK Poznań** (railway rolling stock repair works): long repair halls with sawtooth skylights and rusty ducts, wagons and rows of wheel bogies to hide behind; rooms half buried in rust-red sand; faded technical boards and work slogans in pastel stripes; two-tone walls, pale green below, off-white above; an overgrown yard with birches through cracked concrete and a brick water tower. Reference for the depot and any place with rails, sheds and workshops. No real logos (ZNTK, PKP) in the game.

### Railwaymen — reference for the OKT guard (#27)

Five black-and-white and colour photos shared in chat. They are **stock photos (Alamy, watermarked)**, so
per the rules above they are described here, not uploaded.

| Photo | What we take from it |
|---|---|
| Railwayman leaning on a footbridge over a station, 1970s–80s | The **cap dominates the silhouette**: high front, lacquered peak, cord over the peak. Dark jacket, white shirt, dark tie, winged badge on the chest. A thin, long face → **СУХАРЬ** |
| Two railwaymen walking past an electric locomotive, 1950s | Black tunic buttoned to the neck, collar tabs, flap pockets, baggy trousers over shoes. How a uniform **wrinkles and hangs** on a thin body |
| Track workers at a switch, 1920s–30s | Flat caps, belted rough shirts, high boots, **crowbars leaning on the ground**: depot background, maybe a second kind of NPC |
| Two railwaymen with medals, studio portrait, 1980s | Big caps with the winged emblem and cockade, hammer-and-wrench collar tabs, medals hanging on ribbons. The round, fleshy face on the right is **КАБАН** |
| Conductor by a long-distance carriage, 2000s | Light-blue short-sleeve shirt, navy shoulder boards, dark green cap with a **gilt braided cord**. The post-Soviet mix: old cap, newer shirt |

What it changed in the game: the guards now wear **late-Soviet / 1990s kit** (railway cap or ushanka,
black quilted jacket, tracksuit bottoms), not a parade uniform. See [NPC_RAILWAY_GUARD.md](NPC_RAILWAY_GUARD.md).

**The second crew (КАПИШОН, МУСОР):** a neat dark-blue kit (`tidyCoat` #1c2638, `tidyCapCrown` #1a2336) for the young one with a holstered revolver (`revolver` #2e3033, `holster` #2a1f16), a short yellow-white muzzle flash (`muzzleFlash` #fff1c8); a worn grey-blue militia coat and cap (`oldCoat` #3b4650, `oldCapCrown` #48535c), a white rubber PR-73 baton (`batonWhite` #d9d8d0) and steel handcuffs (`cuffSteel` #8f9296) for the old one. The "ZAKUTY" screen is cold dark blue-grey, not the red of a beating. See [NPC_RAILWAY_GUARD.md](NPC_RAILWAY_GUARD.md).

**Kaban's silhouette:** fat but believable: the belly is part of the body, under a stretched grey sweater, and the black quilted jacket hangs open over it, its flaps pushed round the sides. Never a ball or half-sphere stuck on the front. Colours: `coat` #262a31, `coatDark` #1a1c21, `quilt` #14161a, `sweater` #59564f (src/data/guards.js).

## 8. Mood keywords

damp, hush, rust, patience, greedy, cosy, lonely, tired humour, cold breath, warm stove, nostalgia, small victories, "just one more cable"

## 9. What we avoid

- Guns and combat: you sneak, negotiate and run.
- Real brands, logos and real state symbols. Posters and signs are invented.
- Mocking real people who lived through the 90s collapse. The humour is warm, never cruel.
- Gore and shock scares.
- Photorealism. We want low-poly and moody, not simulation.
- Bright, saturated colours (the only bright things are fire and a flashlight).
- **Tsarist or parade-ground uniforms** for the guards: tall flared caps, coloured bands, gilt shoulder
  boards, rows of brass buttons. It reads as *The Nutcracker*, not the 1990s.

## 🛰️ The space elevator

Our long-term goal: a space elevator built from scrap (decided in [#66](https://github.com/GIGAJAN/kolektyw/issues/66)).

- A rusty lattice tower rising over a panel block courtyard, top lost in the fog.
- A copper tether glinting in the fog, going straight up.
- Soviet space-age optimism against 90s ruin: big dreams, patched with wire.
- Hand-painted slogans that are made up and never real.
- Warm stove light below, cold stars above.
- Mood words: hope, absurd, lattice, copper, climb, "why not?"
- The courtyard (`src/cellar/courtyard.js`): four grey panel blocks (`#8f8d84`) around a yard at dusk, a few lit windows (`#ffe3a8`, `#c88a4a`), wet dirt (`#3a382f`), puddles, a rusty carpet-beating frame with a brick-red carpet (`#8a4a35`), bare trees, two warm lamps, a green skip, cold haze (`#20242a`). Reached by a stairwell door in the cellar's back wall.
- The build site grows in six steps: chalk lines and a junk pile; a concrete slab with rust rails; an aluminium lattice (`#a7adaf`); a guard-green transformer with a thick dark cable on a pole; a copper tether (`#c87533`) rising into the fog with a faint glint; a concrete control cabin with a lit window, a turning radar dish and blinking lights (orange `#ff8a3c`, green `#9fdc7a`); finally a launch capsule with a rust band and a green lamp.
- The build panel uses the usual dark panel (`#26221b`), brass title (`#e0b25a`), copper progress bars (`#c87533`) and a dashed orange warning (`#ff8a3c`) that donated metal can't be sold.
- The ending: the capsule climbs the tether, the yard drops into the fog, the town's lights appear (warm, amber, cold dots), the screen fades into a dark star sky (`#0e1220`), then slow credits in cream monospace. The guard, a tiny box figure in a grey-green coat, waves his bottle from the bottom.
- Sounds: wind all the time, a far tram, a far dog; a dull clank when you donate; a low, crooked, detuned little fanfare when a stage is done; a hum climbing from 45 Hz and rising wind during the launch.

- Music (`src/audio/music.js`, tuned in `src/data/music.js`): all generated in code, on its own quiet bus (N toggles it, M mutes all). Cellar: a wobbly, detuned harmonium drone on D with a sparse klezmer-ish minor melody and now and then a radio warble. Raid: only a low pad that breathes; when a guard turns suspicious/approaches/chases, the residents' meter climbs or the fuse box clunks, a slow heartbeat and a dark rising hum swell in, then fall back. Courtyard: cold airy fifths and a far-off hint of the elevator theme (D A D' E F#, soft bells). Ending: that theme climbs with a rising pad during the launch, then a slow Gm-Bb-A-D chord loop (bittersweet, ends on major) under the credits. No drums, no battle theme.

## 🚪 Menus: title, pause, settings, credits
- The title screen (`src/ui/titleScreen.js`) shows the game's own foggy first view behind a dark vignette (nearly black at the edges). Big "ZŁOMIARZ" in the HUD font (bold monospace, wide letter-spacing, paper-warm `#e8dfc8`), a copper rule (`#c87533`) under it and the subtitle "Winda kosmiczna ze złomu" in small caps-style monospace.
- Menu buttons are flat dark panels (`#26221b`, wood border `#5a4632`), the main action is brass (`#e0b25a`). The pause menu, settings (sliders, tick boxes in brass) and credits use the same dark panel and brass heading as the scrapyard screens. No glossy buttons, no animations beyond a hover colour.

## 🎚️ Raid HUD: the stealth bars and speech bubbles
- The two stealth bars (`src/raid/stealthBars.js`) are thin dark-panel bars (`#2b2d27`, plank edge `#5a4632`) with a concrete-grey fill (`#8f8d84`); the fill turns fire orange (`#ff8a3c`) when you are above what the nearest guard would notice. Their label and level number are small paper-warm monospace (`#e8dfc8`), the threshold tick is flashlight cream (`#ffe3a8`). No other text: the HUD stays quiet, the player reads the bars, not sentences. Health and radiation dose are the same bars without a label.
- Guard speech is heard only close up: bubbles over their heads fade out at about 10 m for talk and 20 m for a shout (`SPEECH` in `src/data/guards.js`), and walls hide them. The HUD never announces what a bot is doing or how far away he is.
