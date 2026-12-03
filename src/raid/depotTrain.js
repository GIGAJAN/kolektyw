// The siding and what stands on it: a rusting little three-axle diesel shunter (modelled
// on the Soviet TGM23 type: a long low hood, the cab at one end, coupling rods on the
// wheels, warning stripes on the buffer beams) and old covered goods wagons, oxide red,
// sprayed with graffiti years ago. Nothing moves: they died here.
//
// All vehicles are built along their local z axis (front towards +z), standing on rails
// at y = 0 with Russian gauge (1520 mm).
import * as THREE from 'three';
import { rng, wagonSideTexture, rustyPaintTexture, toTexture } from './depotTextures.js';

const GAUGE = 1.52;
const COL = {
  rail: 0x4a4338, sleeper: 0x332c24, ballast: 0x3a3d36, weed: 0x4a4f3f,
  black: 0x1e1d1b, steel: 0x2b2d27, rust: 0x5a3a26, red: 0x8a4a35,
  green: '#3f5a4a', stripe: 0xb39a4a, glass: 0x1a1f22, cream: 0xe8dfc8,
  oxide: 0x6e3b2c, oxideDark: 0x5c3124, roof: 0x5f5d56,
};
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);
const cyl = (r0, r1, h, m, seg = 10) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), typeof m === 'number' ? lambert(m) : m);

function wheel(r, mat) {
  const w = cyl(r, r, 0.13, mat, 14);
  w.rotation.z = Math.PI / 2;
  return w;
}

// Yellow and black diagonal warning stripes for the buffer beams, faded.
let stripeTex = null;
function stripes() {
  if (stripeTex) return stripeTex;
  const c = document.createElement('canvas');
  c.width = 64; c.height = 16;
  const g = c.getContext('2d');
  g.fillStyle = '#b39a4a'; g.fillRect(0, 0, 64, 16);
  g.fillStyle = '#1e1d1b';
  for (let x = -16; x < 64; x += 12) { g.beginPath(); g.moveTo(x, 16); g.lineTo(x + 6, 16); g.lineTo(x + 22, 0); g.lineTo(x + 16, 0); g.fill(); }
  g.fillStyle = 'rgba(90,58,38,0.35)'; g.fillRect(0, 10, 64, 6);
  stripeTex = toTexture(c);
  return stripeTex;
}

function buffers(group, z, dir) {
  for (const x of [-0.88, 0.88]) {
    const b = cyl(0.17, 0.17, 0.36, COL.steel, 10);
    b.rotation.x = Math.PI / 2;
    group.add(at(b, x, 1.05, z + dir * 0.18));
    const head = cyl(0.21, 0.21, 0.05, COL.rust, 10);
    head.rotation.x = Math.PI / 2;
    group.add(at(head, x, 1.05, z + dir * 0.38));
  }
  group.add(at(box(0.25, 0.25, 0.35, COL.black), 0, 1.0, z + dir * 0.2));        // automatic coupler
}

// ---- the shunter ------------------------------------------------------------

