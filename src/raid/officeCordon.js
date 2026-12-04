// Where each guard stands when the office alarm rings: points evenly spaced round a rectangle `distance` m outside
// the office walls, the first one right in front of the door, then each guard takes the point that keeps the
// total walking shortest. A point that lands inside something (another building, a fence) slides along the ring
// to free ground. The walking itself is the guards' usual steer() round navBoxes (guardAI.js, state 'cordon').
import * as THREE from 'three';
import { OFFICE } from '../data/depotOffice.js';
import { OFFICE_ALARM as A } from '../data/officeAlarm.js';

const inBox = (p, b, m) => p.x > b.x0 - m && p.x < b.x1 + m && p.z > b.z0 - m && p.z < b.z1 + m;

/** The point `s` metres along the ring, starting at the front centre and going east, south, west, north. */
function ringAt(s) {
  const { x: cx, z: cz } = OFFICE.at;
  const hx = OFFICE.W / 2 + A.ring.distance, hz = OFFICE.D / 2 + A.ring.distance;
  const L = 4 * (hx + hz);
  s = ((s % L) + L) % L;
  const legs = [[hx, 1, 0], [2 * hz, 0, -1], [2 * hx, -1, 0], [2 * hz, 0, 1], [hx, 1, 0]];   // length, dx, dz
  let x = cx, z = cz + hz;
  for (const [len, dx, dz] of legs) {
    const k = Math.min(s, len);
    x += dx * k; z += dz * k; s -= k;
    if (s <= 0) break;
  }
  return new THREE.Vector3(x, 0, z);
}

/** The spot on the office wall straight across from a ring point (where his torch should point). */
function wallFacing(p) {
  const { x: cx, z: cz } = OFFICE.at;
  const c = THREE.MathUtils.clamp;
  return new THREE.Vector3(c(p.x, cx - OFFICE.W / 2, cx + OFFICE.W / 2), 0, c(p.z, cz - OFFICE.D / 2, cz + OFFICE.D / 2));
}

/** n ring points: [{ point, face }]. boxes: the depot's navBoxes (the office's own box is ignored). */
export function ringPoints(n, boxes, ownBox) {
  const hx = OFFICE.W / 2 + A.ring.distance, hz = OFFICE.D / 2 + A.ring.distance, L = 4 * (hx + hz);
  const others = boxes.filter((b) => b !== ownBox);
  const free = (p) => !others.some((b) => inBox(p, b, 1.0));
  const out = [];
  for (let i = 0; i < n; i++) {
    const s0 = (i * L) / n;
    let best = ringAt(s0);
    for (let d = 0; d <= L / (2 * n) && !free(best); d += 0.5) {       // slide either way until it is free
      const a = ringAt(s0 + d), b = ringAt(s0 - d);
      if (free(a)) best = a; else if (free(b)) best = b;
    }
    out.push({ point: best, face: wallFacing(best) });
  }
  return out;
}

/** Which ring point each guard takes: the assignment with the least total walking (all of them, n is small). Returns indices. */
export function assignRing(from, points) {
  const n = from.length;
  const cost = from.map((f) => points.map((q) => Math.hypot(f.x - q.point.x, f.z - q.point.z)));
  let best = null, bestCost = Infinity;
  const used = new Array(n).fill(false), pick = [];
  (function go(i, sum) {
    if (sum >= bestCost) return;
    if (i === n) { best = pick.slice(); bestCost = sum; return; }
    for (let j = 0; j < n; j++) if (!used[j]) { used[j] = true; pick[i] = j; go(i + 1, sum + cost[i][j]); used[j] = false; }
  })(0, 0);
  return best ?? from.map((_, i) => i);
}
