# Random maps later: what depot 6 teaches us

Notes for a possible future feature. **Status 2026-12-22: discussion only, parked for later. Nothing is approved to build.**

## Direction now preferred: a few finished layouts, buildings with swappable segments
The idea began as "like 7 Days to Die" (the game invents the map). After talking it through, the preferred version is smaller:
- **Per place, a few hand-made layouts:** for example 3 road and track variants with 3 building arrangements each. The game picks one per raid; people have walked every one. Start with 2, grow to 6 to 9.
- **Buildings with swappable segments:** most 6 m bays stay fixed, 2 or 3 per building have about 3 ready versions (facade, room, side passage). Every version has its openings in the same places and carries its own loot, lamps and guard points. The main way through never changes; landmarks and building length stay fixed.
- **Contents vary every raid:** way in, loot, locked doors, patrols, fumes.
- Segments multiply the cases beyond what people can walk, so they need the automatic path check.

| Version | Realistic? (opinion, not tested) |
|---|---|
| A. One fixed map, contents vary | very likely; good on its own |
| **A+. A few finished layouts, then swappable segments** | **likely; preferred** |
| B. Fixed skeletons, buildings drawn at random onto plots | possible, a lot of work; A+ leaves it open |
| C. Everything random | doubtful that it would ever feel polished; dropped |

**Cost, honestly:** a polished full generator (B or C) is more like 50 to 100 PRs, 5 to 10 M tokens, not the 3 to 5 M first quoted: depot 6 was planned as 12 stages of one PR each and took about 70. A+ should cost clearly less; no number until the trial below. All of this assumes about 100 k tokens per PR, which nobody has measured.

**Trial that answers the most:** one depot hall, moved and turned, with one swappable segment in 3 versions. It shows how much code has to change.

**The sections below were written for the full random version (B/C).** Real-plant measurements, the module, routes, building cards, fumes and risks still apply; the planner that invents roads and plots is not needed for A+.

## Answers so far (Noze-w-zupie, 2026-12-22; the other two have not commented yet)
- **A new map every raid**, not one per saved game.
- **Size to start with:** about 200 x 200 m, like the depot.
- **Not only railway places.** Ideas, still open: PGR (state farm), housing block, radar base, building site, industrial area; more later.
- Inspirations (photos, place names) are being collected.

**What this means (our proposal):** one shared core (seed, plots, routes, building cards, judge) and a small **recipe per kind of place**: its skeleton, zones, buildings and way in.
| Place | Skeleton | Notes |
|---|---|---|
| Industrial area | siding, ring road, gates | closest to the depot, so the first one |
| PGR | one farm road, yard in the middle, barns and machine sheds around, flats at the edge | long simple barns: easy modules. Archive has a kolkhoz type |
| Radar base | fence, gate and guardhouse, barracks, technical zone behind a second fence | order from outside to inside. Archive has a radar base type |
| Building site | one unfinished building, crane, huts, material stacks | needs half-built versions of modules |
| Housing block | yard, stairwells, floors, cellar | **different:** the random part is inside (flats, floors), not on plots. Do it last. Archive has a panel block type |

Archive types and room templates: `src/data/generator.js` (`types`, `templates`).

## How to add a lesson
Add one line to "Lessons" when a depot task taught something **a generator would need**: a size that works, a rule that keeps a room walkable, a thing that broke, a real cost.
Skip it when there is nothing new. Never do extra work, or widen a task, only to feed this file. Mark guesses as guesses.

## How a map is made, built on what we have (plan, checked in the code 2026-12-22)
**Main idea: do not write a second map builder. Write a planner that produces the same kind of plan the depot has** (`buildings`, `tracks`, `areas`, `levels`, `loot`, `guards`), and let the working depot code build it. All depot code reads its plan through one function, `GameData.load_data()`, so a random plan can be handed over in one place.

| Step while loading | Uses | State |
|---|---|---|
| 1. Seed and recipe of the place | seeds as in `depot6_garages.gd`; the host shares it (`GODOT_MULTIPLAYER.md`) | small |
| 2. Tracks, gates, roads, plots | rail curves and road data of depot 6; idea of the archive `layout.js` | **new** |
| 3. Buildings on plots, by their cards | building module, `LOGISTICS` | **new** |
| 4. Judge: reject a bad plan before anything 3D is built | the 16 groups of rules in `tools/depot-plan/checks.js` | port to Godot |
| 5. Walls, doors, roofs, floors, stairs, fences, tracks | `depot6_walls`, `_roofs`, `_levels`, `_ground`, `_tracks` | works from data |
| 6. Dirt, worn paths, oil, soot | ground map and dirt map | **worked out from the plan at load**, so they follow a random map |
| 7. Insides, loot, lamps | room and prop code of depot 6, `pickup_spawner.gd`, `cable_run.gd` (snaps to walls) | positions must move with the building |
| 8. Guards' walkable mesh, doors, patrols, dog | `depot6_nav.gd`, `depot6_doors.gd`, `guard_patrol.gd` | mesh is baked at load; routes need points from the cards |
| 9. Second check: can one walk from the way in to the loot and out? | path checks of `depot6_nav_test.gd` | small |