export function createShunter(seed = 23) {
  const g = new THREE.Group();
  const paint = new THREE.MeshLambertMaterial({ map: rustyPaintTexture(COL.green, seed, { amount: 1.3 }) });
  const black = lambert(COL.black), steel = lambert(COL.steel);
  const glass = new THREE.MeshLambertMaterial({ color: COL.glass, flatShading: true });
  const LZ = 4.4;

  // frame, footplate and buffer beams
  g.add(at(box(2.5, 0.45, LZ * 2, black), 0, 1.12, 0));
  g.add(at(box(3.0, 0.06, LZ * 2, steel), 0, 1.38, 0));
  for (const s of [-1, 1]) {
    g.add(at(box(2.9, 0.42, 0.18, new THREE.MeshLambertMaterial({ map: stripes() })), 0, 1.12, s * (LZ + 0.05)));
    buffers(g, s * (LZ + 0.14), s);
  }
  // three axles with coupling rods: the TGM's tell from the side
  const wMat = lambert(COL.steel);
  const axles = [-2.2, 0, 2.2];
  for (const z of axles) {
    for (const x of [-GAUGE / 2, GAUGE / 2]) g.add(at(wheel(0.52, wMat), x, 0.52, z));
    for (const x of [-1.0, 1.0]) {      // crank pins, a quarter turn round
      const pin = cyl(0.06, 0.06, 0.18, COL.rust, 8);
      pin.rotation.z = Math.PI / 2;
      g.add(at(pin, x, 0.52 + 0.22, z));
    }
  }
  for (const x of [-1.08, 1.08]) g.add(at(box(0.07, 0.14, 4.6, COL.rust), x, 0.74, 0));
  for (const x of [-1.25, 1.25]) {     // side frames with axle boxes and springs
    g.add(at(box(0.12, 0.32, LZ * 2 - 0.6, black), x, 0.88, 0));
    for (const z of axles) g.add(at(box(0.2, 0.28, 0.36, steel), x, 0.6, z));
  }
  // steps at each corner
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
    for (const y of [0.45, 0.85]) g.add(at(box(0.5, 0.04, 0.22, steel), sx * 1.35, y, sz * (LZ - 0.4)));
  }

  // the hood: long and low, green with a faded yellow band, louvres and doors
  const HZ0 = -1.9, HZ1 = 4.1;
  const hood = at(box(2.0, 1.75, HZ1 - HZ0, paint), 0, 1.41 + 0.875, (HZ0 + HZ1) / 2);
  g.add(hood);
  g.add(at(box(1.8, 0.14, HZ1 - HZ0 - 0.1, paint), 0, 3.22, (HZ0 + HZ1) / 2));
  for (const s of [-1, 1]) {
    g.add(at(box(0.02, 0.16, HZ1 - HZ0, COL.stripe), s * 1.005, 1.82, (HZ0 + HZ1) / 2));
    for (let k = 0; k < 4; k++) {       // doors along the hood
      const z = HZ0 + 0.5 + k * 1.45;
      g.add(at(box(0.015, 1.3, 0.02, COL.black), s * 1.006, 2.4, z));
      if (k < 3) for (let i = 0; i < 6; i++) g.add(at(box(0.02, 0.03, 0.9, COL.black), s * 1.006, 2.6 + i * 0.1, z + 0.72));
    }
    // handrail along the walkway
    const rail = cyl(0.02, 0.02, HZ1 - HZ0, COL.stripe, 5);
    rail.rotation.x = Math.PI / 2;
    g.add(at(rail, s * 1.35, 2.35, (HZ0 + HZ1) / 2));
    for (let z = HZ0; z <= HZ1; z += 1.5) g.add(at(cyl(0.02, 0.02, 0.95, COL.steel, 5), s * 1.35, 1.88, z));
  }
  // radiator front: dark grille, one headlight (dead), a number plate
  g.add(at(box(1.8, 1.4, 0.05, black), 0, 2.2, HZ1 + 0.02));
  for (let i = 0; i < 9; i++) g.add(at(box(0.04, 1.3, 0.04, steel), -0.8 + i * 0.2, 2.2, HZ1 + 0.05));
  const lamp = cyl(0.16, 0.16, 0.12, COL.steel, 10);
  lamp.rotation.x = Math.PI / 2;
  g.add(at(lamp, 0, 3.05, HZ1 + 0.06));
  const lens = cyl(0.12, 0.12, 0.02, lambert(0x4a4a40), 10);
  lens.rotation.x = Math.PI / 2;
  g.add(at(lens, 0, 3.05, HZ1 + 0.13));
  g.add(at(cyl(0.11, 0.13, 0.7, COL.rust, 8), 0.35, 3.55, HZ0 + 1.0));            // exhaust stack
  g.add(at(box(0.5, 0.22, 0.5, steel), -0.45, 3.4, HZ0 + 1.4));                   // sand box

  // the cab at the back end: taller, wider, windows all round, one pane smashed
  const CZ0 = -LZ + 0.1, CZ1 = HZ0;
  g.add(at(box(2.8, 2.7, CZ1 - CZ0, paint), 0, 1.41 + 1.35, (CZ0 + CZ1) / 2));
  g.add(at(box(3.0, 0.12, CZ1 - CZ0 + 0.3, steel), 0, 4.17, (CZ0 + CZ1) / 2));
  g.add(at(box(2.4, 0.1, CZ1 - CZ0, steel), 0, 4.27, (CZ0 + CZ1) / 2));
  for (const s of [-1, 1]) g.add(at(box(0.02, 0.16, CZ1 - CZ0, COL.stripe), s * 1.405, 1.82, (CZ0 + CZ1) / 2));
  for (const s of [-1, 1]) {
    g.add(at(box(0.8, 0.8, 0.03, glass), s * 0.7, 3.35, CZ1 + 0.01));              // front windows over the hood
    g.add(at(box(0.8, 0.8, 0.03, glass), s * 0.7, 3.35, CZ0 - 0.01));              // rear windows
    g.add(at(box(0.03, 0.75, 1.0, glass), s * 1.41, 3.3, (CZ0 + CZ1) / 2 - 0.2)); // side windows
    g.add(at(box(0.03, 1.9, 0.75, COL.black), s * 1.412, 2.45, CZ1 - 0.5));       // door outline
  }
  // the smashed one: a black hole with shards
  g.add(at(box(0.55, 0.55, 0.04, lambert(0x080807)), 0.7, 3.35, CZ1 + 0.02));
  g.add(at(cyl(0.05, 0.05, 0.25, COL.steel, 6), -0.9, 4.45, CZ0 + 0.6));          // horn
  g.add(at(box(0.6, 0.2, 0.02, COL.black), 0, 2.4, CZ0 - 0.02));                   // plate
  // invented running number on the cab side
  for (const s of [-1, 1]) {
    const c = document.createElement('canvas'); c.width = 64; c.height = 16;
    const cx = c.getContext('2d'); cx.fillStyle = '#1e1d1b'; cx.fillRect(0, 0, 64, 16);
    cx.fillStyle = '#cdb98a'; cx.font = 'bold 12px monospace'; cx.textAlign = 'center'; cx.fillText('0417', 32, 12);
    const plate = new THREE.Mesh(new THREE.PlaneGeometry(0.6, 0.15), new THREE.MeshLambertMaterial({ map: toTexture(c) }));
    plate.rotation.y = s * Math.PI / 2;
    g.add(at(plate, s * 1.415, 2.4, (CZ0 + CZ1) / 2));
  }
  return { group: g, length: LZ * 2 + 0.8 };
}

