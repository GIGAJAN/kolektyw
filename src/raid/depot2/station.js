// The station zone (#311, stage 1a, grey boxes): platform, station building with its wing, footbridge from the
// platform over every track to the road at z 30, signal box, water tower and the guards' hut.
// Bigger real models come in stage 2a.
import { createZone } from './kit.js';
import { addLamps } from './lamps.js';
import { createWaterTower } from '../depotWaterTower.js';
import { createGuardHut } from '../guardHut.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

function footbridge(zone) {
  const B = P.bridge, x0 = B.x - B.width / 2, x1 = B.x + B.width / 2, top = B.deck;
  zone.box(x0, x1, top - 0.35, top, B.zFrom, B.zTo, C.steel, true);             // the deck: one span, nothing between the tracks
  zone.box(x0, x1, top - 1.0, top - 0.35, B.zFrom + 6, B.zTo - 6, C.steel, false, false); // a deeper girder in the middle
  zone.box(x1 - 0.1, x1, top, top + 1.2, B.zFrom, B.zTo, C.fence, false, false);   // east railing
  zone.wall(x1 - 0.1, x1, top, top + 1.4, B.zFrom, B.zTo);
  zone.box(x0, x0 + 0.1, top, top + 1.2, B.zFrom + 1.8, B.zTo - 1.8, C.fence, false, false); // west railing, open where the stairs join
  zone.wall(x0, x0 + 0.1, top, top + 1.4, B.zFrom + 1.8, B.zTo - 1.8);
  zone.box(B.x - 0.4, B.x + 0.4, 0, top - 0.35, 16, 16.8, C.darkConcrete, true);      // one pier, north of the tracks
  // Stairs going down westwards at both ends: one box per step (a collider each, rise < step height 0.4).
  const stairs = (zFrom, zTo, baseY, steps) => {
    const rise = (top - baseY) / (steps + 1); // the first step down from the deck, the last one a rise above the ground
    for (let k = 1; k <= steps; k++) zone.box(x0 - k * B.run, x0 - (k - 1) * B.run, baseY, top - k * rise, zFrom, zTo, C.concrete, true, false);
  };
  // South stairs: from the platform (0.76) up; 20 steps of ~0.32 m. North stairs: from the ground, 23 steps.
  stairs(B.zFrom, B.zFrom + 1.8, P.platform.h, 20);
  stairs(B.zTo - 1.8, B.zTo, 0, 23);
}

export function createStation({ scene, colliders }) {
  const zone = createZone('station', { x0: -95, x1: 40, z0: -22, z1: 32 }, colliders);
  scene.add(zone.group);
  const pl = P.platform, st = P.station, wg = P.wing;

  zone.box(pl.x0, pl.x1, 0, pl.h, pl.z0, pl.z1, C.concrete, true);                              // platform
  zone.box(pl.x0, pl.x1, pl.h, pl.h + 0.03, pl.z1 - 0.4, pl.z1, C.darkConcrete, false, false);   // edge strip along the track
  // Station building: a grey volume with a dark gable roof and dark window strips on the platform side.
  zone.box(st.x0, st.x1, 0, st.h, st.z0, st.z1, C.hutGrey, true);
  zone.box(st.x0 - 0.5, st.x1 + 0.5, st.h, st.h + 0.35, st.z0 - 0.5, st.z1 + 0.5, C.tar);
  zone.box(st.x0 - 0.3, st.x1 + 0.3, st.h + 0.35, st.h + 1.2, st.z0 + 1.5, st.z1 - 1.5, C.tar);
  for (let i = 0; i < 6; i++) {
    const wx = st.x0 + 2.2 + i * 4.1;
    zone.box(wx, wx + 1.4, 1.2, 2.8, st.z1 - 0.02, st.z1 + 0.02, 0x3a4448, false, false);       // window glass (palette: dirty window glass)
  }
  zone.box(-1.0, 1.0, 0, 2.5, st.z1 - 0.03, st.z1 + 0.03, C.wood, false, false);                 // the door
  zone.box(wg.x0, wg.x1, 0, wg.h, wg.z0, wg.z1, C.hutGrey, true);
  zone.box(wg.x0 - 0.4, wg.x1 + 0.4, wg.h, wg.h + 0.3, wg.z0 - 0.4, wg.z1 + 0.4, C.tar);

  // Two low steps at the platform's east end, so you can walk up onto it (0.76 m is more than a step).
  zone.box(pl.x1, pl.x1 + 1.2, 0, 0.5, -4.4, -2.0, C.concrete, true, false);
  zone.box(pl.x1 + 1.2, pl.x1 + 2.4, 0, 0.25, -4.4, -2.0, C.concrete, true, false);
  footbridge(zone);

  // Signal box (nastawnia): a brick base and a glazed upper room, south of the ditch by Z1.
  const sb = P.signalBox;
  zone.box(sb.x0, sb.x1, 0, 2.4, sb.z0, sb.z1, C.brick, true);
  zone.box(sb.x0, sb.x1, 2.4, sb.h + 0.6, sb.z0, sb.z1, 0x3a4448, true);
  zone.box(sb.x0 - 0.4, sb.x1 + 0.4, sb.h + 0.6, sb.h + 0.9, sb.z0 - 0.4, sb.z1 + 0.4, C.tar);

  // Platform lamps and one by the signal box (glow + ground pool, no real lights).
  addLamps(zone, [-30, -18, -6, 6, 15].map((x) => ({ x, z: -4.4, y: pl.h })), { height: 3.6, pool: 3 });
  addLamps(zone, [{ x: -81, z: -11 }, { x: 0, z: -22 }], { height: 4.5, pool: 3.4 });

  // Existing models: water tower and the guards' hut (their own walls come with them).
  const tower = createWaterTower(P.waterTower.x, P.waterTower.z);
  zone.group.add(tower.group);
  colliders.push(...tower.colliders);
  const hut = createGuardHut().place(P.guardHut.x, P.guardHut.z);
  zone.group.add(hut.group);
  colliders.push(...hut.colliders());

  zone.bake();
  return { zone };
}