**Should work on any map (read in the code, not tried on another map):** noise and visibility, the eye, throwing, bag, wounds, cuffing, watch, vehicles, raid rules. **Fits any wall:** the photo brick wall is made for any length and height and never repeats, so modules can join without a visible pattern.

**Tied to depot 6 today:**
- insides, loot, lamps and guard routes: positions on the one plan;
- photo surfaces inside halls: hall rectangles listed by hand in `hall_photo.json`;
- the builder itself knows some buildings by name (transfer table, gatehouse, station, loco hall) and always makes them;
- old models (station, goods shed) are whole shapes, not modules: use them as landmarks;
- the wood beyond the fence and the overhead wires have their own hand-set numbers.

**Trap to expect:** data and materials are remembered between loads (`GameData._cache`, `static var` in the depot scripts). With a new map every raid they must be cleared, or the second raid gets pieces of the first.

**First place (proposal):** a **small chemical works** (see "Chemical works"). It reuses the halls, workshops, office, siding and tank farm of depot 6; a machine works is then the same recipe without the chemistry.

### Order of work, if it is ever approved
1. Finish depot 6 with guards.
2. Vary the contents of depot 6 (version A). Play it: does variety make it more fun?
3. The trial above: one hall, moved, turned, one swappable segment.
4. Chemical works in 2 grey-box layouts. **Play it, then decide.**
5. More layouts and segments with the automatic check; only then art, one sample accepted first.

## What is missing
1. **Buildings that can be moved and turned.** Buildings, props, loot and guard routes use positions on the one depot plan. A reusable building needs positions counted from its own corner, in 4 directions.
2. **A plot contract:** agreed plot sizes, which side faces the road, where the gate is, ground height at the edge. Any building then fits any plot of its size.
3. **Loot spots, guard points and lamps stored with the building**, not with the map.
4. **A judge:** many seeds, each checked for a way in and out, reachable loot, guards able to walk, and the performance budget (`DEPOT6_BUILD.md` §2).

## Routes first, buildings second (asked for by the people, 2026-12-22)
The map must read like a real industrial plant, and buildings must be modular. So the generator works in this order:
1. **Station line and works siding** (from a few hand-made skeletons).
2. **Gates and roads:** ring road, lorry route, people's path from the platform to the gatehouse.
3. **Zones along the routes:** each building goes where its work needs it.
4. **Quiet ways for the player:** a tunnel, a gap in the fence, a back passage. At least two ways into every important building.

**What the depot already gives:** `LOGISTICS` in `godot/data/depot6/areas.json` says in words how wagons, wheelsets, lorries, coal, oil and people move. `tools/depot-plan/checks.js` (archive) has 16 groups of rules as code: track clearance, a road within 8 m of every building, no long dead ends, fire distance for paint and fuel, a way out within 40 m. Port these to Godot as the judge.

**A building's card (data, one per building):** size; which sides are walls that may touch a neighbour; doors and gates with their kind (person, lorry, wagon); what it needs (track, road, chimney side); what it must be near or far from; loot, guard and lamp spots; how rare it is.

**Modular building:** repeated bays of one width, plus end walls, gates, a roof per bay and annexes. Measure the depot halls before choosing the bay width.

**Real plants to learn from:** OpenStreetMap has the building outlines, tracks and roads (checked 2026-12-22: PKP Cargo Tabor in Ostrów Wlkp., PESA in Mińsk Mazowiecki). `api.openstreetmap.org` works from a cloud session, `overpass-api.de` reset every connection. Measure proportions and distances, do not copy a layout: OSM data is under the ODbL licence.

## Measured on real places (2026-12-22, OpenStreetMap outlines, © OpenStreetMap contributors)
Works: PKP Cargo Tabor Ostrów Wlkp. (way 334993649), ZNTK Oleśnica (162568404), wagon works in Svobodny (147926361) and Kharkiv (204429282). Farms: ex-PGR Pieniężnica (670751736) and Sławięcice (182021392), dairy farm in Altai (620329557). A second Russian farm was dropped: 3 buildings drawn.

| | Works (4) | Farms (3) |
|---|---|---|
| Site area | 4 to 17 ha | 7 to 11 ha |
| Ground covered by buildings | 15 to 41 % | 8 to 9 % |
| Width of plain rectangular buildings over 300 m2, middle half | 14 to 21 m (34 buildings) | 13 to 16 m (12 buildings) |
| Their length, middle half | 32 to 63 m | 38 to 71 m |
| Gap from a big building to the next, median per site | 7 to 14 m (3 sites) | 21 to 46 m |
| Road entries drawn | 0 to 2 | 2 |

- Long buildings mostly **stand along the nearest track or road**: 57 of 88 within 15 degrees, 12 of 88 across it.
- Works: widths bunch at 12 to 15 m and 18 to 21 m; a few merged halls are 30 to 70 m wide.
- **Not proven:** a 6 m step in lengths. Outlines are too rough (about a metre off, walls included) to show it.
- **Weak data:** distance to a road (inner roads are often not drawn), so the depot's 8 m rule is neither confirmed nor refuted. Heights were not measured. It is a small sample of today's state, not of the 1990s.

