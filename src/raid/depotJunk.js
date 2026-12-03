// Junk lying round the goods yard: 200-litre oil drums (standing, lying, dented, with
// black oil stains under them), plank crates (one burst open), heaps of rusty scrap
// (bent pipes, corrugated sheet, beam ends, a wheel rim, a radiator) and a broken bicycle
// (bent front wheel, no saddle, the chain hanging). All boxes and cylinders, flat colours
// from the palette, nothing branded.
import * as THREE from 'three';
import { rng, rustyPaintTexture } from './depotTextures.js';

const COL = {
  rust: 0x5a3a26, steel: 0x2b2d27, black: 0x1e1d1b, wood: 0x4a3f2e, woodLight: 0x5a4632,
  straw: 0x7a6c44, oil: 0x14160f, concrete: 0x8f8d84,
};
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);
const cyl = (r0, r1, h, m, seg = 10) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), typeof m === 'number' ? lambert(m) : m);

// Drum paint: faded guard green, faded blue-green, dark, all going to rust.
const DRUM_PAINT = ['#4a4f3f', '#5e7470', '#2b2d27', '#5a3a26'];
const drumMats = new Map();
function drumMat(i) {
  if (!drumMats.has(i)) drumMats.set(i, new THREE.MeshLambertMaterial({ map: rustyPaintTexture(DRUM_PAINT[i], 300 + i, { amount: 1.5 }) }));
  return drumMats.get(i);
}

function oilStain(r, x, z, s) {
  const m = new THREE.Mesh(new THREE.CircleGeometry(s, 9), lambert(COL.oil, { transparent: true, opacity: 0.75 }));
  m.rotation.x = -Math.PI / 2;
  m.scale.set(1, 0.6 + r() * 0.5, 1);
  m.position.set(x, 0.015, z);
  return m;
}

/** A 200 l drum: ribs, a lid with a bung; lying = on its side, rolled to angle `turn`. */
export function createDrum(seed, { lying = false, dent = 0 } = {}) {
  const g = new THREE.Group();
  const r = rng(seed);
  const mat = drumMat(Math.floor(r() * DRUM_PAINT.length));
  const body = new THREE.Group();
  body.add(at(cyl(0.29, 0.29, 0.88, mat, 14), 0, 0, 0));
  for (const y of [-0.22, 0.22]) body.add(at(cyl(0.3, 0.3, 0.035, COL.rust, 14), 0, y, 0));
  body.add(at(cyl(0.3, 0.3, 0.02, COL.steel, 14), 0, 0.445, 0));
  body.add(at(cyl(0.035, 0.035, 0.03, COL.black, 6), 0.15, 0.46, 0.05));
  if (dent) body.scale.set(1 - dent, 1, 1 + dent * 0.4);
  if (lying) {
    body.rotation.z = Math.PI / 2;
    body.position.y = 0.29;
  } else {
    body.position.y = 0.44;
  }
  g.add(body);
  return g;
}

/** A plank crate; burst: one side off and straw spilling. */
export function createCrate(seed, size = 1.0, { burst = false } = {}) {
  const g = new THREE.Group();
  const r = rng(seed);
  const wood = lambert(r() < 0.5 ? COL.wood : COL.woodLight), dark = lambert(COL.black);
  const s = size;
  if (!burst) {
    g.add(at(box(s, s, s, wood), 0, s / 2, 0));
  } else {
    // open on the front: floor, back, sides, a plank hanging
    g.add(at(box(s, 0.05, s, wood), 0, 0.03, 0));
    g.add(at(box(s, s, 0.05, wood), 0, s / 2, -s / 2));
    for (const x of [-1, 1]) g.add(at(box(0.05, s, s, wood), x * s / 2, s / 2, 0));
    const hang = box(s * 0.9, 0.12, 0.04, wood);
    hang.rotation.z = 0.7;
    g.add(at(hang, 0, s * 0.35, s / 2 + 0.05));
    g.add(at(box(s * 0.8, 0.25, s * 0.7, COL.straw), 0, 0.15, 0.05));
    g.add(at(box(0.7, 0.08, 0.5, COL.straw), 0.1, 0.04, s / 2 + 0.3));
  }
  // plank lines and corner battens
  if (!burst) for (const y of [0.33, 0.66]) g.add(at(box(s + 0.01, 0.02, s + 0.01, dark), 0, s * y, 0));
  for (const x of [-1, 1]) for (const z of [-1, 1]) {
    if (burst && z > 0) continue;
    g.add(at(box(0.08, s, 0.08, wood), x * (s / 2 - 0.02), s / 2, z * (s / 2 - 0.02)));
  }
  return g;
}

