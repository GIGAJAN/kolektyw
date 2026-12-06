// Inside the sawtooth wing and the annex (#308): tool room, forge and welding, machine shop, the electrical machines shop
// (the traction motor goes on its marked bench in stage 3), then the annex's staff room, compressors and store.
// Doors are gaps in the room walls (positions in worksHall.js DOORS). Drawn only when you are near (see works.js).
import * as THREE from 'three';
import { wall, hangLamps, place, boxesGeo } from './worksKit.js';
import { DOORS } from './worksHall.js';
import { shelf, lathe, bench, drum, bottle, motor, compressor } from './worksParts.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

const S = P.hall.saw, A = P.hall.annex, WZ = P.hall.wingWallsZ, AZ = P.hall.annexWallsZ;
const WX0 = S.x0, WX1 = S.x1 - 0.4;   // the wing's inside from the nave wall's face to its east wall
const AX0 = A.x0 + 0.4, AX1 = A.x1 - 0.4;
const solid = (zone, x0, x1, y1, z0, z1) => zone.wall(x0, x1, 0, y1, z0, z1);
const emberMat = new THREE.MeshBasicMaterial({ color: C.ember });
const emberPool = new THREE.MeshBasicMaterial({ color: C.ember, transparent: true, opacity: 0.12, depthWrite: false });

/** Rows of shelves: first one centred at (x, z), n of them stepping 1.8 m along the run. ry: 0 front +z, PI/2 front +x, PI front -z, -PI/2 front -x. */
function shelves(zone, L, x, z, ry, n) {
  const dx = Math.cos(ry) * 1.8, dz = -Math.sin(ry) * 1.8;
  for (let i = 0; i < n; i++) L.shelf.push({ x: x + dx * i, z: z + dz * i, ry });
  const alongX = Math.abs(Math.cos(ry)) > 0.5;
  const ex = x + dx * (n - 1), ez = z + dz * (n - 1);
  solid(zone, Math.min(x, ex) - (alongX ? 0.9 : 0.25), Math.max(x, ex) + (alongX ? 0.9 : 0.25), 2.2, Math.min(z, ez) - (alongX ? 0.25 : 0.9), Math.max(z, ez) + (alongX ? 0.25 : 0.9));
}
const benchAt = (zone, L, x, z, ry = 0) => {
  L.bench.push({ x, z, ry });
  const alongX = Math.abs(Math.cos(ry)) > 0.5;
  solid(zone, x - (alongX ? 0.9 : 0.4), x + (alongX ? 0.9 : 0.4), 1.1, z - (alongX ? 0.4 : 0.9), z + (alongX ? 0.4 : 0.9));
};
const drumAt = (zone, L, x, z) => { L.drum.push({ x, z }); solid(zone, x - 0.3, x + 0.3, 0.9, z - 0.3, z + 0.3); };
const bottleAt = (L, x, z) => L.bottle.push({ x, z });

function walls(zone) {
  zone.box(S.x0, A.x1, 0, 0.05, S.z0, S.z1, C.darkConcrete, false, false);                 // the floor of the wing and the annex
  zone.box(AX0, AX1, 0.05, 0.08, S.z0 + 0.4, AZ[0], C.wood, false, false);                   // staff room: boards
  WZ.forEach((z, i) => wall(zone, 'x', S.x0, WX1, z - 0.15, z + 0.15, S.h, C.hutGrey, DOORS.wingPart[i]));
  AZ.forEach((z) => wall(zone, 'x', AX0, AX1, z - 0.15, z + 0.15, A.h, C.hutGrey, DOORS.annexPart));
  // the nave's east wall's inner face is the wing's west wall; green oil-paint dado in the staff room
  for (const [a0, a1] of [[S.z0 + 0.4, AZ[0] - 0.15]]) {
    zone.box(AX1 - 0.03, AX1, 0.05, 1.4, a0, a1, C.leaf2, false, false);
    zone.box(AX0, AX0 + 0.03, 0.05, 1.4, a0, a1, C.leaf2, false, false);
  }
}

function tools(zone, L) {   // tool room: shelves and benches, lockers
  shelves(zone, L, -73.6, WZ[0] - 0.5, Math.PI, 3);   // against the wall to the forge; each row starts at its east end
  shelves(zone, L, -62.9, WZ[0] - 0.5, Math.PI, 3);
  benchAt(zone, L, -75.5, 111.5, 0); benchAt(zone, L, -63.5, 111.5, 0);
  for (let i = 0; i < 3; i++) zone.box(-58.2 - i * 0.6, -57.7 - i * 0.6, 0.05, 1.9, 107, 107.5, C.steel, true);   // tool lockers
  drumAt(zone, L, -77.8, 114.8); drumAt(zone, L, -77.8, 114.0);
  zone.box(-62.0, -60.5, 0.05, 0.9, 114.2, 115.2, C.wood, true);                                // a crate
  hangLamps(zone, [{ x: -72, z: 111, top: 6.6, drop: 1.8, pool: 3.6 }, { x: -63, z: 111, top: 6.6, drop: 1.8, pool: 3.6 }]);
}

