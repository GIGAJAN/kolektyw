// The storage track (tor odstawczy) of the goods yard: a second siding that leaves the first
// one a little after the main-line turnout, with the same kind of 1:9 turnout (radius 200 m
// through the switch) and then gentle curves of 100 m radius, nothing sharper, and runs
// parallel to the siding, 4.5 m to its west, down to a buffer stop in the south of the yard.
//
// It is walked as a list of pieces ([length, curvature]) the same way depotTrack.js walks
// the siding: turnout arc, a straight just long enough, a curve that straightens it out.
import * as THREE from 'three';

const GAUGE = 1.52, HALF = GAUGE / 2;
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), lambert(c));
const COL = { rail: 0x4a4338, steel: 0x2b2d27, black: 0x1e1d1b, paper: 0xe8dfc8, sleeper: 0x332c24, rust: 0x5a3a26 };

// Walk pieces from a start point and heading (angle from -z towards +x). Curvature < 0 turns left (-x).
function walk(x, z, head, pieces, step = 1.5) {
  const pts = [new THREE.Vector3(x, 0, z)];
  for (const [len, k] of pieces) {
    const n = Math.max(1, Math.ceil(len / step)), ds = len / n;
    for (let i = 0; i < n; i++) {
      const h2 = head + k * ds, hm = (head + h2) / 2;
      x += Math.sin(hm) * ds;
      z -= Math.cos(hm) * ds;
      head = h2;
      pts.push(new THREE.Vector3(x, 0, z));
    }
  }
  return pts;
}

/**
 * sidingPts: the siding's centre line (from depotTrack.js). The storage track leaves it
 * near z = fromZ, ends parallel at x = xEnd and runs straight on to z = toZ.
 * Returns { points, xAt(z), branch: {x, z, head}, parallelZ }.
 */
export function storageAlignment(sidingPts, { xEnd = 12, fromZ = 57.5, toZ = -52, Rt = 200, R = 100, ratio = 9 } = {}) {
  const alpha = Math.atan(1 / ratio);
  let i0 = sidingPts.findIndex((p) => p.z <= fromZ);
  i0 = Math.max(1, i0);
  const a = sidingPts[i0 - 1], b = sidingPts[i0];
  const head0 = Math.atan2(b.x - a.x, -(b.z - a.z));
  const h1 = head0 - alpha;
  const lastX = (L1) => { const p = walk(b.x, b.z, head0, [[Rt * alpha, -1 / Rt], [L1, 0], [R * h1, -1 / R]]); return p[p.length - 1].x; };
  // x grows with the straight's length: bisect for the one that ends exactly at xEnd
  let lo = 0, hi = 120;
  for (let k = 0; k < 40; k++) { const mid = (lo + hi) / 2; if (lastX(mid) < xEnd) lo = mid; else hi = mid; }
  const L1 = (lo + hi) / 2;
  const curve = walk(b.x, b.z, head0, [[Rt * alpha, -1 / Rt], [L1, 0], [R * h1, -1 / R]]);
  const end = curve[curve.length - 1];
  const tail = walk(end.x, end.z, 0, [[Math.max(1.5, end.z - toZ), 0]], 3);
  const points = [...curve, ...tail.slice(1)];
  points[points.length - 1].x = xEnd;
  for (let i = curve.length - 1; i < points.length; i++) points[i].x = xEnd;
  const xAt = (zq) => {
    for (let i = 1; i < points.length; i++) {
      const p = points[i - 1], q = points[i];
      if (zq <= p.z && zq >= q.z) return p.x + (q.x - p.x) * ((p.z - zq) / (p.z - q.z || 1));
    }
    return zq > points[0].z ? points[0].x : xEnd;
  };
  return { points, xAt, branch: { x: b.x, z: b.z, head: head0 }, parallelZ: end.z };
}

// Sleepers where the storage track runs alongside the siding. While the two centre lines are
// closer than BRANCH_SEP (3 m: two 2.6 m sleepers would overlap), the siding's own sleeper
// grid is laid as long timbers that reach under both tracks, and the storage track leaves its
// ordinary sleepers out; further on both tracks carry ordinary ones. Both use the same 0.9 m
// grids as createSiding, so the spacing is even right through the changeover.
const BRANCH_SEP = 3.0;
function nearestOn(pts, px, pz) {
  let best = { d: Infinity, x: 0, z: 0 };
  for (let i = 0; i < pts.length - 1; i++) {
    const a = pts[i], b = pts[i + 1], dx = b.x - a.x, dz = b.z - a.z;
    const t = Math.max(0, Math.min(1, ((px - a.x) * dx + (pz - a.z) * dz) / (dx * dx + dz * dz || 1)));
    const x = a.x + dx * t, z = a.z + dz * t, d = Math.hypot(px - x, pz - z);
    if (d < best.d) best = { d, x, z };
  }
  return best;
}
export function branchSleepers(storagePts, sidingPts, branchZ) {
  return {
    // for the siding's createSiding: a long timber reaching { left, right } from its axis, or null
    siding(x, z, ang) {
      if (z > branchZ) return null;
      const q = nearestOn(storagePts, x, z);
      if (q.d >= BRANCH_SEP) return null;
      const u = (q.x - x) * Math.cos(ang) - (q.z - z) * Math.sin(ang);   // sideways, + = to its right
      return { left: Math.min(u, 0) - 1.3, right: Math.max(u, 0) + 1.3 };
    },
    // for the storage track's createSiding: leave the ordinary sleeper out where a long one lies
    skipStorage: (x, z) => nearestOn(sidingPts, x, z).d < BRANCH_SEP,
  };
}

