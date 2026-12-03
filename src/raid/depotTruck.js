// A dead Soviet lorry behind the goods shed, in the style of a ZIL-130 (no badge, no
// name: moodboard rule, no real brands): the wide front with its pale grille and round
// headlamps in the wings, a rounded cab, a wooden dropside bed. Faded blue-green paint
// eaten by rust, flat tyres sunk into the dirt, one lamp gone, a cracked windscreen,
// a side board hanging open, weeds through the wheels.
//
// Built along local z (front towards +z), standing on the ground.
import * as THREE from 'three';
import { rng, rustyPaintTexture } from './depotTextures.js';

const COL = {
  paint: '#5e7470', grille: 0xcdb98a, black: 0x1e1d1b, steel: 0x2b2d27, rust: 0x5a3a26,
  tyre: 0x171514, glass: 0x2a3236, wood: 0x6a6458, woodDark: 0x4a463e, weed: 0x4a4f3f, moss: 0x8a9174,
};
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);
const cyl = (r0, r1, h, m, seg = 12) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), typeof m === 'number' ? lambert(m) : m);

export function createTruck(seed = 130) {
  const g = new THREE.Group();
  const r = rng(seed);
  const paint = new THREE.MeshLambertMaterial({ map: rustyPaintTexture(COL.paint, seed, { amount: 1.6 }) });
  const steel = lambert(COL.steel), black = lambert(COL.black);
  const SINK = 0.06;          // flat tyres: the whole thing sits a little low

  // chassis
  for (const x of [-0.45, 0.45]) g.add(at(box(0.12, 0.2, 6.4, black), x, 0.75 - SINK, -0.4));
  // wheels: singles at the front, doubles at the back, squashed flat
  const tyre = lambert(COL.tyre), hub = lambert(COL.rust);
  const wheelAt = (x, z) => {
    const t = cyl(0.5, 0.5, 0.3, tyre, 14);
    t.rotation.z = Math.PI / 2;
    t.scale.set(1, 1, 0.86);                       // the flat bottom
    g.add(at(t, x, 0.43, z));
    const h = cyl(0.26, 0.26, 0.32, hub, 8);
    h.rotation.z = Math.PI / 2;
    g.add(at(h, x, 0.43, z));
  };
  for (const s of [-1, 1]) {
    wheelAt(s * 0.95, 1.95);
    wheelAt(s * 0.88, -2.2);
    wheelAt(s * 1.2, -2.2);
  }

  // the front: wide wings, a pale grille, a bumper; the hood slopes down to it
  const FZ = 2.95;
  g.add(at(box(2.3, 0.75, 1.2, paint), 0, 1.25 - SINK, 2.35));                // wings and nose
  g.add(at(box(1.5, 0.35, 1.25, paint), 0, 1.75 - SINK, 2.2));                // the hood top
  const hoodSlope = box(1.5, 0.08, 0.5, paint);
  hoodSlope.rotation.x = 0.5;
  g.add(at(hoodSlope, 0, 1.85 - SINK, 2.85));
  g.add(at(box(1.35, 0.55, 0.05, lambert(COL.grille)), 0, 1.3 - SINK, FZ));
  for (let i = 0; i < 6; i++) g.add(at(box(1.25, 0.03, 0.04, black), 0, 1.08 + i * 0.09 - SINK, FZ + 0.02));
  g.add(at(box(2.4, 0.18, 0.15, COL.rust), 0, 0.82 - SINK, FZ + 0.12));        // bumper
  for (const s of [-1, 1]) {
    // headlamps in the wings; the left one is a hole with no glass
    const rim = cyl(0.15, 0.15, 0.06, COL.grille, 10);
    rim.rotation.x = Math.PI / 2;
    g.add(at(rim, s * 0.85, 1.38 - SINK, FZ + 0.01));
    const lens = cyl(0.11, 0.11, 0.03, s < 0 ? black : lambert(0x6a6a5e), 10);
    lens.rotation.x = Math.PI / 2;
    g.add(at(lens, s * 0.85, 1.38 - SINK, FZ + 0.04));
    // wheel arches
    g.add(at(box(0.22, 0.55, 1.15, paint), s * 1.05, 0.95 - SINK, 2.0));
  }

  // the cab: rounded roof, split windscreen (one side cracked), doors
  const CZ = 0.95;
  g.add(at(box(2.2, 1.3, 1.6, paint), 0, 2.0 - SINK, CZ));
  g.add(at(box(2.0, 0.14, 1.5, paint), 0, 2.72 - SINK, CZ));
  g.add(at(box(1.7, 0.08, 1.3, paint), 0, 2.81 - SINK, CZ));
  const glass = new THREE.MeshLambertMaterial({ color: COL.glass, flatShading: true, transparent: true, opacity: 0.85 });
  for (const s of [-1, 1]) {
    const ws = box(0.9, 0.62, 0.03, glass);
    ws.rotation.x = -0.18;
    g.add(at(ws, s * 0.48, 2.3 - SINK, CZ + 0.81));
    g.add(at(box(0.03, 0.5, 0.85, glass), s * 1.11, 2.3 - SINK, CZ + 0.15));   // side windows
    g.add(at(box(0.02, 1.0, 0.02, black), s * 1.11, 1.75 - SINK, CZ - 0.6));   // door seam
    g.add(at(box(0.05, 0.04, 0.18, COL.rust), s * 1.12, 1.95 - SINK, CZ - 0.4)); // handle
    g.add(at(box(0.05, 0.3, 0.2, steel), s * 1.25, 2.4 - SINK, CZ + 0.7));     // mirror arm
  }
  // cracks on the right pane: thin pale lines
  for (let i = 0; i < 4; i++) {
    const c = box(0.4 + r() * 0.3, 0.008, 0.005, lambert(0xa7adaf));
    c.rotation.z = r() * Math.PI;
    c.rotation.x = -0.18;
    g.add(at(c, -0.5 + (r() - 0.5) * 0.2, 2.32 - SINK, CZ + 0.84));
  }
  g.add(at(box(2.0, 0.05, 0.08, black), 0, 2.62 - SINK, CZ + 0.8));
  // the cab's step and the fuel tank
  for (const s of [-1, 1]) g.add(at(box(0.3, 0.05, 0.45, steel), s * 1.15, 0.9 - SINK, CZ + 0.15));
  const tank = cyl(0.27, 0.27, 1.1, paint, 10);
  tank.rotation.x = Math.PI / 2;
  g.add(at(tank, 0.82, 0.85 - SINK, -0.6));

  // the bed: weathered planks, dropsides, one side hanging open, a missing board
  const BZ0 = -3.6, BZ1 = 0.0, BW = 2.4;
  const wood = lambert(COL.wood), woodDark = lambert(COL.woodDark);
  for (let i = 0; i < 9; i++) {
    if (i === 5) continue;                                  // a board gone: you see the frame
    g.add(at(box(0.26, 0.05, BZ1 - BZ0, i % 3 ? wood : woodDark), -BW / 2 + 0.13 + i * 0.268, 1.0 - SINK, (BZ0 + BZ1) / 2));
  }
  g.add(at(box(BW, 0.5, 0.06, wood), 0, 1.28 - SINK, BZ1));          // front board
  g.add(at(box(BW, 0.5, 0.06, wood), 0, 1.28 - SINK, BZ0));          // tailboard
  g.add(at(box(0.06, 0.5, BZ1 - BZ0, wood), BW / 2, 1.28 - SINK, (BZ0 + BZ1) / 2)); // right side up
  const drop = new THREE.Group();                                   // left side dropped open
  drop.position.set(-BW / 2, 1.03 - SINK, (BZ0 + BZ1) / 2);
  drop.rotation.z = -1.35;
  drop.add(at(box(0.06, 0.5, BZ1 - BZ0, woodDark), 0, -0.25, 0));
  g.add(drop);
  for (const s of [-1, 1]) for (const z of [BZ0 + 0.2, BZ1 - 0.2]) g.add(at(box(0.08, 0.5, 0.08, steel), s * (BW / 2 + 0.02), 1.28 - SINK, z));
  // leaves and dirt collected in the bed, a rusty spare wheel behind the cab
  g.add(at(box(BW - 0.2, 0.03, 1.4, lambert(COL.rust)), 0, 1.04 - SINK, -2.6));
  const spare = cyl(0.48, 0.48, 0.28, tyre, 12);
  spare.rotation.x = 0.2;
  g.add(at(spare, 0, 1.6 - SINK, -0.25));

  // weeds coming up through the wheels and round the truck
  const weed = new THREE.InstancedMesh(new THREE.ConeGeometry(0.14, 0.5, 4), lambert(COL.weed), 26);
  const m = new THREE.Matrix4();
  for (let i = 0; i < 26; i++) {
    const s = 0.5 + r() * 0.9;
    m.makeScale(s, s, s);
    m.setPosition((r() - 0.5) * 3.2, 0.2 * s, -4 + r() * 7.5);
    weed.setMatrixAt(i, m);
  }
  g.add(weed);
  return { group: g, halfWidth: 1.3, front: FZ + 0.2, back: BZ0 - 0.1 };
}
