// The rolling-stock graveyard zone (#311): rusty wagons on three dead-end tracks in the north-east, a locomotive
// skeleton (a frame on wheels, gutted) on the third, parts lying about, and the garages by the car road. No dog yet.
import * as THREE from 'three';
import { createZone, rng } from './kit.js';
import { placeWagons } from './rollingStock.js';
import { PLACES as P, TRACKS as T, MAP, BUILD_COLORS as C } from '../../data/depot2.js';

export function createGraveyard({ scene, colliders }) {
  const zone = createZone('graveyard', { x0: 0, x1: 112, z0: 88, z1: 160 }, colliders);
  scene.add(zone.group);
  const r = rng(311);

  // Rusty wagons in the open on old1 and old2: groups of 3-5 with gaps, every wagon 11 m apart.
  const items = [];
  const rows = [[T.graveyard[0], [52, 63, 85, 96], 'rusty'], [T.graveyard[1], [60, 71, 82, 93], 'rusty']];
  for (const [tr, xs, kind] of rows) for (const x of xs) items.push({ kind, x, z: tr.z });
  placeWagons(zone, items);

  // The locomotive skeleton on old3 (z 122), x 58..80: a long frame on three axles, a cab frame, no boiler.
  const z = T.graveyard[2].z, x0 = 60, x1 = 78;
  zone.box(x0, x1, 1.0, 1.5, z - 1.3, z + 1.3, C.rust, false);
  zone.wall(x0, x1, 0.85, 1.5, z - 1.3, z + 1.3);
  for (const x of [x0 + 2, x0 + 5, x0 + 8, x1 - 3]) for (const s of [-1, 1]) zone.box(x - 0.55, x + 0.55, 0, 1.1, z + s * 1.0 - 0.1, z + s * 1.0 + 0.1, C.coal, false);
  zone.box(x1 - 3.5, x1, 1.5, 4.2, z - 1.3, z - 1.1, C.rust, false);          // a cab side, no roof
  zone.box(x1 - 3.5, x1, 1.5, 4.2, z + 1.1, z + 1.3, C.rust, false);
  zone.box(x1 - 0.2, x1, 1.5, 4.2, z - 1.3, z + 1.3, C.rust, false);
  // parts lying round it (not solid: low enough to step over)
  for (let i = 0; i < 9; i++) {
    const px = x0 - 3 + r() * 26, pz = z + (r() < 0.5 ? -1 : 1) * (3.2 + r() * 2.2), s = 0.4 + r() * 0.8;
    zone.box(px, px + s, 0, 0.25 + r() * 0.3, pz, pz + s * 0.8, i % 3 ? C.rust : C.steel, false);
  }

  // Garages: a row of four boxes beside the car road, doors towards the road.
  const g = P.garages, n = 4, d = (g.z1 - g.z0) / n;
  for (let i = 0; i < n; i++) {
    zone.box(g.x0, g.x1, 0, g.h, g.z0 + i * d + 0.1, g.z0 + (i + 1) * d - 0.1, C.hutGrey, true);
    zone.box(g.x0 - 0.02, g.x0 + 0.02, 0, 2.2, g.z0 + i * d + 0.5, g.z0 + (i + 1) * d - 0.5, i % 2 ? C.rust : C.steel, false);
  }
  zone.box(g.x0 - 0.2, g.x1 + 0.2, g.h, g.h + 0.2, g.z0, g.z1, C.tar);
  zone.bake();
  return { zone };
}
