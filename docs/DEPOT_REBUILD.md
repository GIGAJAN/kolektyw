# Depot rebuild plan (blueprint v9)

> **Status: BUILT (stages 0 to 3 done, #314).** This was the plan for rebuilding the railway
> depot; the new depot now is `'depot'` (`?debug&scene=depot`) and the old one is deleted. Each part below becomes its own issue and PR, in the order at the end.
> Related issues: #306 (station), #308 (repair works hall), #299 (how to take the catenary wire).

![Depot blueprint v9](img/depot-blueprint-v9.png)

The picture is to scale: north is up, the grid is 10 m, all numbers are metres. In the game, x grows east and
z grows north. The main line runs along **z = 0** (east-west, today it runs north-south: the whole depot turns).

## 1. The layout

The map is about **200 × 196 m** (x -100..100, z -40..156). Today's depot is 102 × 162 m.

**Tracks** (all turnouts 1:9 unless said otherwise; nothing ever stands on a turnout)
- **Main line** at z 0, across the whole map and past both edges (it ends in the fog). Catenary over it only,
  poles on its south side every 45 m.
- **Passing loop** at z 4.8, between turnout Z1 (x -80) and Z2 (x 70). A goods train of 4 wagons stands on its
  straight part (x -22..32), clear of the turnouts.
- **Goods track** at z 9.6, joined to the loop by Z3 (loop x -34 → goods track x 2). It runs east past the
  warehouse's loading dock and out through the east edge; two coal wagons stand on its far end.
- **Works track**: from the goods track's west end (x -27) a **curve of R 60 m** turns north to x -87, then a
  short **1:6 turnout** (Z4, z 76) splits it into the hall's two tracks (x -90.5 and -83.5, 7 m apart).
  R 60 is a game compromise: real sidings usually have about 100 m or more, which would push the works 40 m
  further north.
- **Old tracks of the rolling-stock graveyard** in the north-east: three dead-end tracks not joined to anything,
  running out past the east edge.

**Places**
- **Station** south of the main line: platform 51 × 3 m (x -33.5..17.5, edge 1.65 m from the track), building
  24.5 × 8 m with a 9 × 5 m wing, a road loop in front of it, a bicycle. Platform lamps.
- **Footbridge** at x -27: from the station side over all tracks (one span, no supports between tracks) to the
  road at z 30, with stairs down to the platform.
- **Signal box** (nastawnia) south of the ditch by Z1: the signalman watches the tracks; relays inside.
- **Drainage ditch** south of the main line on both sides of the station; a **culvert** under the tracks at x -66
  (a hidden, wet crawl across).
- **Rolling-stock repair works** (north-west, fenced yard 62 × 134 m, open towards the tracks):
  - **One building of about 43 × 50 m in three parts**, after an aerial photo of a real small repair works
    (a long nave, a wide sawtooth-roof wing beside it, a narrow strip along the other side):
    1. **High nave** 16 × 50 m with gable roof: the 2 tracks with inspection pits, an overhead crane.
       Track 1 locomotives, track 2 wagons and bogies.
    2. **Sawtooth-roof wing** 22 × 46 m: tool room (parts, shelves), forge and welding, machine shop
       (lathes, wheel lathe), and at the far end the **electrical machines shop with the traction motor**
       (the best loot, farthest from the car; only one fits in the bag).
    3. **Narrow annex** 5 m along the east side: staff room, compressors, store.
  - In front of the hall: the works **office** (today's kantor), a **parking** (UAZ), a **turning area** for a lorry.
  - Open-air, all beside the road and at least 3.1 m from any track: **wheelset shelter** (open roof on posts),
    **storage yard** (rails, sleepers), **scrap containers** by the track gate, the **substation** that cuts the
    office alarm, an oil shed.
  - A lorry can drive from the gate to the office and the hall: nothing stands on the works road.
- **Warehouse yard** (centre-east): the warehouse (36 × 10, loading dock along the goods track), the boiler house
  (#301) with a coal heap. Open towards the tracks.
- **Rolling-stock graveyard** (north-east): rusty wagons on the old tracks, a **locomotive skeleton** (frame on
  wheels, gutted, parts lying round it), a dog.
- **Roads**: from the car (north, hidden in bushes, row of garages beside the road) south to the **road between
  the yards at z 32**, which runs from the warehouse yard gate to the works gate.
- **Guards**: one walks between the yards, one along the tracks and the platform, the signalman sits in the signal
  box, a dog in the graveyard. The guards' hut stays south of the tracks: on an alarm they must run across them.
- **Water tower** south-west of the station; holes in the fences and a back way into each yard.

**Loot grows with risk:** cables near the car and the ditches; warehouse, boiler house, station; signal box, works
office, graveyard, workshops; the traction motor at the very back of the works.

## 2. Clearances (typical railway values, rounded)

Good enough for a game, not a real railway design.
- Between neighbouring station tracks: **4.8 m** centre to centre.
- Tracks inside the hall: **7 m** apart (room for work platforms).
- Track centre to a wall, fence, post or pole: **at least 3.1 m**.
- Track centre to the edge of a loading dock: **1.9 m**.
- At least **15 m of straight track** before a hall gate.
- Turnouts 1:9 on station tracks, 1:6 inside the works; no wagon stands on a turnout.

## 3. Reuse what exists

| In the blueprint | Model we already have |
|---|---|
| warehouse with loading dock | `src/raid/depotWarehouse*.js` (turned) |
| works office | `src/raid/depotOffice*.js` (the kantor, with its alarm) |
| substation | `src/raid/depotSubstation*.js` + `officeAlarm.js` |
| water tower, guards' hut, kennel | `depotWaterTower.js`, `guardHut.js`, `dogKennel.js` |
| boiler house | PR #301 |
| wagons, coal wagons, shunter | `depotWagons.js`, `depotTrain.js`, `depotCoal.js` |
| tracks, turnouts, buffer stops | `depotTrack.js`, `depotStorage.js` |
| catenary | `depotCatenary.js` |
| fence, slab road, sodium lamps | `depotFence.js`, `depotRoad.js`, `depotLamp.js` |
| drums, crates, scrap, trees | `depotJunk.js`, `depotTrees.js` |
| locomotive skeleton | parts of `depotTrain.js` without the body |

**New models:** the station with its platform, the works hall, the signal box, the footbridge, the wheelset
shelter. Simple boxes and flat colours from `docs/MOODBOARD.md`, like everything else.

## 4. Running smoothly in the browser

1. **The fog is the budget.** The depot's fog hides everything past about 50 m, so you never see more than a
   circle of about 50 m. Whatever is further away is not drawn at all. The map may be big; one spot must not be
   crowded.
2. **Zones.** The works, the station, the warehouse yard, the graveyard and the tracks switch themselves on and off
   by distance. **Interiors** (hall, station, office) are drawn only when you are inside or near an open door; from
   afar a building is an empty shell.
3. **Merge what never moves** into 12 × 12 m chunks, as today (`src/raid/mergeStatic.js`), for every new building.
4. **Many copies of one model in one draw** (Three.js `InstancedMesh`): sleepers, rails, fence panels, the
   graveyard's and the train's wagons, wheelsets, containers, trees, catenary poles. Not used in the game yet;
   the biggest win for this map.
5. **Few real lights.** Every light with a shadow draws the scene again. Real lights stay only for the moon, your
   flashlight, the nearby guards' torches (shadow every other frame, as today) and the hut fire: **about 4 shadowed
   lights at once at most**. Every lamp (gates, platform, signal box, hall doors, parking) is a fake glow plus a
   pool of light on the ground, like the office's door lamp.
6. **The moon's shadow follows you**: a square of about 60 × 60 m round the player, redrawn only after you walk a
   few metres (today one map covers the whole 105 m yard; over 200 m it would be blurry).
7. **Few textures, shared materials**: one material per colour for the whole map, small canvas textures
   (64-256 px). The low-resolution PS1 picture (`src/data/retro.js`, at most 720 px tall) stays.
8. **Simple collisions**: a building, wagon or container is one box for collisions, as today.
9. **Tracks off the map** only run a dozen metres past the edge and end in the fog.
10. **Measure every PR**: a counter in debug mode (`?debug&scene=depot`) shows frames per second, draws per frame
    and triangles. Targets on an ordinary laptop: **about 60 fps, at most about 300 draws per frame and
    about 300 000 triangles in view.**
11. **Grey boxes first**: the first PR builds the whole new layout from plain blocks (tracks, roads, yards,
    building volumes). We measure it, and only then put in the real models and interiors, one building at a time.
12. **Split the code by zone**: `src/raid/depot.js` is about 1150 lines today. The new depot is split into one
    file per zone (works, station, warehouse yard, graveyard, tracks), so changes are easier to review and three
    people can work at once without conflicts.

## 5. Guards' AI: thinking only as much as needed

Today every guard, every frame, checks whether he sees you by testing a sight ray against **every** obstacle box
on the map (`guardAI.js`), listens for noise, and finds his way over the whole path graph again every 0.75 s
(`navGraph.js`). With a twice-bigger map, hundreds of obstacles and more guards, that cost grows fast.
This work belongs to the stealth specialist (`zlomiarz-stealth`) and should be its own issue, before new guards
arrive on the map.

1. **Four levels of thinking**, by distance to the nearest player and by state:

   | Level | When | What the guard does |
   |---|---|---|
   | **Full** | within ~25 m of a player, or alert / chasing / alarm | everything, every frame (as today) |
   | **Saving** | 25-50 m | thinks ~10 times a second, still walks smoothly every frame |
   | **On rails** | beyond ~50 m (past the fog) | follows his prepared patrol route, no sight, hearing or pathfinding |
   | **Asleep** | in a zone far from every player | only a point on his route worked out from the clock; no model, no update |

   - The limits come from the game rules, not guesses: if a guard cannot see or hear further than X m, nothing
     needs checking beyond X. **The level limits must always lie beyond the sight and hearing ranges**, so a
     guard never misses you because he was thinking less often.
   - An alarm, a shot or a call from another guard switches him to **full** at once, wherever he is.
2. **Cheap questions first, the expensive one last.** Does he see you: close enough? In his view cone or torch
   beam? Are you visible enough (the WIDOCZNOŚĆ bar)? Only then the ray through the obstacles. Most checks end at
   the first or second question.
3. **Obstacles in a grid.** The map is cut into 10 × 10 m cells, each knowing the obstacles in it. A sight ray
   tests only the few boxes in the cells it crosses, not all of them. The same grid serves collisions and hearing.
4. **Routes worked out once.** Patrol routes are computed when the map loads and remembered. Pathfinding (A*)
   runs only for chasing and searching, **at most one search per frame for all guards together** (the rest wait
   a few hundredths of a second in a queue). Two-level paths: first which zone to which, then the exact way
   inside the zone only.
5. **Noise is a message.** When you make a noise, the game tells the guards within hearing range; guards do not
   listen every frame.
6. **Take turns.** Guards think on different frames (guard 1 on one, guard 2 on the next...), so the cost is even
   and there are no stutters.
7. **Looks and sound by distance too.** A guard past the fog is hidden and does not animate; torch shadows only
   near you (already so); only the 2-3 nearest guards make sounds.
8. **Multiplayer.** The host runs the guards for everyone: the level is set by the **nearest** player. Each friend
   is sent only the guards near him: less network traffic, less work for the host.
9. **Everyone else by the same rules**: the railway worker, the dogs, the signalman (who sits still and only looks
   out of his windows, so only those directions are checked).
10. **Measure.** In debug mode: milliseconds per frame spent on guards, and a colour over each guard showing his
    level. **Budget: all AI together at most about 2 ms per frame.**

**Watch out for:** switching levels must be invisible. A guard woken from *on rails* starts exactly where the clock
says he should be; nobody teleports in front of the player.

## 6. Stages (one issue and one PR per task; one fresh session per issue)

The new depot is built **beside** the old one, in new files, one file per zone, and is reachable at
`?debug&scene=depot2` while it grew. Stage 3 switched the game over: the new depot took the id `depot` and the old depot's files are gone.
It is built **optimised from the start** (section 4), so there is no separate optimisation pass.

| Stage | Tasks | Sessions | Who |
|---|---|---|---|
| **0** | this plan merged, issues written | done | conductor |
| **1** | **1a** the new depot's skeleton, optimised from the start: terrain, tracks and turnouts, roads, fences, ditch, grey building volumes, existing models in their new places, zones, instanced repeats, fake lamps, moon shadow following the player, debug performance counter · **1b** guards' thinking levels and the obstacle grid (section 5), tested on the old depot | 2, in parallel | conductor (track geometry) + `zlomiarz-stealth` |
| **2** | **2a** station zone: station, platform, signal box, footbridge (#306) · **2b** works zone: hall (nave, sawtooth wing, annex) and its yard (wheelset shelter, storage yard, scrap containers, parking) (#308) · **2c** rolling-stock graveyard | 3, in parallel (different files) | `zlomiarz-dev` |
| **3** | guards' new routes, signalman, dog, railway worker, loot spots by risk (traction motor in the electrical machines shop), the game switched to the new depot, the old depot's unused files removed, new places added to the moodboard | done (#327, #328, #314) | `zlomiarz-stealth` + `zlomiarz-dev` |

Every new building is first built on its own viewer page in `tools/`, then put into the map.
Each stage ends with something you can play; the next stage starts only after that.