// ---- a covered goods wagon -----------------------------------------------------

export function createBoxWagon(seed) {
  const g = new THREE.Group();
  const r = rng(seed);
  const L = 12, W = 3.0, FLOOR = 1.3, BH = 2.9;
  const oxide = lambert(COL.oxide), black = lambert(COL.black), steel = lambert(COL.steel);

  g.add(at(box(W - 0.04, BH, L - 0.04, oxide), 0, FLOOR + BH / 2, 0));
  // the two long sides: planks, door, stencils and graffiti
  for (const s of [-1, 1]) {
    const side = new THREE.Mesh(new THREE.PlaneGeometry(L, BH), new THREE.MeshLambertMaterial({ map: wagonSideTexture(L, BH, seed * 7 + (s > 0 ? 1 : 2)) }));
    side.rotation.y = s * Math.PI / 2;
    g.add(at(side, s * (W / 2 + 0.005), FLOOR + BH / 2, 0));
    // door rails and the handle
    g.add(at(box(0.08, 0.08, 5.2, steel), s * (W / 2 + 0.04), FLOOR + BH - 0.05, 1.2));
    g.add(at(box(0.08, 0.08, 5.2, steel), s * (W / 2 + 0.04), FLOOR + 0.05, 1.2));
    g.add(at(box(0.06, 0.4, 0.06, COL.rust), s * (W / 2 + 0.05), FLOOR + 1.3, 0.85));
    // vertical posts at the ends
    for (const z of [-L / 2 + 0.1, L / 2 - 0.1]) g.add(at(box(0.08, BH, 0.14, COL.oxideDark), s * (W / 2 + 0.03), FLOOR + BH / 2, z));
  }
  // ends: ribs, a ladder on one, a hand-brake wheel on the other
  for (const e of [-1, 1]) {
    for (const x of [-1, 0, 1]) g.add(at(box(0.12, BH, 0.06, COL.oxideDark), x * 0.9, FLOOR + BH / 2, e * (L / 2)));
    buffers(g, e * (L / 2 + 0.15), e);
    g.add(at(box(2.8, 0.3, 0.16, black), 0, 1.05, e * (L / 2 + 0.05)));
  }
  for (let i = 0; i < 9; i++) g.add(at(box(0.5, 0.04, 0.04, steel), 1.0, FLOOR + 0.2 + i * 0.32, L / 2 + 0.06));
  const brake = new THREE.Mesh(new THREE.TorusGeometry(0.22, 0.025, 4, 12), steel);
  g.add(at(brake, -0.9, FLOOR + 1.1, -L / 2 - 0.12));
  // roof: three shallow steps make a curve, rusty grey
  g.add(at(box(W + 0.1, 0.1, L + 0.1, COL.roof), 0, FLOOR + BH + 0.05, 0));
  g.add(at(box(W - 0.6, 0.1, L + 0.1, COL.roof), 0, FLOOR + BH + 0.14, 0));
  g.add(at(box(W - 1.5, 0.08, L + 0.1, COL.rust), 0, FLOOR + BH + 0.22, 0));
  // underframe and two bogies
  g.add(at(box(0.4, 0.4, L - 0.2, black), 0, FLOOR - 0.25, 0));
  for (const x of [-1.3, 1.3]) g.add(at(box(0.15, 0.35, L - 0.2, black), x, FLOOR - 0.2, 0));
  const wMat = lambert(COL.steel);
  for (const bz of [-4.3, 4.3]) {
    for (const x of [-1.05, 1.05]) g.add(at(box(0.16, 0.38, 2.6, black), x, 0.62, bz));
    g.add(at(box(2.2, 0.2, 0.4, black), 0, 0.8, bz));
    for (const az of [-0.92, 0.92]) for (const x of [-GAUGE / 2, GAUGE / 2]) g.add(at(wheel(0.47, wMat), x, 0.47, bz + az));
    for (const x of [-1.1, 1.1]) g.add(at(box(0.16, 0.22, 0.5, COL.rust), x, 0.65, bz));   // springs
  }
  // A couple of wagons have their door slid open a crack: darkness inside.
  if (r() < 0.5) {
    const s = r() < 0.5 ? -1 : 1;
    g.add(at(box(0.04, BH - 0.3, 0.6, lambert(0x0c0b09)), s * (W / 2 + 0.01), FLOOR + BH / 2, -0.35));
  }
  return { group: g, length: L + 0.6 };
}