## Building module (accepted by Noze-w-zupie 2026-12-22; the other two have not commented yet)
- **Bay: 6 m along the building.** Depot halls already fit: 54 m = 9 bays, pilasters every 6 m; it is also the usual column step of Soviet prefab halls (general knowledge, not measured here).
- **Width: 12 or 18 m between walls**, plus the walls. Wider halls = several of these side by side.
- **Half bay, 3 m**, for garages, huts and annexes (the depot's tin garages are already 3 m).
- **Length:** farms 5 to 12 bays (30 to 72 m), works 5 to 10 bays (30 to 60 m).
- **Parts:** plain bay, window bay, gate bay (lorry or wagon), door bay, broken bay, end wall, roof bay, annex.
- **Everything sits on a 6 m grid**, turned by 0, 90, 180 or 270 degrees.
- Existing depot halls 16, 22 and 26 m wide do not fit and **stay as they are**; only new buildings follow the module.

**Proposed layout rules:** about 2 of 3 long buildings along the nearest track or road, the rest across; gaps between big buildings 6 to 18 m in works, 18 to 48 m on farms; 1 or 2 lorry gates.
**Map size:** 200 x 200 m is 4 ha: a small works, or only the middle of a farm (about 4 or 5 barns at the real density). The rest of a farm has to be suggested beyond the fog.

## Chemical works with fumes (wanted by the people, 2026-12-22; details are a proposal)
**Keep it small:** a paint, varnish or fertiliser works, not a refinery. Ordinary 12 and 18 m halls, plus **one hand-made landmark** (reactor yard with tanks) and a few ready pipe-bridge pieces that link fixed points. A full pipe network is what makes big plants hard to generate.
**Routes:** siding with tank wagons → raw material tanks → reactor hall → filling hall → drum store → lorry gate. Lab and office by the people's gate. Dangerous stores stand apart (the fire distance rule exists).

**How fumes would play**
- Fumes lie in chosen rooms, low places (tunnel, pits) and near leaks. The longer you stay, the worse: cough, blurred sight, then harm. Fresh air clears it.
- **Coughing makes noise**, so guards hear you. This ties fumes to stealth.
- Ways to cope: hold a short dash through, close a valve, open a gate to air the hall, a gas mask with a filter that runs out (narrower sight, loud breathing).
- Guards keep out of the fumes: a dangerous but unwatched way round.
- **Always warned before harm:** smell caption, hiss, dead plants, stains, a sign.

**What we have:** the timed dose of the radar base's hot rooms (archive; numbers in `godot/data/hazards.json` "radiation": 14 s to a full dose, 40 s to clear), wounds and captions (`player_health.gd`, `world_caption.gd`), noise that guards hear, tanks and pipes of depot 6. **Missing:** the fume zones, the mask, and the dose itself in Godot.
**Look:** the moodboard forbids volumetric light and bright colours: thin, dirty, low haze in palette colours, no glowing green fog.
**Rule for the judge:** a clean way from the way in to the exit always exists; fumes may block loot or a short cut, never the only way.
**Try it early:** one fume room can be tested in a hand-made place, without any generator.

## Risks to remember
- **Tracks do not shuffle:** curves and switches need exact geometry. Pick from a few hand-made track skeletons and shuffle the buildings around them.
- **Sameness:** with few buildings every map looks alike after a few raids. The number of good buildings decides, not the algorithm.
- **Fairness:** a bad seed can give no way out, loot by the gate or a guard at the start. Needs the judge above and a safe spare map.
- **Load time:** the test limit for building the map is 30 s (team decision 2026-12-28, `DEPOT6_BUILD.md` §2). It is a ceiling, not a goal: layout, retries and the guards' mesh come on top, and players wait for all of it every raid.
- **Look:** ground dirt follows the plan by itself, but the insides of halls do not yet (see "Tied to depot 6 today").
- **Co-op and bug reports:** everyone must build the same map from the seed; show the seed so a bad map can be repeated.
- **Saves:** picked-up loot is remembered by id, so ids must include the seed and the plot.

## Cheap habits in current work (only where the file is being written anyway)
- A **new** self-contained building, room or prop set: count positions from its own corner and place it with one offset. Do not rewrite existing ones.
- A **new** building that could stand on other maps: 6 m bays, 12 or 18 m wide ("Building module"). Buildings already planned for depot 6 keep their planned size.
- Sizes, counts and chances in `godot/data/`, not in the script.
- Random choices from a seed made of the object's id.

## Lessons
- Guards got no walkable mesh when a place was loaded again, without any error; the threaded update has to be off (`HANDOVER.md`, "Traps").
- 2026-12-22: most of the effort in depot 6 goes into how things look, not into placing walls. Random layout does not remove that cost; reusable buildings and props spread it over many maps.

## Decide before building
- After the full raid loop works with guards, and after playing depot 6: do people get bored because they **know the map**? If not, new hand-made places are the better buy.
