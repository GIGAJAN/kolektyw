// Depot plan no. 6 (#367): the data now lives in src/data/depot6/ (the game reads it from there).
// This file only re-exports it, so tools/depot-plan.html and tests/depot-plan.mjs stay as they are.
// Names are listed on purpose: the helpers shared between the data files must not leak into the plan object.
export { MAP, RAIL, TRACKS, TURNOUTS, DERAILER, SIDING_INFO } from '../../src/data/depot6/tracks.js';
export { ROOMS, ITEMS, TANKS, CHIMNEYS, BRIDGE } from '../../src/data/depot6/buildings.js';
export { ELEVATED, STAIRS_UP, LADDERS, UNDER, FIRE_WALLS, WAGONS, VERTICAL } from '../../src/data/depot6/levels.js';
export {
  FENCES, ROADS, PATHS, CROSSINGS, AREAS, VEHICLES, TREES, NOTES, PIPES, LOGISTICS, GAME_NOTES, CHANGES,
} from '../../src/data/depot6/areas.js';