function forge(zone, L) {   // forge and welding
  const fx = -70.5, fz = 122;
  zone.box(fx - 1.0, fx + 1.0, 0.05, 0.85, fz - 1.0, fz + 1.0, C.brick, true);               // the hearth
  zone.box(fx - 0.9, fx + 0.9, 2.3, 2.7, fz - 0.9, fz + 0.9, C.steel, false, false);         // the hood
  zone.box(fx - 0.6, fx + 0.6, 2.7, 3.0, fz - 0.6, fz + 0.6, C.steel, false, false);
  const em = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.04, 0.9), emberMat);
  em.position.set(fx, 0.87, fz); em.userData.noMerge = true; zone.group.add(em);               // dull embers: a fake glow, no light
  const pool = new THREE.Mesh(new THREE.CircleGeometry(2.2, 14).rotateX(-Math.PI / 2), emberPool);
  pool.position.set(fx, 0.09, fz); pool.userData.noMerge = true; zone.group.add(pool);
  zone.box(-73.6, -72.8, 0.05, 0.7, 120.0, 120.5, C.wood, false, false);                       // anvil on a block
  zone.box(-73.9, -72.5, 0.7, 0.95, 119.9, 120.6, C.steel, true);
  zone.box(-68.6, -67.0, 0.05, 0.6, 118.8, 120.2, C.steel, true);                              // quench trough
  zone.box(-68.5, -67.1, 0.55, 0.6, 118.9, 120.1, C.water, false, false);
  zone.box(-66.0, -63.4, 0.7, 0.85, 123.8, 125.4, C.rail, true);                               // the welding table
  for (const [x, z] of [[-65.9, 123.9], [-63.5, 123.9], [-65.9, 125.3], [-63.5, 125.3]]) zone.box(x - 0.05, x + 0.05, 0.05, 0.7, z - 0.05, z + 0.05, C.steel, false, false);
  bottleAt(L, -62.6, 126.9); bottleAt(L, -62.2, 127.2); bottleAt(L, -78.0, 126.8);
  benchAt(zone, L, -77.3, 123.5, Math.PI / 2); benchAt(zone, L, -77.3, 118.5, Math.PI / 2);
  drumAt(zone, L, -60.0, 117.5);
  hangLamps(zone, [{ x: -69, z: 125.5, top: 6.6, drop: 1.8, pool: 3.6 }, { x: -63, z: 120, top: 6.6, drop: 1.8, pool: 3.2 }]);
}

function machineShop(zone, L) {   // lathes in two rows, a line shaft overhead
  const row = (z, xs, ry) => xs.forEach((x) => { L.lathe.push({ x, z, ry }); solid(zone, x - 1.3, x + 1.3, 1.9, z - 0.6, z + 0.6); });
  row(131.5, [-74.5, -70.4, -66.3, -62.2, -59.4].slice(0, 4), 0);
  row(137.5, [-74.5, -70.4, -66.3, -62.2], 0);
  zone.box(-78.5, -57.6, 4.3, 4.45, 134.3, 134.45, C.steel, false, false);                       // the line shaft over the aisle
  for (let x = -76; x < -58; x += 4.1) zone.box(x - 0.25, x + 0.25, 4.0, 4.7, 134.2, 134.55, C.steel, false, false);
  benchAt(zone, L, -77.6, 139.6, 0);
  drumAt(zone, L, -58.2, 129.5); drumAt(zone, L, -58.2, 130.3);
  hangLamps(zone, [[-72, 134.5], [-65, 134.5], [-60, 134.5], [-72, 140], [-64, 140]].map(([x, z]) => ({ x, z, top: 6.6, drop: 1.8, pool: 3.6 })));
}