// ---- the track itself ---------------------------------------------------------

/**
 * Rails, sleepers, ballast and weeds along a polyline of points on the ground,
 * ending in a buffer stop made of sleepers and a rust-red beam.
 */
/**
 * Where a vehicle's buffer heads end, measured from its centre (so two vehicles can be
 * parked buffer to buffer): the shunter's beams sit further out than its half-length.
 */
export const BUFFER_REACH = { shunter: 4.4 + 0.545, wagon: 6 + 0.555 };

/**
 * The join between two coupled vehicles, at z (on the rails, local x = 0): the two
 * automatic couplers locked together and the brake hoses hanging down and joined.
 */
export function createCoupling(x, z) {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  g.add(at(box(0.26, 0.24, 0.5, COL.black), 0, 1.0, 0));            // the locked knuckles
  g.add(at(box(0.12, 0.1, 0.9, COL.steel), 0, 0.88, 0));             // the shanks under them
  const hose = lambert(COL.black);
  for (const s of [-1, 1]) {
    // each hose droops from its beam to the middle, where the two meet
    const h = cyl(0.04, 0.04, 0.62, hose, 6);
    h.rotation.x = s * 1.05;
    g.add(at(h, 0.42, 0.82, s * 0.27));
    g.add(at(box(0.1, 0.1, 0.1, COL.rust), 0.42, 0.66, 0));         // the coupling heads
  }
  return g;
}

/**
 * A piece of track along a polyline: sleepers, ballast and Russian-gauge rails.
 * options: bufferStop (a buffer stop at the far end), skipSleeper(x, z) (leave a sleeper
 * out, where a turnout lays its own long ones), crossSleeper(x, z, ang) (on the same 0.9 m
 * grid: null for an ordinary sleeper, or { left, right } = how far a long timber reaches to
 * either side of the track's axis, in metres, where a second track runs alongside), ballastY (lift the ballast a little, so two
 * tracks that overlap at a turnout don't flicker), weeds.
 */
