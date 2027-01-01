# Building depot plan 6 in the game (execution plan)

> Source: PR #368 (`tools/depot-plan/plan6.js`, picture `docs/img/depot-plan-6.png`). This file says **how** to turn
> that plan into the playable map, in which order, and how to keep it fast in a browser **and cheap in tokens**.
> Written in English like the other docs: workers read it on every task, and English costs fewer tokens.
> Earlier plan for comparison: `docs/DEPOT_REBUILD.md` (blueprint v9, built). Its sections 4 and 5 still apply.

## 0. The idea in one paragraph
Plan 6 is already **data in metres, checked by a script**. So we do not hand-build 60 buildings. We write **one
generator** that reads the plan data and makes the 3D map from it (walls with door gaps, roofs, floors at their
heights, stairs, ladders, the tunnel, roads, fences, tracks). Each later PR then only adds the *special* things of
one zone (machines, interiors, loot) or changes numbers in the data. The plan page and the game read the **same
file**, so the plan and the game can never drift apart, and the 25 automatic checks of #368 guard the game map too.

## 1. Decisions (taken 2026-12-11)
1. **#368 merged.** The plan data is on `main`.
2. **Build beside, then switch** (default, as with v9): the new map is a new place `depot6`
   (`?debug&scene=depot6`); the game keeps using `depot` until stage 8 switches over.
3. **Transfer table (przesuwnica) is static for now:** a deck you can walk on and hide under. Moving it is a later issue.
4. **Accepted:** the manoeuvre past Z5 and the warehouse siding end in the fog (map stays 200 × 196 m); hall tracks
   hold 2 coaches or 3 goods wagons.
5. **Godot (2026-12-12):** depot 6 is finished for the Godot version, before the guards (stage C of
   `GODOT_GAMEPLAY_PLAN.md`). **The generator is written in GDScript** and reads `godot/data/depot6/*.json`
   (decision 5 there). PR #377 (JS generator) is not merged; it is the reference for stage 3. Stages 3–8 below are
   built in Godot; where this file names JS files (`src/raid/depot6/*`, `mergeStatic`, `obstacleGrid`, `lamps.js`),
   read them as "the same job in Godot". The §2 budget and §3 rules still guide, but are measured in Godot
   (a small perf script in `godot/test/`, made in stage 3).