/** A heap of rusty scrap about `rad` metres across. */
export function createScrapHeap(seed, rad = 1.6) {
  const g = new THREE.Group();
  const r = rng(seed);
  const rust = lambert(COL.rust), steel = lambert(COL.steel);
  // the heap itself: a few low lumps of dirt and rust flakes, not a neat cone
  const dirt = lambert(0x2b2520);
  for (let i = 0; i < 4; i++) {
    const lump = new THREE.Mesh(new THREE.IcosahedronGeometry(rad * (0.45 + r() * 0.25), 0), i % 2 ? dirt : rust);
    lump.scale.set(1, 0.38 + r() * 0.15, 0.8 + r() * 0.3);
    lump.rotation.y = r() * 3;
    const a = r() * Math.PI * 2, d = r() * rad * 0.45;
    g.add(at(lump, Math.cos(a) * d, 0.02, Math.sin(a) * d));
  }
  const piece = (mesh, h) => {
    const a = r() * Math.PI * 2, d = r() * rad * 0.7;
    mesh.position.set(Math.cos(a) * d, h * (1 - d / rad) * 0.8 + 0.12, Math.sin(a) * d);
    mesh.rotation.set((r() - 0.5) * 1.6, r() * Math.PI, (r() - 0.5) * 1.6);
    g.add(mesh);
  };
  for (let i = 0; i < 7; i++) piece(cyl(0.05 + r() * 0.05, 0.05 + r() * 0.05, 1.2 + r() * 1.4, r() < 0.5 ? rust : steel, 7), rad * 0.45);   // pipes
  for (let i = 0; i < 3; i++) {                                                                                             // corrugated sheets
    const sheet = new THREE.Group();
    for (let k = 0; k < 6; k++) {
      const rib = box(0.16, 0.02, 1.6, rust);
      rib.rotation.z = k % 2 ? 0.5 : -0.5;
      sheet.add(at(rib, -0.55 + k * 0.22, 0, 0));
    }
    piece(sheet, rad * 0.4);
  }
  for (let i = 0; i < 2; i++) {                                                                                             // I-beam ends
    const beam = new THREE.Group();
    const L = 1.0 + r() * 1.2;
    beam.add(at(box(0.24, 0.03, L, steel), 0, 0.12, 0), at(box(0.24, 0.03, L, steel), 0, -0.12, 0), at(box(0.03, 0.24, L, steel), 0, 0, 0));
    piece(beam, rad * 0.35);
  }
  const rim = new THREE.Mesh(new THREE.TorusGeometry(0.42, 0.06, 5, 12), rust);                                            // a wheel rim
  piece(rim, rad * 0.4);
  const radiator = new THREE.Group();                                                                                       // an old radiator
  for (let k = 0; k < 8; k++) radiator.add(at(box(0.07, 0.6, 0.2, steel), k * 0.09, 0, 0));
  piece(radiator, rad * 0.35);
  return g;
}

