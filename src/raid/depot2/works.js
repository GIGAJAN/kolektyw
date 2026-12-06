// The rolling-stock repair works zone (#311 skeleton, #308 real models): the fenced yard, the hall with its interiors,
// the office, parking, wheelset shelter, storage yard, scrap skips, substation and oil shed.
// Outside (walls, roofs, yard) is one zone; the interior is a second zone, baked separately and drawn only when you are
// within P.hall.interiorRange metres of the hall (docs/DEPOT_REBUILD.md section 4).
import { createZone, fenceRun } from './kit.js';
import { addLamps } from './lamps.js';
import { buildHallOutside } from './worksHall.js';
import { buildNaveInside } from './worksInside.js';
import { buildRoomsInside } from './worksRooms.js';
import { buildYard } from './worksYard.js';
import { mergeStatic } from '../mergeStatic.js';
import { PLACES as P, PERF } from '../../data/depot2.js';

export function createWorks({ scene, colliders, layout }) {
  const F = P.worksFence;
  const zone = createZone('works', { x0: F.x0 - 2, x1: F.x1 + 2, z0: F.z0 - 2, z1: F.z1 + 2 }, colliders);
  scene.add(zone.group);

  // ---- fence: a gap where the works track crosses z 20, a road gate at the z 32 road, two holes (red X on the blueprint) ----
  const works = layout.tracks.find((t) => t.id === 'works').points;
  let gateX = -61;
  for (let i = 1; i < works.length; i++) if (works[i - 1].z < F.z0 && works[i].z >= F.z0) gateX = works[i].x;
  fenceRun(zone, F.x0, F.z0, F.x1, F.z0, [[gateX - F.x0 - 3.5, gateX - F.x0 + 3.5]]);     // south: the track gate
  fenceRun(zone, F.x1, F.z0, F.x1, F.z1, [[9.5, 14.5], [104, 108]]);                          // east: road gate z 29.5..34.5, a hole at z 126
  fenceRun(zone, F.x0, F.z1, F.x0, F.z0, [[F.z1 - 89 - 2, F.z1 - 89 + 2]]);                // west: a hole at z 89
  fenceRun(zone, F.x0, F.z1, F.x1, F.z1);                                                   // north

  buildHallOutside(zone);
  buildYard(zone, colliders);
  addLamps(zone, [{ x: gateX + 5, z: 22 }, { x: -44, z: 31 }, { x: -52, z: 80 }, { x: -87, z: 100 }, { x: -62, z: 88 }, { x: -49, z: 100 }, { x: -49, z: 145 }], { height: 4.5, pool: 3.6 });
  zone.bake();

  // ---- the interior: its own zone, so the nave, the wing and the annex are drawn only when you are near ----
  const H = P.hall, hall = { x0: H.nave.x0, x1: H.annex.x1, z0: H.nave.z0, z1: H.nave.z1 };
  const inside = createZone('worksInside', hall, colliders);
  scene.add(inside.group);
  buildNaveInside(inside);
  buildRoomsInside(inside);
  mergeStatic(inside.group, [], { cell: P.hall.interiorChunk, noCastBelow: PERF.noCastBelow });   // bigger squares than outside: it is all drawn or none
  inside.update = (px, pz) => {
    const dx = Math.max(hall.x0 - px, 0, px - hall.x1), dz = Math.max(hall.z0 - pz, 0, pz - hall.z1);
    inside.group.visible = Math.hypot(dx, dz) < H.interiorRange;
  };
  const outside = zone.update;
  zone.update = (px, pz) => { outside(px, pz); inside.update(px, pz); };   // depot2.js only calls the works zone
  return { zone, inside, gateX };
}