## 2. Budget (the game must stay smooth)
> **Godot limits (2026-12-21, replaced the browser-era ones: 300 draws, 300 k triangles, 4 shadowed lights, 1.5 s).** Measured in Godot on the dev PC (#640): halls about 400 draws and 125-271 k triangles at 2.2-2.7 ms a frame, map build 1.4-2.3 s. The numbers below are **provisional** until one windowed `depot6_perf.gd` run on the team's weakest laptop confirms them. Measure with `godot/test/depot6_perf.gd` (the line about `tests/depot-perf.mjs` below is the old JS tool).
Measured with `tests/depot-perf.mjs` (stage 1), in a headless browser at fixed viewpoints, before and after every PR:

| What | Limit per frame | Why |
|---|---|---|
| draw calls (Godot's renderer total, incl. shadow passes; windowed run) | **≤ 2000** (team decision 2026-12-22, was 1000; provisional until #844) | the biggest cost on laptops |
| draw calls, headless count (`draws~`: no shadows, no HUD; what CI checks) | **≤ 2000** (same limit) | CI has no renderer; worst view is about 334 |
| triangles in the frame (incl. shadow passes) | **≤ 1 M** | low-poly style, cheap GPUs |
| frame time (CPU, headless) | **no PR may add > 10 %** vs. the previous PR at any viewpoint | headless fps isn't real fps, the trend is |
| guards + bots (AI) | **≤ 2 ms** | `DEPOT_REBUILD.md` §5 |
| frame time on the dev PC (windowed `depot6_perf.gd`) | **≤ 8 ms** at every viewpoint | half of a 60 fps frame; the other half is the reserve for weaker laptops |
| shadowed lights at once | **≤ 8** (moon, flashlight, guard torches, nearest lamps) | each one redraws the scene |
| building the map on load | **≤ 30 s** (team decision 2026-12-28, was 10 s) | the generator runs on every load |

Viewpoints (camera at eye height, looking along the longest view): east gate, transfer table middle, inside the
wagon hall (the worst: 54 × 26 m open interior), back-rooms corridor, tunnel, foundry, north office, garage alley,
station platform, locomotive shed (south). A PR that breaks a limit is not merged until fixed.

## 3. How it stays fast (decided now, so every PR does it the same way)
1. **The fog is the budget** (fog ≈ 50 m, as today). The map may be big, one spot must not be crowded.
2. **Zones, as in depot2** (`src/raid/depot2/depot2.js:92`, `createZone`): every area of the plan is a zone that
   switches off by distance. New zones: hall complex, foundry block, tank farm, north office, garages + canteen
   strip, warehouse yard, locomotive shed. Station, tracks, graveyard: reused from depot2 as they are.
3. **The hall complex is cut into cells** (lakiernia, wagon hall, back rooms + tunnel, loco hall, workshops, forge).
   A cell's **interior** (machines, wagons, walkways, railings) is drawn only when you are in that cell or within
   ~12 m of one of its open gates/doors. From outside the complex is one merged shell + roof. This is the single
   most important rule for this map.
4. **The generator merges per zone and material** (`src/raid/mergeStatic.js`): walls, floors, roofs, walkway slabs
   and stairs of one zone become a few meshes, not hundreds. Sawtooth roofs: one mesh per hall.
5. **Repeats use the existing instanced kit** (`src/raid/depot2/kit.js`, `worksKit.js`, `rollingStock.js`): hall
   pillars, the 19 garages, wheelsets, stacked rails, wagons on hall tracks, fence panels, tanks. **New** instancing
   or merging beyond that only where the numbers of §2 show a problem (CLAUDE.md, performance rule 2).
6. **Railings and gratings are textures, not bars:** one quad with a small alpha-tested railing texture per walkway
   side, gratings as a texture on the slab. Bars made of boxes would cost tens of thousands of triangles.
7. **No new real lights.** Hall lamps, the cupola glow, gate lamps: fake glow + light pool, as `lamps.js`. Exception: the cobra sodium lamps outside get a real `SpotLight3D` each (team decision on #478; fades out past ~35 m), since #693 with hard shadows (at most 4 of them light any measured view; worst measured view under 850 draws), plus one weak warm bulb inside the gatehouse. Three dead ones (`"wake"` in `lamps.json`, #1131) keep their light switched off until the alertness level lights them: group `waking_lamps`, `wake(level, instant)`.
   The station bar «ПРОМИЛЬЧИК» (#1123, `depot6_bar.gd`, spot in `data/depot6/bar.json`: a house with an open-able front door, accepted by a person) has its own five small lamps, two with shadows; the room's reach only the room while you are outside.
   Moonlight indoors (#581): `depot6_moon_patches.gd` draws the lit triangles once more, added on top, from a baked map per hall
   (`data/depot6/moon_patches.json`), plus one mesh of shafts a hall: all halls together at most +28 draws and +4.9 k triangles in a view, about 0.6 s at load.
   Halls: wagon hall, workshops, loco hall, back rooms, paint shop. Not the forge (its windows face away from the moon), the foundry
   (painted panes on a whole wall) or the compressor house (no windows). The annex has glass blocks: they scatter the light, no patch.
   The garage, the loco shed and the material store wait for #943. **Bake again**
   (`godot --headless --path godot -s res://tools/bake_moon_patches.gd`, about 3 min) after a change of a hall's roof, windows, walkways,
   wagons or the moon; `depot6_moon_patches_test.gd` says when. A floor or deck catches the light by its height (the baked patches), so a new
   texture there needs nothing; a new material on a wall or prop needs its name in "look" / "on". `MoonPatches.at(point)` = 0..1 moonlight at any height (for #582). To add a hall: its id in `HALLS` of the
   tool. Night only: the depot has no day; if it gets one, hide the `MoonPatches` nodes and let `at()` return 0.
8. **Collisions stay boxes**, sorted into the existing obstacle grid (`src/raid/obstacleGrid.js`). Floors at
   height (walkways, mezzanines, tank roofs) are **walkable surfaces**: a list of rectangles with a height; the
   player stands on the highest one under the feet within a step. Stairs are ramps; ladders are a "climb" volume.
   The tunnel and pits reuse how `pits.js` lowers the floor.
9. **Shared materials, small canvas textures** (64–256 px), one material per palette colour for the whole map.
10. **Clean up:** every zone disposes its geometry and textures when the place is left for good.

## 4. Stages (one issue, one PR, one fresh session each)
`C` = conductor itself, `dev` = `zlomiarz-dev` (Sonnet), `st` = `zlomiarz-stealth`, `q` = `zlomiarz-quick` (Haiku).
Parallel only where the files differ (column "Files").

| # | Task | Who · effort | Files (new unless said) | Done when |
|---|---|---|---|---|
| **1** | **Perf measuring script** + baseline of today's `depot` at the viewpoints of §2 | dev · low | `tests/depot-perf.mjs` | prints one table: draws / tris / ms per viewpoint |
| **2** | **Plan data moves to `src/data/depot6/`** (split: `tracks.js`, `buildings.js`, `levels.js`, `areas.js`); `tools/depot-plan/` imports from there; checks still pass. Plus a **≤ 40-line art sheet** at the end of this file (§6), copied once from `docs/MOODBOARD.md` | dev · low | `src/data/depot6/*` (shared: data), `tools/depot-plan/*` | plan page and `tests/depot-plan.mjs` unchanged in output |
| **3** | **Grey-box generator + place `depot6`**: walls with door/gate gaps, flat/saw/gable roofs, ground areas, roads, fences + gates, reused depot2 terrain/station/graveyard/tracks; zones of §3.2; `&at=x,z` spawn for debug | **C** (core) + dev · high | `src/raid/depot6/*`, `src/raid/locations.js` (shared, 1 line). **Godot (done, #376):** `godot/scripts/depot6/` (`depot6_builder.gd`, `_walls`, `_roofs`, `_props`, `_ground`, `_old`, `_cells`, `_zone`, `mesh_merge.gd`), `godot/data/depot6/shells.json`, `godot/scenes/places/depot6.tscn`, tests `godot/test/depot6_test.gd` + `depot6_perf.gd` | you can walk the whole plan as grey boxes; perf in budget |
| **4** | **Works tracks**: siding R150 + Z5 + derailer, transfer-table pit and deck, tracks 1–6, wheelset track, warehouse siding, buffer stops, wagons on tracks | **C** (track maths) + dev · high | `src/raid/depot6/tracks6.js` | a wagon fits every track; plan checks pass on game data |
| **5** | **Levels**: walkable surfaces, stairs, ladders, tunnel −2.5 m, pits; floors block sight | **C** (3D maths) + st (sight) · high | `src/raid/depot6/levels.js`, `walkSurfaces.js`. **Godot (done, #464):** `godot/scripts/depot6/depot6_levels.gd` (slabs, stairs as ramps, pits, tunnel), ladders `godot/scripts/ladder.gd` + `player_ladder.gd`, numbers `shells.json` "levels", test `godot/test/depot6_levels_test.gd` | every walkway of `ELEVATED` reachable; guards don't see through floors |
| **6a** | Hall complex interiors per cell (reuse `worksInside.js`, `worksRooms.js`, pits) | dev · medium | `src/raid/depot6/halls*.js` | cells switch per §3.3; budget kept inside the wagon hall |
| **6b** | Foundry + scrap yard + tank farm + compressor house, pipe bridges | dev · medium | `src/raid/depot6/foundry*.js`, `tanks.js` | — |
| **6c** | North office (3 floors, gatehouse window), garages, canteen + baths, material store | dev · medium | `src/raid/depot6/office6*.js`, `strip.js` | — |
| **6d** | Warehouse yard (moved, ramp, weighbridge) + locomotive shed south of the tracks | dev · medium | `src/raid/depot6/yard6.js`, `locoShed.js` | — |
| **7** | **Guards and loot**: routes for the new layout, gatehouse guards, AI levels and grid for multi-level, loot by risk | st · high, then dev · medium (loot) | `src/data/depot6Guards.js`, `depot6Loot.js`, `src/raid/depot6/guards*.js` | AI ≤ 2 ms; a raid is playable start to escape |
| **8** | **Switch**: `depot6` becomes `depot`, old unused files removed, new places in the moodboard | dev · medium | shared: `locations.js`, `MOODBOARD.md` | game starts in the new depot |
| **9** | Optimisation only if a viewpoint is over budget after 6–7 (numbers in the PR) | dev · medium | whatever the numbers point at | all viewpoints in budget |

**Footbridge (#724):** `levels.json` `kladka` (deck 7.2 m, one free span over all tracks), `stKladkaS` (from the platform), `stKladkaN`
(towards the east gate); zone `footbridge` (metal floor). It carries the overhead wires (`TRACTION.md` §9). No patrol goes over it, only a
guard who is after somebody. It made the platform walkable for guards, so `shells.json` `nav.platformHop` lets them hop on and off its
edge. Test: `godot/test/depot6_footbridge_test.gd`.

**Under the works (#1164):** `works_tunnel.json` lists the free space of the corridors, `depot6_under.gd` puts walls, floor and lid round it and
wears the ground on top, so roads and trees know nothing of it. The old tunnel and the annex cellar open into it (`joins`). The office stairwell is
in `levels.json` (`stBiuro*` flights with `wall`, `biuroS*` half landings, `holes` in the floors) and `office.json` `railings`. The annex cellar door
opens only from the corridor (`SwingDoor.only_from`, `depot6_doors.gd`). Test: `depot6_under_test.gd` walks all of it.

**Pipe walkways of the works (#1165):** decks `pom*` and ladders `drPom*` are in `levels.json` (inside the boiler works: `kotPod`), pipes, wall plates,
manhole lids, the conveyor and the foundry's high door in `works_walks.json`, built by `depot6_walks.gd`. The foundry wall is a baked shape: `hole` in
`shells.json` skins cuts the door out of it, `windows` out of the strip behind. `depot6_layout_test.gd` checks ends, posts and windows,
`depot6_walks_test.gd` walks it.

**New works buildings (#1162; stage 1a #1163):** the old boiler house, foreman's office, canteen, material store, company garage, paint store and
bogie yard are gone (what they held and where it goes: `DEPOT6_WORKS_INVENTORY.md`). The new ones are one data file, `godot/data/depot6/works.json`:
walls with windows and openings, partitions, floors, stairs, roofs, and `rooms` (`closed` = the door says "Zamknięte"). `depot6_works.gd` builds it with
`_roofs`, `_gates` and `_yard` (lorries, old boiler, slab path). `halls/works/buildings.json` holds the same outlines for whatever reads ITEMS
(one item per straight block, so the yard of the store stays outdoors): change both. Loot has a pool per building (`loot_roll.json` areas `motor`,
`dispatch`, `canteen`, `power`, `store`, `steel`; `loot_roll_test.gd` adds them up into the agreed shares). A guard beat, `zaklady`, goes round the
power station and the garages; `tyly_hal` looks into the yard of the store. The guards' mesh is cut the "monotone" way, or stairs that turn back lead
through ceilings. Until 1c (#1165) the heat pipe deck `estCiep` ends on the wall of the kotlarnia and has no ladder. Tests: `depot6_layout_test.gd`
(numbers only), `depot6_works_test.gd` (every open room walked to). High walkways and ladders of the three tall halls:
`halls/works/levels.json`; what carries them and the pipes: `works.json` "steel", `depot6_works_steel.gd` (no jumps: the broken bridges are dead ends 5.7-6 m apart; `"surface": "metal"` makes a deck ring), with a small loot pool of their own (`highPower`, `highSteel`: spots with `"area"`).
The bogie hall (z 26–55, annex 55–60) has no walkways of its own but a standing crane with a walkable deck (#1177; `works.json` "crane",
`depot6_works_crane.gd`: its boxes are colliders, the look is the baked set `hall_crane`, `tools/depot_crane_shapes.py`); the coal yard (z 69–74) is a bunker with a heap (`works_walks.json` "coal": "heap" = colliders only, "look" = the baked coal, set `coal_heap`, `tools/depot_coal_shapes.py`).

Order: 1 → 2 → 3 → 4 → 5 → (6a ‖ 6b ‖ 6c ‖ 6d) → 7 → 8. Stage 1 can run beside stage 2 (different files).
Every stage ends with something you can walk through at `?debug&scene=depot6&at=x,z`.

## 5. Saving tokens (how the conductor and workers work on this)
1. **Fresh session per stage**, PR open before the next stage. A long session is the biggest cost.
2. **Briefs point, they don't paste:** "§3.3 of `docs/DEPOT6_BUILD.md`, data `src/data/depot6/buildings.js:40-70`".
   The worker reads only that. The conductor reads only the issue and the section of this file.
3. **The generator is the lever:** after stage 3 most changes are numbers in `src/data/depot6/*` → `zlomiarz-quick`.
4. **No viewer page per building** (unlike v9): the `&at=x,z` spawn replaces it.
5. **Workers read the art sheet (§6), not the 80 KB moodboard.** Only stage 2 and stage 8 open the moodboard.
6. **Perf runs by `zlomiarz-quick`:** `node tests/depot-perf.mjs` prints one table; the report passes on only rows
   that changed by more than 10 %.
7. **Screenshots:** at most 2 per PR, `deviceScaleFactor: 1` for checks.
8. **Review by diff stat**, then only the generator / levels / tracks diffs (the risky files).
10. **Depot 6 data index (#613):** read `godot/data/depot6/INDEX.md` (ids, `file:line`, x/z, floor, building), then `sed -n` only those lines; never `tracks.json` whole. Regenerate: `godot --headless --path godot -s res://tools/depot6_index.gd`.
9. **Cheap checks before the browser:** `tests/depot-plan.mjs` (≈ 15 s) catches overlaps and clearances in data
   before anyone loads the game.

## 6. Art sheet for depot 6
Colours below are all already in `docs/MOODBOARD.md` (§ = its section). Use them; a new colour goes into §2 in the same PR.

| Thing | Colour (hex) | Moodboard |
|---|---|---|
| Brick walls (halls, works, shed) | `#94543c`, darker bricks `#86452f` / `#743c2b`, mortar `#5f5d56`, soot `#100f0c` | §2, §3 repair works, goods shed |
| Pilasters, forge/foundry chimneys | `#743c2b` | §2 (works hall) |
| Grey silicate brick (office, huts) | `#85837b`, shades `#7a786f` / `#8b8981` | §2, §3 office |
| Plaster / whitewash | `#b5b1a0` dirty whitewash, `#a8a497` flaking lime inside | §2 |
| Roofs | tar paper `#2a2926` (seams `#1e1d1b`); rust sheet `#5a3a26` | §2, §3 |
| Concrete (slabs, platforms, plinths) | `#8f8d84`; dark `#5f5d56`; fence posts `#7a7870`; stone plinth `#6a675e` | §2 |
| Ground | grass `#3d4232` (shades `#434934` / `#383d2e`); packed dirt `#5b5443`; mud `#2b2520`; asphalt `#3e3e3a` | §2, §3 ground |
| Rust, steel | rust `#5a3a26`; dark steel `#2b2d27`; wheels `#14160f`; aluminium `#a7adaf` | §2, §3 wagons |
| Tracks | ballast under rails `#3a3d36`; gravel beside `#5f5d56`; sleepers: old plank wood `#41352a` / `#4a3f2e` (our pick, none listed) | §2, §3 siding |
| Wagons, loco | oxide red `#6e3b2c`; shunter green `#3f5a4a`; faded graffiti only | §2 |
| Fog | depot `#191c18`; sky behind it `#232a2c`; yards `#2f322d`; base `#2b2d27` | §2, §4 |
| Light | torch `#ffd98a`; guard beam `#ffe3a8`; sodium lamp `#ffb86a` (rare, flickering) | §2, §4 |
| Wood, doors | `#5a4632`; dark doors `#41352a` | §2 |

Light and weather (§4):
- Fog eats everything past about 10 m. One flashlight cone; the only warm light is a weak sodium lamp or a stove.
- Light never goes through walls: halls need solid walls that throw shadows; light comes in only through holes, open doors, broken windows.
- Late autumn: wet concrete, grey sky, never a saturated blue. Low-poly in hard colour steps, PS1 look on.
- Tunnel and back rooms: nearly black, dim lamps, flickering tubes at most.

Avoid (§9), the lines that matter here:
- Photorealism: low-poly and moody only. No bright, saturated colours (only fire and flashlight).
- No guns or combat, no real brands, logos or state symbols (posters, plates and signs are invented).
- No gore or shock scares; no mocking of real people; no parade-ground guard uniforms.
