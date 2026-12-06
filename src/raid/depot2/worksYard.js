// The works yard (#308): the foreman's office (a box shell: the kantor's alarm wiring is for stage 3), the parking with the UAZ,
// the wheelset shelter, the storage yard (rails, sleepers), scrap skips by the track gate, the substation and the oil shed.
import * as THREE from 'three';
import { createUaz } from '../vehicleModels.js';
import { wall, glassRow, place, hangLamps } from './worksKit.js';
import { wheelset, drum, skip } from './worksParts.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

const T = 0.4;

function office(zone) {
  const o = P.office, x0 = o.x - o.w / 2, x1 = o.x + o.w / 2, z0 = o.z - o.d / 2, z1 = o.z + o.d / 2, h = o.h, FL = 3.4;
  const door = [{ a: o.x - 0.8, b: o.x + 0.8, top: 2.3 }];
  wall(zone, 'x', x0, x1, z0, z0 + T, h, C.hutGrey);
  wall(zone, 'x', x0, x1, z1 - T, z1, h, C.hutGrey, door);
  wall(zone, 'z', z0, z1, x0, x0 + T, h, C.hutGrey);
  wall(zone, 'z', z0, z1, x1 - T, x1, h, C.hutGrey);
  for (const [axis, a, b, f] of [['x', x0, x1, z0], ['x', x0, x1, z0 + T], ['x', x0, x1, z1 - T], ['x', x0, x1, z1], ['z', z0, z1, x0], ['z', z0, z1, x0 + T], ['z', z0, z1, x1 - T], ['z', z0, z1, x1]]) {
    for (const [y0, y1] of [[1.2, 2.6], [FL + 0.9, FL + 2.3]]) {
      if (axis === 'x' && f >= z1 - T) { glassRow(zone, axis, f, a + 1.2, o.x - 1.6, y0, y1, 1.2, 1.4); glassRow(zone, axis, f, o.x + 1.6, b - 1.2, y0, y1, 1.2, 1.4); }
      else glassRow(zone, axis, f, a + 1.2, b - 1.2, y0, y1, 1.2, 1.4);
    }
  }
  wall(zone, 'x', x0 - 0.1, x1 + 0.1, z0 - 0.1, z0, 0.7, C.concrete, [], false);
  wall(zone, 'x', x0 - 0.1, x1 + 0.1, z1, z1 + 0.1, 0.7, C.concrete, [{ a: o.x - 0.8, b: o.x + 0.8, top: 0.7 }], false);
  zone.box(x0, x1, FL, FL + 0.2, z0, z1, C.wood, false);                                            // the ceiling between the floors (the upper floor is shut)
  zone.box(x0 + T, x1 - T, 0, 0.05, z0 + T, z1 - T, C.darkConcrete, false, false);
  zone.box(x0 - 0.4, x1 + 0.4, h, h + 0.35, z0 - 0.4, z1 + 0.4, C.tar);
  zone.box(o.x - 1.6, o.x + 1.6, 2.7, 2.85, z1, z1 + 1.3, C.concrete, false);                      // the canopy over the door
  zone.box(o.x - 1.5, o.x - 1.4, 0, 2.7, z1 + 1.2, z1 + 1.3, C.steel, false, false); zone.box(o.x + 1.4, o.x + 1.5, 0, 2.7, z1 + 1.2, z1 + 1.3, C.steel, false, false);
  const leaf = zone.box(-0.45, 0.45, 0, 2.2, -0.03, 0.03, C.wood, false, false);                    // a plank door ajar
  leaf.position.set(o.x - 0.55, 1.1, z1 + 0.2); leaf.rotation.y = 0.9;
  // inside: a corridor along the north wall, three rooms to the south with desks and a safe
  const wz = z1 - 2.6;
  wall(zone, 'x', x0 + T, x1 - T, wz, wz + 0.2, 3.4, C.hutGrey, [-5.3, -1.3, 2.7].map((d) => ({ a: o.x + d - 0.5, b: o.x + d + 0.5, top: 2.2 })));
  for (const d of [-2.3, 2.1]) wall(zone, 'z', z0 + T, wz, o.x + d, o.x + d + 0.2, 3.4, C.hutGrey);
  zone.box(o.x - 6.2, o.x - 5.0, 0, 0.8, z0 + 0.6, z0 + 1.6, C.wood, true);
  zone.box(o.x - 3.6, o.x - 3.0, 0, 1.2, z0 + 0.5, z0 + 1.1, C.steel, true);                       // the safe
  zone.box(o.x - 1.7, o.x - 0.5, 0, 0.8, z0 + 1.6, z0 + 3.0, C.wood, true);                        // the canteen table
  zone.box(o.x + 3.6, o.x + 5.2, 0, 0.8, z0 + 0.6, z0 + 1.6, C.wood, true);
  zone.box(o.x + 5.6, o.x + 6.0, 0, 1.9, z0 + 2.0, z0 + 3.4, C.steel, true);
  hangLamps(zone, [{ x: o.x, z: z1 - 1.3, top: FL, drop: 0.4, pool: 3.0 }, { x: o.x - 4, z: z0 + 2.5, top: FL, drop: 0.4, pool: 2.6 }]);
}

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
  // the substation: red brick, a green steel door with a yellow warning plate, three insulators on a flat roof
  const su = P.substation;
  zone.box(su.x - 1.5, su.x + 1.5, 0, 3.0, su.z - 1.5, su.z + 1.5, C.brick, true);
  zone.box(su.x - 1.6, su.x + 1.6, 0, 0.5, su.z - 1.6, su.z + 1.6, C.concrete, false, false);
  zone.box(su.x - 1.8, su.x + 1.8, 3.0, 3.2, su.z - 1.8, su.z + 1.8, C.tar);
  zone.box(su.x + 1.5, su.x + 1.56, 0.5, 2.5, su.z - 0.6, su.z + 0.6, C.green, false, false);
  zone.box(su.x + 1.5, su.x + 1.58, 1.5, 1.9, su.z - 0.15, su.z + 0.15, C.yellow, false, false);
  for (const dz of [-0.8, 0, 0.8]) zone.box(su.x - 0.1, su.x + 0.1, 3.2, 3.6, su.z + dz - 0.1, su.z + dz + 0.1, C.paper, false, false);
  zone.box(su.x - 0.05, su.x + 0.05, 3.2, 4.4, su.z - 1.4, su.z - 1.3, C.steel, false, false);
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
  office(zone);
  parking(zone, colliders);
  shelter(zone, colliders);
  storage(zone);
  containersAndSheds(zone);
}
