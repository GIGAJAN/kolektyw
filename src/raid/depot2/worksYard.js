// The works yard (#308): the parking with the UAZ, the wheelset shelter, the storage yard (rails, sleepers), scrap skips by the
// track gate and the oil shed. The foreman's office and the substation are the real ones now: officeBlock.js (#314).
import * as THREE from 'three';
import { createUaz } from '../vehicleModels.js';
import { wall, place } from './worksKit.js';
import { wheelset, drum, skip } from './worksParts.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

function parking(zone, colliders) {
  const p = P.parking;
  const uaz = createUaz();
  uaz.position.set(p.x, 0, p.z);
  uaz.rotation.y = Math.PI / 2 + 0.2;
  zone.group.add(uaz);
  uaz.updateMatrixWorld(true);
  colliders.push(new THREE.Box3().setFromObject(uaz));
  for (const dz of [-4, 4]) zone.box(p.x - 3.6, p.x + 3.6, 0, 0.18, p.z + dz - 0.15, p.z + dz + 0.15, C.concrete, false, false);   // wheel stops
  zone.box(p.x + 5, p.x + 5.15, 0, 2.2, p.z - 5, p.z - 4.85, C.steel, false, false);               // a sign post
  zone.box(p.x + 4.6, p.x + 5.55, 1.6, 2.2, p.z - 5.05, p.z - 4.95, C.yellow, false, false);
}

function shelter(zone, colliders) {
  const sh = P.shelter, x0 = sh.x - sh.w / 2, x1 = sh.x + sh.w / 2, z0 = sh.z - sh.d / 2, z1 = sh.z + sh.d / 2;
  for (const x of [x0, x1]) for (const z of [z0, sh.z, z1]) zone.box(x - 0.15, x + 0.15, 0, 3.4, z - 0.15, z + 0.15, C.steel, true);
  zone.box(x0 - 0.4, x1 + 0.4, 3.4, 3.6, z0 - 0.4, z1 + 0.4, C.tar);
  for (const z of [z0, sh.z, z1]) zone.box(x0, x1, 3.2, 3.4, z - 0.1, z + 0.1, C.steel, false, false);   // cross beams
  // wheelsets standing in two rows on timber, a few lying rims on the ground
  const list = [];
  for (let i = 0; i < 5; i++) for (const x of [-2.4, 2.4]) list.push({ x: sh.x + x, z: z0 + 1.3 + i * 2.3, ry: i % 2 ? 0.12 : -0.08 });
  place(zone, wheelset(), list);
  for (const x of [-2.4, 2.4]) zone.wall(sh.x + x - 1.1, sh.x + x + 1.1, 0, 0.95, z0 + 0.4, z1 - 0.4);
  zone.box(sh.x - 0.6, sh.x + 0.6, 0, 0.2, z0 + 1, z0 + 2, C.wood, false, false);
}

function storage(zone) {
  const sy = P.storageYard;
  // three stacks of rails (layers narrowing upward, on sleepers); one stack rusty
  for (let s = 0; s < 3; s++) {
    const z = sy.z - 4 + s * 3.4, col = s === 1 ? C.rust : C.rail;
    for (const x of [-4, 0, 4]) zone.box(sy.x + x - 0.15, sy.x + x + 0.15, 0, 0.12, z - 0.9, z + 0.9, C.sleeper, false, false);
    for (let l = 0; l < 3; l++) for (let r = 0; r < 4 - l; r++) zone.box(sy.x - 6, sy.x + 6, 0.12 + l * 0.17, 0.27 + l * 0.17, z - 0.6 + l * 0.2 + r * 0.3, z - 0.45 + l * 0.2 + r * 0.3, col, false, false);
    zone.wall(sy.x - 6, sy.x + 6, 0, 0.7, z - 0.8, z + 0.8);
  }
  // criss-cross piles of wooden sleepers, and a pile of concrete ones (west of the works road, which stays free for a lorry)
  for (const [dx, dz, c] of [[-9, -4, C.sleeper], [-9, 0, C.sleeper], [-9, 4, C.concrete]]) {
    for (let l = 0; l < 6; l++) zone.box(sy.x + dx - (l % 2 ? 1.3 : 0.8), sy.x + dx + (l % 2 ? 1.3 : 0.8), l * 0.2, l * 0.2 + 0.2, sy.z + dz - (l % 2 ? 0.8 : 1.3), sy.z + dz + (l % 2 ? 0.8 : 1.3), c, false, false);
    zone.wall(sy.x + dx - 1.3, sy.x + dx + 1.3, 0, 1.2, sy.z + dz - 1.3, sy.z + dz + 1.3);
  }
  zone.box(sy.x - 3, sy.x + 3, 0, 0.5, sy.z + 5, sy.z + 8, C.gravel, true);                          // a gravel heap
  zone.box(sy.x - 2, sy.x + 2, 0.5, 0.9, sy.z + 5.6, sy.z + 7.4, C.gravel, false, false);
}

function containersAndSheds(zone) {
  const list = P.containers.map(([x, z], i) => ({ x, z, ry: 0, sy: 1 }));
  place(zone, skip(), list);
  for (const [x, z] of P.containers) zone.wall(x - 1.5, x + 1.5, 0, 2.4, z - 1.2, z + 1.2);
  place(zone, drum(), [{ x: -53.5, z: 26.5 }, { x: -52.9, z: 27.1 }, { x: -37.6, z: 25.3 }]);
  // the oil shed: planks, a roof, the door gap faces east; drums and a hand pump inside
  const os = P.oilShed, x0 = os.x - 1.5, x1 = os.x + 1.5, z0 = os.z - 2, z1 = os.z + 2, t = 0.15;
  wall(zone, 'x', x0, x1, z0, z0 + t, 2.6, C.wood);
  wall(zone, 'x', x0, x1, z1 - t, z1, 2.6, C.wood);
  wall(zone, 'z', z0, z1, x0, x0 + t, 2.6, C.wood);
  wall(zone, 'z', z0, z1, x1 - t, x1, 2.6, C.wood, [{ a: os.z - 0.7, b: os.z + 0.7, top: 2.1 }]);
  zone.box(x0 - 0.2, x1 + 0.2, 2.6, 2.8, z0 - 0.2, z1 + 0.2, C.tar);
  zone.box(x0 + t, x1 - t, 0, 0.04, z0 + t, z1 - t, C.mud, false, false);
  place(zone, drum(), [[-96.3, 78.6], [-95.6, 78.6], [-96.3, 81.5], [-95.4, 81.6], [-96.0, 80.0]].map(([x, z]) => ({ x, z })));
  zone.wall(-96.6, -95.1, 0, 0.9, 78.3, 78.9); zone.wall(-96.6, -95.1, 0, 0.9, 81.2, 81.9);
}

export function buildYard(zone, colliders) {
  parking(zone, colliders);
  shelter(zone, colliders);
  storage(zone);
  containersAndSheds(zone);
}
