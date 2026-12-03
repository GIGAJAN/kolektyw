// What you walk on, room by room (#145): each room template has a floor
// (wood in flats, steel grating in cableways, dirt in the barn...), and some
// rooms get patches on top: broken glass under the windows of offices and
// control rooms, puddles in basements. Glass and metal are loud to walk on,
// dirt and sand quiet (data/stealth.js SURFACES). Returns surfaceAt(x, z).
import * as THREE from 'three';
import { GENERATOR } from '../../data/generator.js';

const PATCH_TOP = 0.03; // just above the floor slab, below the cables' resting height

const overlaps = (a, b, pad) => a.x0 - pad < b.x1 && a.x1 + pad > b.x0 && a.z0 - pad < b.z1 && a.z1 + pad > b.z0;
const near = (px, pz, r, d) => Math.max(r.x0 - px, 0, px - r.x1) ** 2 + Math.max(r.z0 - pz, 0, pz - r.z1) ** 2 < d * d;

// G: generator numbers (with the type's scale); rect(room) -> {x0,x1,z0,z1};
// blocked: prop footprints; yardSurface: what the ground outside is.
export function buildFloorPatches({ group, rng, rooms, rect, G, blocked, yardSurface = 'dirt' }) {
  const P = GENERATOR.patches;
  const roomRects = rooms.map((room) => ({ ...rect(room), surface: G.templates[room.tpl].surface ?? 'concrete' }));
  const patches = []; // { x0, x1, z0, z1, surface }

  // Glass: a few flat pale shards scattered in a rough patch (no textures, just thin boxes).
  const shardMats = P.glass.colours.map((c) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.15, metalness: 0.3, transparent: true, opacity: 0.75 }));
  // Puddle: a thin dark slab that catches the flashlight like wet concrete.
  const waterMat = new THREE.MeshStandardMaterial({ color: P.puddle.colour, roughness: 0.05, metalness: 0.6 });

  for (const [i, room] of rooms.entries()) {
    if (i === 0) continue; // the entrance stays clean, so the first steps are always quiet
    const tpl = G.templates[room.tpl], r = roomRects[i];
    for (const kind of ['glass', 'puddle']) {
      const range = tpl[kind === 'glass' ? 'glass' : 'puddles'];
      if (!range) continue;
      const n = rng.int(range[0], range[1]);
      for (let k = 0, tries = 0; k < n && tries < 20; tries++) {
        const w = rng.range(...P[kind].size), d = rng.range(...P[kind].size);
        if (r.x1 - r.x0 < w + 1 || r.z1 - r.z0 < d + 1) break;
        const x = rng.range(r.x0 + 0.5 + w / 2, r.x1 - 0.5 - w / 2), z = rng.range(r.z0 + 0.5 + d / 2, r.z1 - 0.5 - d / 2);
        const patch = { x0: x - w / 2, x1: x + w / 2, z0: z - d / 2, z1: z + d / 2, surface: kind };
        if (room.doors.some((dr) => near(dr.x, dr.z, patch, 0.6))) continue; // a doorway is never a trap
        if (blocked.some((b) => overlaps(patch, b, 0))) continue;
        if (patches.some((q) => overlaps(patch, q, 0.5))) continue;
        if (kind === 'glass') {
          for (let s = 0; s < P.glass.shards; s++) {
            const sw = rng.range(0.06, 0.22), sd = rng.range(0.04, 0.16);
            const shard = new THREE.Mesh(new THREE.BoxGeometry(sw, 0.008, sd), rng.pick(shardMats));
            shard.position.set(rng.range(patch.x0 + sw / 2, patch.x1 - sw / 2), PATCH_TOP, rng.range(patch.z0 + sd / 2, patch.z1 - sd / 2));
            shard.rotation.y = rng.range(0, Math.PI);
            group.add(shard);
          }
        } else {
          const water = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.5, 0.006, 18), waterMat);
          water.scale.set(w, 1, d); // an oval, not a square
          water.position.set(x, PATCH_TOP - 0.005, z);
          group.add(water);
        }
        patches.push(patch);
        k++;
      }
    }
  }

  return function surfaceAt(x, z) {
    for (const p of patches) if (x >= p.x0 && x <= p.x1 && z >= p.z0 && z <= p.z1) return p.surface;
    for (const r of roomRects) if (x >= r.x0 && x <= r.x1 && z >= r.z0 && z <= r.z1) return r.surface;
    return yardSurface;
  };
}