// What makes the branch read as a turnout: tapered switch blades with tie bars at the toe, the cast frog, and a hand lever
// with a counterweight and a dead lamp (like the main-line turnout's).
export function createBranchSwitch(storagePts, sidingPts) {
  const g = new THREE.Group();
  const nearest = (p) => sidingPts.reduce((best, q) => (Math.hypot(q.x - p.x, q.z - p.z) < Math.hypot(best.x - p.x, best.z - p.z) ? q : best), sidingPts[0]);
  // blades: two thin tapered rails over the first 6.5 m of the branch, tie bars across the toe
  let acc = 0;
  for (let i = 1; i < storagePts.length && acc < 6.5; i++) {
    const p0 = storagePts[i - 1], p1 = storagePts[i], len = Math.hypot(p1.x - p0.x, p1.z - p0.z);
    const ang = Math.atan2(p1.x - p0.x, p1.z - p0.z);
    const w = 0.03 + 0.04 * (acc / 6.5);
    for (const side of [-1, 1]) {
      const blade = box(w, 0.12, len + 0.02, COL.rail);
      blade.position.set((p0.x + p1.x) / 2 + Math.cos(ang) * side * (HALF - 0.04), 0.21, (p0.z + p1.z) / 2 - Math.sin(ang) * side * (HALF - 0.04));
      blade.rotation.y = ang;
      g.add(blade);
    }
    acc += len;
  }
  for (const k of [1, 3]) {
    const p = storagePts[k], q = storagePts[k + 1];
    const bar = box(GAUGE + 0.9, 0.05, 0.07, COL.steel);
    bar.position.set(p.x, 0.17, p.z);
    bar.rotation.y = Math.atan2(q.x - p.x, q.z - p.z);
    g.add(bar);
  }
  // the frog: where the storage track's right rail meets the siding's left one
  let fi = 1;
  while (fi < storagePts.length - 1 && Math.hypot(storagePts[fi].x - nearest(storagePts[fi]).x, storagePts[fi].z - nearest(storagePts[fi]).z) < GAUGE) fi++;
  const fp = storagePts[fi], fq = storagePts[fi + 1];
  const frog = new THREE.Group();
  frog.position.set(fp.x + HALF + 0.05, 0, fp.z - 0.4);
  // the frog lies along the bisector of the two rails, a little under the storage track's own
  // heading (atan2 against -z: a plain atan2(dx, dz) is near pi here, and scaling that tilts it across the track)
  frog.rotation.y = -0.8 * Math.atan2(fq.x - fp.x, -(fq.z - fp.z));
  const body = box(0.2, 0.1, 1.5, COL.rail); body.position.set(0, 0.2, 0); frog.add(body);
  const plate = box(0.42, 0.03, 1.9, COL.rust); plate.position.set(0, 0.145, 0); frog.add(plate);
  g.add(frog);
  // the hand lever on the left of the toe, with its ball weight and a dead lamp
  const p = storagePts[1];
  const lever = new THREE.Group();
  lever.position.set(p.x - HALF - 1.4, 0, p.z - 0.5);
  const base = box(0.5, 0.25, 0.9, COL.steel); base.position.set(0, 0.15, 0); lever.add(base);
  const arm = new THREE.Group();
  arm.position.set(0, 0.3, 0);
  arm.rotation.x = -0.75;
  const bar = box(0.07, 0.07, 1.1, COL.rust); bar.position.set(0, 0, -0.5); arm.add(bar);
  const ball = new THREE.Mesh(new THREE.SphereGeometry(0.17, 8, 6), lambert(COL.black)); ball.position.set(0, 0, -1.05); arm.add(ball);
  const band = new THREE.Mesh(new THREE.CylinderGeometry(0.175, 0.175, 0.1, 8), lambert(COL.paper));
  band.rotation.x = Math.PI / 2; band.position.set(0, 0, -1.05); arm.add(band);
  lever.add(arm);
  const post = box(0.08, 1.1, 0.08, COL.steel); post.position.set(0.25, 0.8, 0.45); lever.add(post);
  const lamp = box(0.32, 0.36, 0.32, COL.black); lamp.position.set(0.25, 1.5, 0.45); lever.add(lamp);
  g.add(lever);
  return { group: g, leverAt: new THREE.Vector3(p.x - HALF - 1.4, 0, p.z - 0.5) };
}

// The buffer stop at the end of the storage track: sleeper baulks on two raked legs, a red
// beam and a heap of earth behind. (createSiding builds the same one for the siding.)
export const storageEnd = (pts) => pts[pts.length - 1];
