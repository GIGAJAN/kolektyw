# Random maps later: what depot 6 teaches us

Notes for a possible future feature (idea from 2026-12-22, **not approved, nothing to build yet**).
**Direction the people are thinking of (2026-12-22): like 7 Days to Die.** While the place loads, the game lays out the area at random from a seed: a road and track skeleton with plots, and **whole hand-made buildings** put on the plots. The inside of a building stays hand-made; loot, locked doors, lamps and guards vary.
Shuffling rooms inside a building is a possible later step, not the start.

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

## What we already have
| Piece | Where | Use for random maps |
|---|---|---|
| Random layout: rooms joined by doorways, all reachable | archive: `src/raid/generator/layout.js` | the algorithm can be ported; it is numbers only, no 3D |
| Map built from data at load | `godot/scripts/depot6/depot6_builder.gd` | proven way of working; the code itself expects the one depot plan |
| Guards' walkable mesh baked at load | `depot6_nav.gd` | needed: a random map cannot have a saved mesh |
| Seeded variety (same seed = same result) | `depot6_garages.gd` | the pattern to copy, also needed for co-op |
| Prop that blocks a passage is dropped, not moved | `depot6_garages.gd`, `depot6_office_props.gd` | the simplest safe rule for random furniture |
| Checks without a window: paths, loot, doors, levels | `godot/test/depot6_*_test.gd` | become the "is this map playable?" judge over many seeds |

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

## Risks to remember
- **Tracks do not shuffle:** curves and switches need exact geometry. Pick from a few hand-made track skeletons and shuffle the buildings around them.
- **Sameness:** with few buildings every map looks alike after a few raids. The number of good buildings decides, not the algorithm.
- **Fairness:** a bad seed can give no way out, loot by the gate or a guard at the start. Needs the judge above and a safe spare map.
- **Load time:** the budget is 3 s for building the map (`DEPOT6_BUILD.md` §2); layout, retries and the guards' mesh come on top.
- **Look:** dirt and ground maps are made for the one depot plan; joins between plots can show.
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
- Cheaper step first: the same depot with shuffled loot, locked doors, guard routes and lamps.
- First prototype: one track skeleton, about 8 plots, 5 or 6 grey-box buildings, no art. Stop there if it is no fun.
