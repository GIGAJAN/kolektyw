# Random maps later: what depot 6 teaches us

Notes for a possible future feature (idea from 2026-12-22, **not approved, nothing to build yet**).
**Recommended direction:** hand-made rooms and yards, put together in a random order. Not "a random depot 6", and not rooms invented from nothing.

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
1. **Rooms that can be moved.** Halls, props, loot and guard routes use positions on the depot plan. A reusable room needs positions counted from its own corner.
2. **A door contract:** agreed door widths, floor heights and wall thickness, so any two rooms fit.
3. **Loot spots and guard points stored with the room**, not with the map.
4. **A judge:** many seeds, each checked for a way in and out, reachable loot, guards able to walk, and the performance budget (`DEPOT6_BUILD.md` §2).

## Cheap habits in current work (only where the file is being written anyway)
- A **new** self-contained room or prop set: count positions from its own corner and place it with one offset. Do not rewrite existing rooms.
- Sizes, counts and chances in `godot/data/`, not in the script.
- Random choices from a seed made of the object's id.

## Lessons
- Guards got no walkable mesh when a place was loaded again, without any error; the threaded update has to be off (`HANDOVER.md`, "Traps").
- 2026-12-22: most of the effort in depot 6 goes into how things look, not into placing walls. Random layout does not remove that cost; reusable rooms and props spread it over many maps.

## Decide before building
- After the full raid loop works with guards, and after playing depot 6: do people get bored because they **know the map**? If not, new hand-made places are the better buy.
- Cheaper step first: the same depot with shuffled loot, locked doors, guard routes and lamps.
- First prototype: one small building (panel block or phone exchange) from 8 to 10 rooms, grey boxes, no art. Stop there if it is no fun.
