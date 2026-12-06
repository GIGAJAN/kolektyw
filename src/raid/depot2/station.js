// The station zone (#311 grey boxes, #306 real models): platform with canopy, benches and signs; the station building
// (stationBuilding.js), the footbridge (footbridge.js), the signal box (signalBox.js), the water tower and the guards' hut.
// The rooms inside the station and the signal box are separate zones that only draw when you are near (docs section 4.2).
import { createZone } from './kit.js';
import { addLamps } from './lamps.js';
import { bench, shadowsOnly, bakeBig } from './parts.js';
import { sign } from './signs.js';
import { stationShell, stationInside } from './stationBuilding.js';
import { signalShell, signalInside } from './signalBox.js';
import { footbridge } from './footbridge.js';
import { createWaterTower } from '../depotWaterTower.js';
import { createGuardHut } from '../guardHut.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

export function createStation({ scene, colliders }) {
  const zone = createZone('station', { x0: -95, x1: 40, z0: -22, z1: 32 }, colliders);
  scene.add(zone.group);
  const pl = P.platform;

  // The platform: a concrete slab with a dark kerb strip, a faded yellow safety line, seams every 2.5 m.
  zone.box(pl.x0, pl.x1, 0, pl.h, pl.z0, pl.z1, C.concrete, true);
  zone.box(pl.x0, pl.x1, pl.h, pl.h + 0.03, pl.z1 - 0.4, pl.z1, C.darkConcrete, false, false);
  zone.box(pl.x0, pl.x1, pl.h, pl.h + 0.02, pl.z1 - 0.8, pl.z1 - 0.65, 0xb39a4a, false, false);
  for (let x = pl.x0 + 2.5; x < pl.x1; x += 2.5) zone.box(x, x + 0.04, pl.h, pl.h + 0.012, pl.z0, pl.z1 - 0.4, C.darkConcrete, false, false);
  // Two low steps at the platform's east end, so you can walk up onto it (0.76 m is more than a step).
  zone.box(pl.x1, pl.x1 + 1.2, 0, 0.5, -4.4, -2.0, C.concrete, true, false);
  zone.box(pl.x1 + 1.2, pl.x1 + 2.4, 0, 0.25, -4.4, -2.0, C.concrete, true, false);
  // Platform furniture: benches against the building side, two station-name posts, a bin.
  zone.benchBase = pl.h;
  for (const x of [-20, -6.5, 6.5, 13.5]) bench(zone, x, -4.5, 2.2, 'x', C.wood, -1);
  for (const x of [-19, 12]) {
    zone.box(x - 0.05, x + 0.05, pl.h, pl.h + 2.4, -2.5, -2.4, C.steel, false, false);
    sign(zone, 'name', x, pl.h + 2.1, -2.51, 1.6, 0.25, '-z');
    sign(zone, 'name', x, pl.h + 2.1, -2.39, 1.6, 0.25, '+z');
  }
  zone.box(15.4, 15.8, pl.h, pl.h + 0.7, -4.6, -4.2, C.steel, true, false);

  stationShell(zone);
  footbridge(zone);
  signalShell(zone);

  // Platform lamps and one by the signal box (glow + ground pool, no real lights). The middle, under the canopy, stays dark.
  addLamps(zone, [-22, -14.5, 13.5].map((x) => ({ x, z: -4.4, y: pl.h })), { height: 3.6, pool: 3 });
  addLamps(zone, [{ x: -81, z: -11 }, { x: 0, z: -22 }], { height: 4.5, pool: 3.4 });

  shadowsOnly(zone, [C.brick, C.tar]);   // only walls and roofs cast; the old models below keep their own settings

  // Existing models: water tower and the guards' hut (their own walls come with them).
  const tower = createWaterTower(P.waterTower.x, P.waterTower.z);
  zone.group.add(tower.group);
  colliders.push(...tower.colliders);
  const hut = createGuardHut().place(P.guardHut.x, P.guardHut.z);
  zone.group.add(hut.group);
  colliders.push(...hut.colliders());

  bakeBig(zone, 24);

  // The rooms are their own zones, drawn only within insideRange of the building; the main zone's update drives them
  // (depot2.js only knows `zone`).
  const rooms = [stationInside(colliders), signalInside(colliders)];
  for (const r of rooms) scene.add(r.group);
  const update = zone.update;
  zone.update = (px, pz) => { update(px, pz); for (const r of rooms) r.update(px, pz); };
  return { zone, hut, tower };   // the hut and the tower go to the guards (3b): rooms to walk through, hiding places
}