/** A broken bicycle lying on its side (or leaning): rusty frame, bent front wheel, no saddle. */
export function createBrokenBike(seed = 3) {
  const g = new THREE.Group();
  const r = rng(seed);
  const frameM = lambert(COL.rust), steel = lambert(COL.steel), tyre = lambert(COL.black);
  // built standing in its own x (front +x) / y plane, then laid down
  const bike = new THREE.Group();
  const tube = (x0, y0, x1, y1, rad = 0.025, m = frameM) => {
    const len = Math.hypot(x1 - x0, y1 - y0);
    const t = cyl(rad, rad, len, m, 6);
    t.position.set((x0 + x1) / 2, (y0 + y1) / 2, 0);
    t.rotation.z = Math.atan2(x0 - x1, y1 - y0);
    bike.add(t);
  };
  const rear = [-0.55, 0.36], bb = [0, 0.32], seat = [-0.15, 0.85], head = [0.5, 0.88], front = [0.6, 0.36];
  tube(...rear, ...bb); tube(...rear, ...seat); tube(...bb, ...seat); tube(...bb, ...head); tube(...seat, ...head);
  tube(head[0], head[1], front[0], front[1], 0.022, steel);       // the fork
  tube(seat[0], seat[1], seat[0] - 0.03, seat[1] + 0.12, 0.018, steel);   // seat post, no saddle
  tube(head[0], head[1], head[0] - 0.05, head[1] + 0.2, 0.02, steel);     // stem
  const bar = cyl(0.018, 0.018, 0.55, steel, 6);                  // handlebar, twisted
  bar.rotation.set(Math.PI / 2, 0, 0.5);
  bike.add(at(bar, head[0] - 0.05, head[1] + 0.2, 0));
  // wheels: the rear is fine but has lost most spokes, the front is bent into a taco
  const wheelAt = ([x, y], bent) => {
    const w = new THREE.Group();
    w.position.set(x, y, 0);
    w.add(new THREE.Mesh(new THREE.TorusGeometry(0.34, 0.025, 4, 18), tyre));
    for (let k = 0; k < (bent ? 3 : 5); k++) {
      const sp = cyl(0.006, 0.006, 0.66, steel, 3);
      sp.rotation.z = r() * Math.PI;
      w.add(sp);
    }
    if (bent) { w.scale.set(1, 0.82, 1); w.rotation.set(0.35, 0.3, 0); }
    bike.add(w);
  };
  wheelAt(rear, false);
  wheelAt(front, true);
  // the chain, hanging off in a loop
  const chain = new THREE.Mesh(new THREE.TorusGeometry(0.2, 0.012, 3, 12), steel);
  chain.scale.set(1.5, 0.5, 1);
  bike.add(at(chain, -0.28, 0.22, 0.04));
  bike.add(at(cyl(0.09, 0.09, 0.03, steel, 10), 0, 0.32, 0.03));   // chainring (rotated below)
  bike.children[bike.children.length - 1].rotation.x = Math.PI / 2;
  // lying on its side in the weeds, a little tilted
  bike.rotation.set(Math.PI / 2 - 0.12, 0, 0);
  bike.position.y = 0.06;
  g.add(bike);
  return g;
}

/**
 * Scatter the yard's junk. spots: [{ kind, x, z, turn, seed, ... }].
 * Returns { group, colliders (Box3), sightBoxes, navBoxes } for the bigger things.
 */
export function placeJunk(spots) {
  const group = new THREE.Group();
  const colliders = [], sightBoxes = [], navBoxes = [];
  const r = rng(909);
  for (const s of spots) {
    let obj, solid = true, nav = false, tall = true;
    if (s.kind === 'drum') {
      obj = createDrum(s.seed, s);
      tall = false;
      if (r() < 0.6) group.add(oilStain(r, s.x + (r() - 0.5) * 0.4, s.z + (r() - 0.5) * 0.4, 0.35 + r() * 0.4));
    } else if (s.kind === 'crate') {
      obj = createCrate(s.seed, s.size ?? 1, s);
      if (s.stackOn) obj.position.y = s.stackOn;
      tall = (s.size ?? 1) + (s.stackOn ?? 0) > 1.3;
    } else if (s.kind === 'scrap') {
      obj = createScrapHeap(s.seed, s.rad ?? 1.6);
      nav = true;
    } else if (s.kind === 'bike') {
      obj = createBrokenBike(s.seed);
      solid = false;
    } else continue;
    obj.position.x = s.x;
    obj.position.z = s.z;
    obj.rotation.y = s.turn ?? 0;
    group.add(obj);
    if (!solid) continue;
    obj.updateMatrixWorld(true);
    const b = new THREE.Box3().setFromObject(obj);
    if (s.kind === 'scrap') b.expandByScalar(-0.25);     // its outer pieces stick out thin
    b.min.y = 0;
    colliders.push(b);
    const flat = { x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z };
    if (tall || nav) sightBoxes.push(flat);
    if (nav || s.nav) navBoxes.push(flat);
  }
  return { group, colliders, sightBoxes, navBoxes };
}
