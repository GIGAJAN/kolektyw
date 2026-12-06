// Where each guard stands when the office alarm rings: points evenly spaced round a rectangle `distance` m outside
// the office walls, the first one right in front of the door, then each guard takes the point that keeps the
// total walking shortest. A point that lands inside something (another building, a fence) slides along the ring
// to free ground. The walking itself is the guards' usual steer() round navBoxes (guardAI.js, state 'cordon').
import * as THREE from 'three';
import { OFFICE } from '../data/depotOffice.js';
import { OFFICE_ALARM as A } from '../data/officeAlarm.js';
import { OFFICE_FRAME } from './officeFrame.js';

const inBox = (p, b, m) => p.x > b.x0 - m && p.x < b.x1 + m && p.z > b.z0 - m && p.z < b.z1 + m;
const F = OFFICE_FRAME;

/** The point `s` metres along the ring, starting at the front centre and going local east, south, west, north (turned with the building). */
function ringAt(s, F = OFFICE_FRAME) {
  const hx = OFFICE.W / 2 + A.ring.distance, hz = OFFICE.D / 2 + A.ring.distance;
  const L = 4 * (hx + hz);
  s = ((s % L) + L) % L;
  const legs = [[hx, 1, 0], [2 * hz, 0, -1], [2 * hx, -1, 0], [2 * hz, 0, 1], [hx, 1, 0]];   // length, dx, dz
  let x = 0, z = hz;
  for (const [len, dx, dz] of legs) {
    const k = Math.min(s, len);
    x += dx * k; z += dz * k; s -= k;
    if (s <= 0) break;
  }
  const w = F.toWorld(x, z);
  return new THREE.Vector3(w.x, 0, w.z);
}

/** The spot on the office wall straight across from a ring point (where his torch should point). */
function wallFacing(p, F = OFFICE_FRAME) {
  const c = THREE.MathUtils.clamp, l = F.toLocal(p.x, p.z);
  const w = F.toWorld(c(l.x, -OFFICE.W / 2, OFFICE.W / 2), c(l.z, -OFFICE.D / 2, OFFICE.D / 2));
  return new THREE.Vector3(w.x, 0, w.z);
}

/**
 * n ring points: [{ point, face }]. boxes: the depot's navBoxes (the office's own box is ignored).
 * yard: the fence's inner rectangle { x0, x1, z0, z1 }: a point outside it is pulled in to 1.2 m from the fence first,
 * then, like a point inside another building, it slides along the ring to free ground.
 * F: the office's frame (office.frame of a placed office); the old depot's fixed one by default (the new depot passes its own).
 */
export function ringPoints(n, boxes, ownBox, yard = null, F = OFFICE_FRAME) {
  const hx = OFFICE.W / 2 + A.ring.distance, hz = OFFICE.D / 2 + A.ring.distance, L = 4 * (hx + hz);
  const others = boxes.filter((b) => b !== ownBox);
  const inset = (p) => {
    if (!yard) return p;
    const c = THREE.MathUtils.clamp, m = 1.2;
    return new THREE.Vector3(c(p.x, yard.x0 + m, yard.x1 - m), 0, c(p.z, yard.z0 + m, yard.z1 - m));
  };
  const at = (s) => inset(ringAt(s, F));
  const free = (p) => !others.some((b) => inBox(p, b, 1.0)) && !inBox(p, F.rect({ x0: -OFFICE.W / 2, z0: -OFFICE.D / 2, x1: OFFICE.W / 2, z1: OFFICE.D / 2 }), 1.5);
  const out = [];
  for (let i = 0; i < n; i++) {
    const s0 = (i * L) / n;
    let best = at(s0);
    for (let d = 0; d <= L / (2 * n) && !free(best); d += 0.5) {       // slide either way until it is free
      const a = at(s0 + d), b = at(s0 - d);
      if (free(a)) best = a; else if (free(b)) best = b;
    }
    out.push({ point: best, face: wallFacing(best, F) });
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
