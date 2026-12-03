// Loot that lies on a fixed list of possible spots (depot, test building): on every
// entry the old pieces are cleared and a random subset of the spots is filled, each
// piece rolled from a weighted table (src/data/loot.js). In a multiplayer room the host's
// seed decides, so everyone finds the same pieces (same trick as the generated buildings).
import { createCableModel } from './cableModels.js';
import { createRng } from './generator/rng.js';
import { ITEMS } from '../data/items.js';
import { roomSeedFor, setPlaceSeed, registerGeneratedPlace } from '../net/net.js';

// parent: where models are added (scene or group); pickups: the location's Set (kept, refilled).
export function createSpotLoot({ placeId, parent, pickups }) {
  registerGeneratedPlace(placeId); // the multiplayer host rolls a seed for this place too
  let made = [];

  function clear() {
    for (const m of made) { m.removeFromParent(); pickups.delete(m); }
    made = [];
  }

  // batches: [{ chance?: 0..1, spots: [[x, y, z, turn], ...], count: n or [lo, hi], table: [[itemId, weight], ...] }]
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
      for (const [x, y, z, turn] of rng.shuffle(spots).slice(0, n)) {
        const model = createCableModel(rng.weighted(known));
        model.position.set(x, y, z);
        model.rotation.y = turn;
        parent.add(model);
        pickups.add(model);
        made.push(model);
      }
    }
  }

  return { reroll, clear };
}
