// The rolling-stock graveyard zone (#311): rusty wagons on three dead-end tracks in the north-east, a locomotive
// skeleton (a frame on wheels, gutted) on the third, parts lying about, and the garages by the car road. No dog yet.
import { createZone, rng } from './kit.js';
import { placeAgedWagons } from './rollingStock.js';
import { buildLoco } from './locoSkeleton.js';
import { buildProps } from './graveyardProps.js';
import { PLACES as P, GRAVEYARD as G, BUILD_COLORS as C } from '../../data/depot2.js';

// garages false: depot6 (#376) has its own buildings where these stood.
export function createGraveyard({ scene, colliders, garages = true }) {
  const zone = createZone('graveyard', { x0: 0, x1: 112, z0: 88, z1: 160 }, colliders);
  scene.add(zone.group);
  const r = rng(311);

  // Aged wagons on the three old tracks (layout in GRAVEYARD, src/data/depot2.js), the locomotive skeleton, stacks and plants.
  placeAgedWagons(zone, G.wagons);
  buildLoco(zone, G.loco, r);
  buildProps(zone, r, G.wagons);

  // Garages: a row of four boxes beside the car road, doors towards the road.
  const g = P.garages, n = 4, d = (g.z1 - g.z0) / n;
  for (let i = 0; garages && i < n; i++) {
    zone.box(g.x0, g.x1, 0, g.h, g.z0 + i * d + 0.1, g.z0 + (i + 1) * d - 0.1, C.hutGrey, true);
    zone.box(g.x0 - 0.02, g.x0 + 0.02, 0, 2.2, g.z0 + i * d + 0.5, g.z0 + (i + 1) * d - 0.5, i % 2 ? C.rust : C.steel, false);
  }
  if (garages) zone.box(g.x0 - 0.2, g.x1 + 0.2, g.h, g.h + 0.2, g.z0, g.z1, C.tar);
  zone.bake();
  return { zone };
}
