// The locomotive skeleton on old3 (#313): a plate frame on four drivers, the boiler gone (only bent ribs and a rusty
// smokebox drum left), a gutted cab with one wall fallen, the bits lying round it. x0 is the front, x1 the cab end.
import * as THREE from 'three';
import { BUILD_COLORS as C } from '../../data/depot2.js';
import { mat as zoneMat } from './kit.js';

const DARK = 0x3e3022;
const GAUGE_HALF = 0.76;

export function buildLoco(zone, { x0, x1, z }, r) {
  const L = x1 - x0, cab0 = x1 - 3.6;
  // Frame: two plate beams between the wheels, cross beams, the running board on top.
  for (const s of [-1, 1]) zone.box(x0, x1, 0.95, 1.45, z + s * 0.55 - 0.08, z + s * 0.55 + 0.08, C.rust, false);
  for (let x = x0 + 0.6; x < x1; x += 2.6) zone.box(x, x + 0.25, 0.95, 1.35, z - 0.6, z + 0.6, C.steel, false, false);
  zone.box(x0 + 1.5, cab0, 1.45, 1.55, z - 1.25, z - 0.5, DARK, false);        // the running board, gone on the +z side
  zone.box(x0 + 1.5, x0 + 6, 1.45, 1.55, z + 0.5, z + 1.25, DARK, false);
  zone.box(x0, x0 + 0.3, 0.9, 1.6, z - 1.3, z + 1.3, C.rust, false);          // buffer beam
  for (const s of [-1, 1]) zone.box(x0 - 0.35, x0, 1.15, 1.45, z + s * 0.9 - 0.14, z + s * 0.9 + 0.14, C.steel, false, false);
  // Smokebox drum with its door gone (a black hole), a hanging ring, and bent boiler ribs behind it.
  const drum = new THREE.Mesh(new THREE.CylinderGeometry(0.95, 0.95, 1.9, 10), zoneMat(C.rust));
  drum.rotation.z = Math.PI / 2; drum.position.set(x0 + 1.25, 2.45, z); drum.castShadow = true; zone.group.add(drum);
  const hole = new THREE.Mesh(new THREE.CylinderGeometry(0.7, 0.7, 0.06, 10), zoneMat(C.coal));
  hole.rotation.z = Math.PI / 2; hole.position.set(x0 + 0.27, 2.45, z); zone.group.add(hole);
  const ribGeo = new THREE.TorusGeometry(0.95, 0.055, 4, 10, Math.PI);
  ribGeo.rotateZ(0); ribGeo.rotateY(Math.PI / 2);
  [3.4, 5.6, 7.8, 10.2].forEach((dx, i) => {
    const rib = new THREE.Mesh(i === 2 ? new THREE.TorusGeometry(0.95, 0.055, 4, 5, Math.PI * 0.55).rotateY(Math.PI / 2) : ribGeo, zoneMat(i % 2 ? C.steel : DARK));
    rib.position.set(x0 + dx, 1.55, z); if (i === 3) rib.rotation.x = 0.35; // one bent over
    rib.castShadow = true; zone.group.add(rib);
  });
  // Cab: floor, back sheet with a window hole, one side standing with a window, the other fallen in.
  zone.box(cab0, x1, 1.45, 1.6, z - 1.3, z + 1.3, C.rust, false);
  zone.box(x1 - 0.12, x1, 1.6, 2.5, z - 1.3, z + 1.3, C.rust, false);          // back sheet, lower
  zone.box(x1 - 0.12, x1, 3.3, 4.2, z - 1.3, z + 1.3, C.rust, false);
  zone.box(x1 - 0.12, x1, 2.5, 3.3, z - 1.3, z - 0.6, C.rust, false);          // window beside the middle
  zone.box(x1 - 0.12, x1, 2.5, 3.3, z + 0.5, z + 1.3, C.rust, false);
  zone.box(cab0, x1, 1.6, 2.4, z - 1.3, z - 1.2, C.rust, false);               // standing side: sill, two posts, a lintel
  zone.box(cab0, cab0 + 0.4, 2.4, 4.2, z - 1.3, z - 1.2, C.rust, false);
  zone.box(x1 - 0.4, x1, 2.4, 4.2, z - 1.3, z - 1.2, C.rust, false);
  zone.box(cab0, x1, 3.8, 4.2, z - 1.3, z - 1.2, C.rust, false);
  zone.box(cab0, x1 - 1.4, 1.6, 2.2, z + 1.2, z + 1.3, DARK, false);          // the other side: only a stump
  const fallen = zone.box(0, 1, 0, 1, 0, 1, C.rust, false);                    // its upper sheet, fallen against the frame
  fallen.scale.set(2.6, 0.08, 1.5); fallen.position.set(cab0 + 1.4, 1.1, z + 1.9); fallen.rotation.set(0.45, 0, 0);
  for (const dx of [0.8, 2.2]) zone.box(cab0 + dx, cab0 + dx + 0.1, 3.9, 4.25, z - 1.3, z + 1.3, DARK, false, false); // two roof ribs, no roof
  zone.box(cab0 + 0.2, cab0 + 1.0, 1.6, 1.95, z + 0.2, z + 0.9, C.steel, false, false);  // a gutted firebox stub
  for (const dz of [-0.7, -0.3]) zone.box(cab0 + 0.2 + dz * 0.2, cab0 + 0.3 + dz * 0.2, 1.6, 3.0, z + dz - 0.04, z + dz + 0.04, C.steel, false, false); // pipes standing up
  zone.box(x1, x1 + 1.6, 1.15, 1.3, z - 0.12, z + 0.12, C.steel, false, false); // the drawbar, ends in nothing
  // Wheels: four drivers (big discs, a hub, an axle) and rods lying along them.
  const xs = [x0 + 3.6, x0 + 6.2, x0 + 8.8, x1 - 5.6].filter((x) => x < cab0 - 0.5);
  const disc = new THREE.CylinderGeometry(0.66, 0.66, 0.14, 12).rotateX(Math.PI / 2);
  const hub = new THREE.CylinderGeometry(0.22, 0.22, 0.2, 8).rotateX(Math.PI / 2);
  const wheels = [], hubs = [], axles = [];
  for (const x of xs) {
    axles.push({ x, y: 0.66, z, sx: 1, sy: 1, sz: 1 });
    for (const s of [-1, 1]) { wheels.push({ x, y: 0.66, z: z + s * GAUGE_HALF }); hubs.push({ x, y: 0.66, z: z + s * (GAUGE_HALF + 0.02) }); }
  }
  zone.instances(disc, C.coal, wheels, true);
  zone.instances(hub, C.rust, hubs);
  zone.instances(new THREE.CylinderGeometry(0.09, 0.09, 1.8, 6).rotateX(Math.PI / 2), C.steel, axles);
  for (const s of [-1, 1]) zone.box(xs[0], xs[xs.length - 1], 0.55, 0.7, z + s * (GAUGE_HALF + 0.14) - 0.04, z + s * (GAUGE_HALF + 0.14) + 0.04, C.steel, false, false); // side rods
  // Collision: frame and board (crawl under from the floor gap up), the drum, the cab.
  zone.wall(x0, x1, 0.85, 1.9, z - 1.3, z + 1.3);
  zone.wall(x0, x0 + 2.2, 0.85, 3.5, z - 1.0, z + 1.0);
  zone.wall(cab0, x1, 0.85, 4.2, z - 1.3, z + 1.3);

  // Parts lying round it (not solid: low enough to step over): rods, plates, a fallen chimney, pipes, a spring.
  const rods = [], plates = [], pipes = [];
  for (let i = 0; i < 7; i++) rods.push({ x: x0 - 3 + r() * 24, y: 0.07, z: z + (r() < 0.5 ? -1 : 1) * (2.2 + r() * 4), ry: r() * 3.1, sx: 2 + r() * 2, sy: 0.14, sz: 0.2 });
  for (let i = 0; i < 9; i++) plates.push({ x: x0 - 3 + r() * 24, y: 0.05 + r() * 0.1, z: z + (r() < 0.5 ? -1 : 1) * (2.4 + r() * 5), ry: r() * 3.1, sx: 0.8 + r() * 1.0, sy: 0.1, sz: 0.6 + r() * 0.8 });
  for (let i = 0; i < 4; i++) pipes.push({ x: x0 + 2 + r() * 14, y: 0.14, z: z + (i % 2 ? -1 : 1) * (2.4 + r() * 2), ry: r() * 3.1 });
  pipes.push({ x: x0 - 2.2, y: 0.3, z: z - 3.6, ry: 0.5, sx: 1.6, sy: 1.2, sz: 1.6 }); // the chimney, fallen over
  zone.instances(unit(), C.steel, rods);
  zone.instances(unit(), C.rust, plates);
  zone.instances(new THREE.CylinderGeometry(0.14, 0.14, 2.8, 6).rotateZ(Math.PI / 2), C.rust, pipes);
}

const unit = () => new THREE.BoxGeometry(1, 1, 1);