function electricShop(zone, L) {   // winding, motors on the floor, and the marked bench for the traction motor
  const bx = -67, bz = 146.5;
  zone.box(bx - 1.3, bx + 1.3, 0.05, 0.9, bz - 0.7, bz + 0.7, C.steel, true);                // the heavy bench for the traction motor
  zone.box(bx - 1.1, bx + 1.1, 0.9, 0.95, bz - 0.5, bz + 0.5, C.rail, false, false);
  zone.box(bx - 2.1, bx + 2.1, 0.06, 0.07, bz - 1.2, bz - 1.14, C.yellow, false, false);     // a painted outline on the floor
  zone.box(bx - 2.1, bx + 2.1, 0.06, 0.07, bz + 1.14, bz + 1.2, C.yellow, false, false);
  zone.box(bx - 1.9, bx + 1.9, 4.3, 4.5, bz - 0.15, bz + 0.15, C.steel, false, false);        // a monorail with a chain block over it
  zone.box(bx - 0.05, bx + 0.05, 3.3, 4.3, bz - 0.05, bz + 0.05, C.steel, false, false);
  L.motor.push({ x: -74.5, z: 148, ry: 0.2 }, { x: -60.5, z: 149.2, ry: -0.3 }, { x: -73.5, z: 144, ry: 0 });
  solid(zone, -75.8, -73.2, 1.3, 147.2, 148.8); solid(zone, -61.8, -59.2, 1.3, 148.4, 150.0); solid(zone, -74.8, -72.2, 1.3, 143.4, 144.6);
  benchAt(zone, L, -77.3, 142.2, Math.PI / 2); benchAt(zone, L, -77.3, 144.0, Math.PI / 2);
  benchAt(zone, L, -58.9, 143.3, Math.PI / 2);
  shelves(zone, L, -60.5, 151.3, Math.PI, 2);
  shelves(zone, L, -77.2, 151.3, Math.PI, 1);
  // coil spools of copper on a rack against the east wall
  zone.box(-58.5, -57.5, 0.05, 1.5, 148.5, 151.2, C.steel, false, false);
  const coils = [];
  for (let i = 0; i < 3; i++) for (let j = 0; j < 2; j++) coils.push({ x: -58.0, y: 0.55 + j * 0.6, z: 149.2 + i * 0.85, sx: 1, sy: 1, sz: 1 });
  zone.instances(new THREE.CylinderGeometry(0.3, 0.3, 0.3, 9), C.copper, coils, false);
  solid(zone, -58.5, -57.5, 1.5, 148.5, 151.2);
  hangLamps(zone, [{ x: -70, z: 144, top: 6.6, drop: 1.8, pool: 3.8 }, { x: -62.5, z: 147, top: 6.6, drop: 1.8, pool: 3.6 }]);
}

function annex(zone, L) {
  // staff room
  zone.box(-56.4, -54.9, 0.05, 0.8, 112.5, 114.0, C.wood, true);                              // the table, against the west wall
  zone.box(-56.4, -54.9, 0.05, 0.45, 111.6, 112.1, C.wood, true); zone.box(-56.4, -54.9, 0.05, 0.45, 114.4, 114.9, C.wood, true);
  zone.box(-56.5, -55.8, 0.05, 0.9, 107.0, 107.6, C.steel, true);                             // the little iron stove
  zone.box(-56.3, -56.1, 0.9, 3.8, 107.2, 107.4, C.steel, false, false);
  for (let i = 0; i < 3; i++) zone.box(-52.9, -52.45, 0.05, 1.9, 113.6 + i * 0.55, 114.1 + i * 0.55, C.steel, true);   // lockers
  zone.box(-55.8, -55.4, 0.8, 0.95, 112.9, 113.3, C.rust, false, false);                      // a kettle
  hangLamps(zone, [{ x: -54.5, z: 113.2, top: 4.0, drop: 0.5, pool: 2.6 }]);   // over the aisle
  // compressors
  L.compressor.push({ x: -55.2, z: 120.6, ry: 0 }, { x: -55.2, z: 126.4, ry: 0 });   // against the west wall, the aisle stays on the east side
  solid(zone, -56.4, -54.0, 2.1, 119.9, 121.3); solid(zone, -56.4, -54.0, 2.1, 125.7, 127.1);
  zone.box(-56.6, -56.4, 2.4, 2.6, 119, 129, C.green, false, false);                           // a pipe along the wall
  zone.box(-56.4, -55.9, 0.05, 1.6, 128.2, 129.2, C.steel, true);                              // the switch cabinet
  hangLamps(zone, [{ x: -54.5, z: 123.5, top: 4.0, drop: 0.5, pool: 2.6 }]);
  // store: shelves on both sides, crates at the back
  shelves(zone, L, -56.0, 144.9, Math.PI / 2, 4);                    // west wall, front +x, running south from the door at z 146
  shelves(zone, L, -52.85, 131.3, -Math.PI / 2, 7);                   // east wall, front -x (starts at the door's south side)
  for (const [x, z, h] of [[-55.0, 150.5, 0.9], [-53.6, 150.3, 1.3], [-55.0, 149.3, 0.6]]) zone.box(x - 0.5, x + 0.5, 0.05, h, z - 0.5, z + 0.5, C.wood, true);
  hangLamps(zone, [{ x: -54.5, z: 136, top: 4.0, drop: 0.5, pool: 2.6 }, { x: -54.5, z: 145, top: 4.0, drop: 0.5, pool: 2.6 }]);
}

export function buildRoomsInside(zone) {
  const L = { shelf: [], lathe: [], bench: [], drum: [], bottle: [], motor: [], compressor: [] };
  walls(zone);
  tools(zone, L); forge(zone, L); machineShop(zone, L); electricShop(zone, L); annex(zone, L);
  place(zone, shelf(), L.shelf);
  place(zone, lathe(), L.lathe, true);
  place(zone, bench(), L.bench);
  place(zone, drum(), L.drum);
  place(zone, bottle(), L.bottle);
  place(zone, motor(), L.motor, true);
  place(zone, compressor(), L.compressor, true);
}
