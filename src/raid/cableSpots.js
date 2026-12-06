// Cable spots (#288): a place a cable can hang, with a KIND (wall, inWall, rubble, facade, overhead, trench,
// machine, loose). A building or a place registers its spots; this file turns a spot plus an item into a model
// in the right place, and says how long it takes to tear it off (hold F, pickup.js).
//
//   spot = { kind, x, y?, z, nx?, nz?, turn?, length?, ... }
//   x, z: where the run is centred on the surface; y: the floor (or table top) under it.
//   nx, nz: which way the surface faces (out of the wall, into the room). Floor kinds use `turn` instead.
//
// Hand-placed places (depot, test building) give rough positions and `snap: true`: the spot then slides to the
// nearest wall face in the place's colliders (snapToWall), so nobody has to type wall coordinates by hand.
import { ITEMS } from '../data/items.js';
import { LOOT } from '../data/loot.js';
import { CABLE_SPOTS as C } from '../data/cableSpots.js';
import { createCableModel } from './cableModels.js';
import { createRunModel, hasRunStyle } from './cableRuns.js';

export const WALL_KINDS = new Set(['wall', 'inWall', 'facade', 'overhead', 'machine']);

/** Pick an item for a spot of this kind: the kind's table x the place's own table (see LOOT.kinds in data/loot.js). */
export function chooseCableForKind(rng, kind, placeTable) {
  const known = (list) => list.filter(([id]) => ITEMS[id]);
  const base = known(placeTable).filter(([id]) => ITEMS[id].kind === 'cable');
  const kindTable = LOOT.kinds[kind];
  if (!kindTable) return base.length ? rng.weighted(base) : null;   // loose: the place's table as it is
  const weight = new Map(base);
  const blended = known(kindTable).map(([id, w]) => [id, w * (weight.get(id) ?? LOOT.placeFallback)]);
  return blended.length ? rng.weighted(blended) : null;
}

/** Seconds of holding F to tear this piece off its spot (0 = pick it up at once). */
export function tearSeconds(kind, itemId) {
  const base = C.tearSeconds[kind];
  if (!base) return 0;
  return base + C.perKg * (ITEMS[itemId]?.weightKg ?? 0);
}

/**
 * The model for `itemId` on `spot`, positioned (not added to anything). rng: the place's seeded random.
 * Sets userData.tear = { kind, seconds } when it has to be torn off.
 */
export function placeCableSpot(itemId, spot, rng) {
  const kind = spot.kind ?? 'loose';
  const [lo, hi] = C.heights[kind] ?? [0, 0];
  const run = kind !== 'loose' && hasRunStyle(itemId) && !(kind === 'machine' && spot.top);
  let model;
  if (run) {
    const L = spot.length ?? C.runLength[itemId] ?? 1.7;
    let h = spot.h ?? lo + rng.range(0, 1) * (hi - lo);
    if (spot.maxH !== undefined) h = Math.min(h, spot.maxH);
    model = createRunModel(itemId, {
      kind, length: L, h, mirror: rng.chance(0.5), peak: spot.peak, decor: spot.decor,
      seed: Math.floor(Math.abs(spot.x * 73 + spot.z * 179) * 100),
    });
    model.position.set(spot.x, spot.y ?? 0, spot.z);
    model.rotation.y = WALL_KINDS.has(kind) ? Math.atan2(spot.nx ?? 0, spot.nz ?? 1) : (spot.turn ?? 0);
  } else { // a coil lying about, a winding on top of a machine: the old models
    model = createCableModel(itemId);
    model.position.set(spot.x, spot.y ?? 0, spot.z);
    model.rotation.y = spot.turn ?? rng.range(0, Math.PI * 2);
    if (WALL_KINDS.has(kind) && spot.nx !== undefined) model.position.x += spot.nx * 0.24, model.position.z += (spot.nz ?? 0) * 0.24; // the winding stands in front of the machine, not in it
  }
  const seconds = tearSeconds(kind, itemId);
  if (seconds > 0) model.userData.tear = { kind, seconds };
  return model;
}

/**
 * Slide a rough spot onto the nearest wall face in `colliders` (Box3s: solid walls, wagons, poles).
 * Returns { x, z, nx, nz, length } or null when no wall is near. length is cut down to what fits on that face.
 */
export function snapToWall(colliders, x, z, { y = 1.2, radius = C.snapRadius, length = 1.7, minHeight = 1 } = {}) {
  let best = null;
  for (const b of colliders) {
    if (!b?.min || b.max.y - b.min.y < minHeight || b.min.y > y || b.max.y < y + 0.2) continue;
    // [face coordinate, along coordinate range, normal]: the four sides of the box seen from above.
    const faces = [
      { fx: b.min.x, nx: -1, nz: 0, lo: b.min.z, hi: b.max.z, p: z },
      { fx: b.max.x, nx: 1, nz: 0, lo: b.min.z, hi: b.max.z, p: z },
      { fz: b.min.z, nx: 0, nz: -1, lo: b.min.x, hi: b.max.x, p: x },
      { fz: b.max.z, nx: 0, nz: 1, lo: b.min.x, hi: b.max.x, p: x },
    ];
    for (const f of faces) {
      const along = Math.min(Math.max(f.p, f.lo), f.hi);
      const px = f.fx !== undefined ? f.fx : along, pz = f.fz !== undefined ? f.fz : along;
      const outside = (x - px) * f.nx + (z - pz) * f.nz;   // positive: we are on the open side of this face
      if (outside < -0.3) continue;
      const d = Math.hypot(x - px, z - pz);
      if (d < radius && (!best || d < best.d)) best = { d, f, px, pz, along };
    }
  }
  if (!best) return null;
  const { f } = best;
  const span = f.hi - f.lo;
  const len = Math.max(0.6, Math.min(length, span - 0.2));
  const c = Math.min(Math.max(best.along, f.lo + len / 2 + 0.1), f.hi - len / 2 - 0.1);
  return { x: f.fx !== undefined ? f.fx : c, z: f.fz !== undefined ? f.fz : c, nx: f.nx, nz: f.nz, length: len };
}