export function createSiding(points, seed = 5, { bufferStop = true, skipSleeper = null, crossSleeper = null, ballastY = 0, weeds: withWeeds = true } = {}) {
  const g = new THREE.Group();
  const r = rng(seed);
  const segs = [];
  for (let i = 0; i < points.length - 1; i++) {
    const a = points[i], b = points[i + 1];
    segs.push({ a, b, len: a.distanceTo(b), ang: Math.atan2(b.x - a.x, b.z - a.z) });
  }
  const total = segs.reduce((n, s) => n + s.len, 0);
  const n = Math.floor(total / 0.9);
  const sleepers = new THREE.InstancedMesh(new THREE.BoxGeometry(2.6, 0.12, 0.24), lambert(COL.sleeper), n);
  const longs = crossSleeper ? new THREE.InstancedMesh(new THREE.BoxGeometry(1, 0.12, 0.24), lambert(COL.sleeper), n) : null;
  const weeds = new THREE.InstancedMesh(new THREE.ConeGeometry(0.12, 0.3, 4), lambert(COL.weed), n);
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), up = new THREE.Vector3(0, 1, 0);
  let k = 0, kl = 0, d = 0.45;
  for (const s of segs) {
    for (; d < s.len && k < n; d += 0.9, k++) {
      const p = s.a.clone().lerp(s.b, d / s.len);
      if (skipSleeper?.(p.x, p.z)) { k--; continue; }
      const jitter = (r() - 0.5) * 0.06;
      const cross = crossSleeper?.(p.x, p.z, s.ang);
      if (cross && kl < n) {                       // a long timber under both tracks: same spot, wider
        const mid = (cross.right + cross.left) / 2;
        q.setFromAxisAngle(up, s.ang + jitter);
        m.compose(new THREE.Vector3(p.x + Math.cos(s.ang) * mid, 0.07, p.z - Math.sin(s.ang) * mid), q, new THREE.Vector3(cross.right - cross.left, 1, 1));
        longs.setMatrixAt(kl++, m);
        k--; continue;
      }
      q.setFromAxisAngle(up, s.ang + jitter);
      m.compose(new THREE.Vector3(p.x, 0.07, p.z), q, new THREE.Vector3(1, 1, 1));
      sleepers.setMatrixAt(k, m);
      const side = r() < 0.5 ? -1 : 1;
      m.compose(new THREE.Vector3(p.x + Math.cos(s.ang) * side * (0.3 + r()), 0.15, p.z - Math.sin(s.ang) * side * (0.3 + r())), q, new THREE.Vector3(1, 0.5 + r(), 1));
      weeds.setMatrixAt(k, m);
    }
    d -= s.len;
  }
  sleepers.count = weeds.count = k;
  g.add(sleepers);
  if (longs) { longs.count = kl; g.add(longs); }
  if (withWeeds) g.add(weeds);
  for (const s of segs) {
    const mid = s.a.clone().lerp(s.b, 0.5);
    const bal = box(3.2, 0.06 + ballastY * 2, s.len + 0.5, COL.ballast);
    bal.position.set(mid.x, 0.03 + ballastY, mid.z);
    bal.rotation.y = s.ang;
    g.add(bal);
    for (const side of [-1, 1]) {
      const rail = box(0.08, 0.13, s.len + 0.06, COL.rail);
      rail.position.set(mid.x + Math.cos(s.ang) * side * GAUGE / 2, 0.19, mid.z - Math.sin(s.ang) * side * GAUGE / 2);
      rail.rotation.y = s.ang;
      g.add(rail);
    }
  }
  if (!bufferStop) return g;
  // the buffer stop at the far end
  const end = segs[segs.length - 1];
  const stop = new THREE.Group();
  stop.position.set(end.b.x, 0, end.b.z);
  stop.rotation.y = end.ang;
  for (let i = 0; i < 4; i++) stop.add(at(box(2.6, 0.24, 0.26, COL.sleeper), 0, 0.12 + i * 0.25, 0.4));
  for (const x of [-0.9, 0.9]) {
    const leg = box(0.26, 1.6, 0.26, COL.sleeper);
    leg.rotation.x = 0.5;
    stop.add(at(leg, x, 0.7, 0.9));
  }
  stop.add(at(box(2.4, 0.3, 0.2, COL.red), 0, 1.05, 0.2));
  stop.add(at(box(3.0, 0.5, 1.4, COL.ballast), 0, 0.2, 1.5));   // a heap of earth behind it
  g.add(stop);
  return g;
}
