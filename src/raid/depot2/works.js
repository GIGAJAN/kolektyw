// The rolling-stock repair works zone (#311, stage 1a, grey boxes): fenced yard, the hall (high nave, sawtooth wing,
// narrow annex), office, parking with the UAZ, wheelset shelter, storage yard, scrap containers, substation, oil shed.
// The hall and the office are plain volumes for now (stage 2b puts the interiors and real models in).
import * as THREE from 'three';
import { createZone, fenceRun } from './kit.js';
import { addLamps } from './lamps.js';
import { createUaz } from '../vehicleModels.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

const T = 0.4; // wall thickness

/** A tilted roof slab from (xa, ya) to (xb, yb) across z0..z1 (xa < xb). */
function slab(zone, xa, ya, xb, yb, z0, z1, color) {
  const len = Math.hypot(xb - xa, yb - ya);
  const m = zone.box(-0.5, 0.5, -0.5, 0.5, z0, z1, color, false);
  m.scale.set(len, 0.25, z1 - z0);
  m.position.set((xa + xb) / 2, (ya + yb) / 2, (z0 + z1) / 2);
  m.rotation.z = Math.atan2(yb - ya, xb - xa);
}

/** Four walls of a hollow box; gates: [{ side: 'south', x0, x1, h }] openings. */
function shell(zone, b, h, color, gates = []) {
  const { x0, x1, z0, z1 } = b;
  zone.box(x0, x0 + T, 0, h, z0, z1, color, true);
  zone.box(x1 - T, x1, 0, h, z0, z1, color, true);
  zone.box(x0, x1, 0, h, z1 - T, z1, color, true);
  // south wall in pieces around the gates
  let from = x0;
  const sorted = gates.filter((g) => g.side === 'south').sort((a, b2) => a.x0 - b2.x0);
  for (const g of sorted) {
    if (g.x0 > from) zone.box(from, g.x0, 0, h, z0, z0 + T, color, true);
    zone.box(g.x0, g.x1, g.h, h, z0, z0 + T, color, true);   // lintel
    from = g.x1;
  }
  if (from < x1) zone.box(from, x1, 0, h, z0, z0 + T, color, true);
}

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

  // ---- the hall ----
  const H = P.hall, n = H.nave;
  const gates = layout.tracks.filter((t) => t.id === 'hall1' || t.id === 'hall2').map((t) => {
    const x = t.points[t.points.length - 1].x;
    return { side: 'south', x0: x - 2.25, x1: x + 2.25, h: 5.2 };
  });
  shell(zone, n, n.h, C.hutGrey, gates);
  const mid = (n.x0 + n.x1) / 2;
  slab(zone, n.x0 - 0.5, n.h - 0.2, mid, n.ridge, n.z0 - 0.5, n.z1 + 0.3, C.tar);
  slab(zone, mid, n.ridge, n.x1 + 0.5, n.h - 0.2, n.z0 - 0.5, n.z1 + 0.3, C.tar);
  zone.box(n.x0 + T, n.x1 - T, n.h, n.h + 1.5, n.z0, n.z0 + T, C.hutGrey, false);             // gable ends
  zone.box(n.x0 + T, n.x1 - T, n.h, n.h + 1.5, n.z1 - T, n.z1, C.hutGrey, false);
  // sawtooth wing: walls and four teeth (a slanted roof, a dark glazed face)
  const s = H.saw;
  shell(zone, s, s.h, C.hutGrey);
  const tooth = (s.x1 - s.x0) / 4;
  for (let i = 0; i < 4; i++) {
    const xa = s.x0 + i * tooth, xb = xa + tooth;
    slab(zone, xa, s.h + 0.1, xb, s.h + 2.4, s.z0, s.z1, C.tar);
    zone.box(xb - 0.1, xb, s.h + 0.1, s.h + 2.4, s.z0, s.z1, 0x3a4448, false, false);
  }
  const a = H.annex;
  shell(zone, a, a.h, C.hutGrey);
  zone.box(a.x0, a.x1, a.h, a.h + 0.3, a.z0, a.z1, C.tar);
  // doors from the yard into the wing and the annex are left open (gaps in the south wall) in stage 2b.

  // ---- in front of the hall ----
  const o = P.office;
  zone.box(o.x - o.w / 2, o.x + o.w / 2, 0, o.h, o.z - o.d / 2, o.z + o.d / 2, C.hutGrey, true);       // office (kantor), a volume for now
  zone.box(o.x - o.w / 2 - 0.4, o.x + o.w / 2 + 0.4, o.h, o.h + 0.35, o.z - o.d / 2 - 0.4, o.z + o.d / 2 + 0.4, C.tar);
  zone.box(o.x - 1, o.x + 1, 0, 2.4, o.z + o.d / 2 - 0.03, o.z + o.d / 2 + 0.03, C.wood, false, false);
  const uaz = createUaz();
  uaz.position.set(P.parking.x, 0, P.parking.z);
  uaz.rotation.y = Math.PI / 2 + 0.2;
  zone.group.add(uaz);
  uaz.updateMatrixWorld(true);
  colliders.push(new THREE.Box3().setFromObject(uaz));
  // wheelset shelter: an open roof on four posts, wheelsets standing under it
  const sh = P.shelter;
  for (const [dx, dz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) zone.box(sh.x + dx * sh.w / 2 - 0.15, sh.x + dx * sh.w / 2 + 0.15, 0, 3.4, sh.z + dz * sh.d / 2 - 0.15, sh.z + dz * sh.d / 2 + 0.15, C.steel, true);
  zone.box(sh.x - sh.w / 2 - 0.4, sh.x + sh.w / 2 + 0.4, 3.4, 3.6, sh.z - sh.d / 2 - 0.4, sh.z + sh.d / 2 + 0.4, C.tar);
  const wheelGeo = new THREE.CylinderGeometry(0.5, 0.5, 1.6, 10).rotateZ(Math.PI / 2);
  zone.instances(wheelGeo, C.rust, [-3, 0, 3].flatMap((dx) => [-3, 3].map((dz) => ({ x: sh.x + dx, y: 0.5, z: sh.z + dz }))), true);
  // storage yard: stacks of rails and sleepers
  const sy = P.storageYard;
  for (let i = 0; i < 3; i++) zone.box(sy.x - 6, sy.x + 6, 0, 0.5 + i * 0.1, sy.z - 3 + i * 3, sy.z - 2 + i * 3, i === 1 ? C.rust : C.rail, true);
  zone.box(sy.x + 8, sy.x + 12, 0, 1.2, sy.z - 3, sy.z + 3, C.sleeper, true);
  // scrap containers by the track gate, substation, oil shed
  for (const [x, z] of P.containers) zone.box(x - 1.5, x + 1.5, 0, 2.4, z - 1.2, z + 1.2, C.rust, true);
  const su = P.substation;
  zone.box(su.x - 1.5, su.x + 1.5, 0, 3.0, su.z - 1.5, su.z + 1.5, C.brick, true);
  zone.box(su.x - 1.8, su.x + 1.8, 3.0, 3.2, su.z - 1.8, su.z + 1.8, C.tar);
  const os = P.oilShed;
  zone.box(os.x - 1.5, os.x + 1.5, 0, 2.6, os.z - 2, os.z + 2, C.wood, true);
  zone.box(os.x - 1.7, os.x + 1.7, 2.6, 2.8, os.z - 2.2, os.z + 2.2, C.tar);

  addLamps(zone, [{ x: gateX + 5, z: 22 }, { x: -44, z: 31 }, { x: -52, z: 80 }, { x: -87, z: 100 }, { x: -62, z: 88 }], { height: 4.5, pool: 3.6 });

  zone.bake();
  return { zone, gateX };
}
