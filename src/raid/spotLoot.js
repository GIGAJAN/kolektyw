// Loot that lies on a fixed list of possible spots (depot, test building): on every
// entry the old pieces are cleared and a random subset of the spots is filled, each
// piece rolled from a weighted table (src/data/loot.js). In a multiplayer room the host's
// seed decides, so everyone finds the same pieces (same trick as the generated buildings).
import { placeCableSpot, chooseCableForKind, snapToWall } from './cableSpots.js';
import { createRng } from './generator/rng.js';
import { ITEMS } from '../data/items.js';
import { roomSeedFor, setPlaceSeed, registerGeneratedPlace } from '../net/net.js';

const VERTICAL = new Set(['facade', 'overhead']);

// parent: where models are added (scene or group); pickups: the location's Set (kept, refilled).
// colliders: the place's solid boxes, for spots with `snap` (they slide onto the nearest wall, see cableSpots.js).
export function createSpotLoot({ placeId, parent, pickups, colliders = [] }) {
  registerGeneratedPlace(placeId); // the multiplayer host rolls a seed for this place too
  let made = [];

  function clear() {
    for (const m of made) { m.removeFromParent(); pickups.delete(m); }
    made = [];
  }

  // batches: [{ chance?: 0..1, spots: [...], count: n or [lo, hi], table: [[itemId, weight], ...] }]
  // A spot is [x, y, z, turn] (a coil lying there, as before) or a typed spot of src/raid/cableSpots.js:
  // { kind: 'wall' | 'facade' | ..., x, z, y?, turn?, snap?: true, length? }. A typed spot rolls its item from the
  // kind's table blended with the batch's table; `snap` slides it onto the nearest wall (loose coil if none is near).
  function reroll(batches) {
    clear();
    const seed = roomSeedFor(placeId) ?? Math.floor(Math.random() * 4294967296);
    setPlaceSeed(placeId, seed);
    const rng = createRng(seed);
    for (const { spots, count, table, chance } of batches) {
      if (chance !== undefined && !rng.chance(chance)) continue; // the whole batch is only there sometimes
      const known = table.filter(([id]) => ITEMS[id]); // ids that don't exist (yet) are skipped
      if (!known.length) continue;
      const n = Array.isArray(count) ? rng.int(count[0], count[1]) : count;
      for (const raw of rng.shuffle(spots).slice(0, n)) {
        const spot = Array.isArray(raw) ? { kind: 'loose', x: raw[0], y: raw[1], z: raw[2], turn: raw[3] } : { ...raw };
        const id = chooseCableForKind(rng, spot.kind, known) ?? rng.weighted(known);
        if (spot.snap) { // find the wall; none near = the cable just lies there
          const wall = snapToWall(colliders, spot.x, spot.z, { y: (spot.y ?? 0) + 0.8, length: spot.length });
          if (wall) { // facade and overhead runs go DOWN the face: their length is the drop, not the width of the face
            const { length, ...place } = wall;
            Object.assign(spot, place, VERTICAL.has(spot.kind) ? {} : { length });
          }
          else spot.kind = 'loose';
        }
        const model = placeCableSpot(id, spot, rng);
        parent.add(model);
        pickups.add(model);
        made.push(model);
      }
    }
  }

  return { reroll, clear };
}
