// Small geometry helpers for the depot plan page (plain data, no Three.js).
// Units are metres; x grows east, z grows north (the same as the game, src/data/depot2.js).
// A heading is an angle: 0 = east, PI/2 = north.

/** Walk a track made of pieces [length, curvature]; curvature > 0 turns left (anticlockwise). */
export function walk(x, z, head, pieces, step = 0.5) {
  const pts = [{ x, z, head, k: 0 }];
  for (const [len, k] of pieces) {
    const n = Math.max(1, Math.ceil(len / step));
    const ds = len / n;
    for (let i = 0; i < n; i++) {
      const h2 = head + k * ds;
      const hm = (head + h2) / 2;
      x += Math.cos(hm) * ds;
      z += Math.sin(hm) * ds;
      head = h2;
      pts.push({ x, z, head, k });
    }
  }
  return pts;
}

export function line(x0, z0, x1, z1, step = 0.5) {
  const n = Math.max(1, Math.ceil(Math.hypot(x1 - x0, z1 - z0) / step));
  const head = Math.atan2(z1 - z0, x1 - x0), pts = [];
  for (let i = 0; i <= n; i++) pts.push({ x: x0 + (x1 - x0) * i / n, z: z0 + (z1 - z0) * i / n, head, k: 0 });
  return pts;
}

/** Shortest distance from a point to a polyline (round ends). */
export function distToLine(pts, x, z) {
  let best = Infinity;
  for (let i = 1; i < pts.length; i++) {
    const ax = pts[i - 1].x, az = pts[i - 1].z, bx = pts[i].x - ax, bz = pts[i].z - az;
    const u = Math.max(0, Math.min(1, ((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz || 1)));
    best = Math.min(best, Math.hypot(x - ax - bx * u, z - az - bz * u));
  }
  return best;
}

/** True when a point lies on a road band: square (butt) ends, round joins, like the drawing. */
export function onRoad(road, x, z, shrink = 0) {
  if (road.rect) {
    const r = road.rect;
    return x > r.x0 + shrink && x < r.x1 - shrink && z > r.z0 + shrink && z < r.z1 - shrink;
  }
  const half = road.w / 2 - shrink, p = road.pts;
  for (let i = 1; i < p.length; i++) {
    const [ax, az] = p[i - 1], bx = p[i][0] - ax, bz = p[i][1] - az;
    const L2 = bx * bx + bz * bz, u = ((x - ax) * bx + (z - az) * bz) / L2, e = shrink / Math.sqrt(L2);
    if (u >= e && u <= 1 - e && Math.abs((x - ax) * bz - (z - az) * bx) / Math.sqrt(L2) < half) return true;
  }
  for (let i = 1; i < p.length - 1; i++) if (Math.hypot(x - p[i][0], z - p[i][1]) < half) return true;
  return false;
}

/** Sample points on a rectangle's edge (and inside, when inner is set). */
export function rectSamples(r, step = 0.25, inner = false) {
  const out = [];
  const nx = Math.max(1, Math.ceil((r.x1 - r.x0) / step)), nz = Math.max(1, Math.ceil((r.z1 - r.z0) / step));
  for (let i = 0; i <= nx; i++) {
    const x = r.x0 + (r.x1 - r.x0) * i / nx;
    if (inner) for (let j = 0; j <= nz; j++) out.push([x, r.z0 + (r.z1 - r.z0) * j / nz]);
    else out.push([x, r.z0], [x, r.z1]);
  }
  if (!inner) for (let j = 1; j < nz; j++) {
    const z = r.z0 + (r.z1 - r.z0) * j / nz;
    out.push([r.x0, z], [r.x1, z]);
  }
  return out;
}

export function rectOverlap(a, b, eps = 0.01) {
  return Math.min(a.x1, b.x1) - Math.max(a.x0, b.x0) > eps && Math.min(a.z1, b.z1) - Math.max(a.z0, b.z0) > eps;
}

export function rectInside(a, b, eps = 0.01) {
  return a.x0 >= b.x0 - eps && a.x1 <= b.x1 + eps && a.z0 >= b.z0 - eps && a.z1 <= b.z1 + eps;
}

/** Gap between two rectangles (0 when they touch or overlap). */
export function rectGap(a, b) {
  const dx = Math.max(0, a.x0 - b.x1, b.x0 - a.x1), dz = Math.max(0, a.z0 - b.z1, b.z0 - a.z1);
  return Math.hypot(dx, dz);
}

/** A polyline's bounding box, worked out once per polyline. */
const BOXES = new WeakMap();
export function bboxOf(pts) {
  let b = BOXES.get(pts);
  if (!b) {
    b = { x0: Infinity, x1: -Infinity, z0: Infinity, z1: -Infinity };
    for (const p of pts) { b.x0 = Math.min(b.x0, p.x); b.x1 = Math.max(b.x1, p.x); b.z0 = Math.min(b.z0, p.z); b.z1 = Math.max(b.z1, p.z); }
    BOXES.set(pts, b);
  }
  return b;
}

/** Smallest distance from a rectangle to a polyline; 0 when the line enters it.
 *  With cap: anything at least cap away returns early with a lower bound (still >= cap), which is all
 *  a clearance check needs; this skips most of the work for far-away pairs. */
export function rectToLine(r, pts, cap = Infinity) {
  const far = rectGap(r, bboxOf(pts));
  if (far >= cap) return far;
  for (const p of pts) if (p.x > r.x0 && p.x < r.x1 && p.z > r.z0 && p.z < r.z1) return 0;
  let best = Infinity;
  for (const [x, z] of rectSamples(r)) best = Math.min(best, distToLine(pts, x, z));
  return best;
}

/** Where a polyline crosses the segment a-b (first crossing), or null. */
export function crossing(pts, a, b) {
  for (let i = 1; i < pts.length; i++) {
    const p = pts[i - 1], q = pts[i];
    const d = (q.x - p.x) * (b[1] - a[1]) - (q.z - p.z) * (b[0] - a[0]);
    if (Math.abs(d) < 1e-9) continue;
    const t = ((a[0] - p.x) * (b[1] - a[1]) - (a[1] - p.z) * (b[0] - a[0])) / d;
    const u = ((a[0] - p.x) * (q.z - p.z) - (a[1] - p.z) * (q.x - p.x)) / d;
    if (t >= 0 && t <= 1 && u >= 0 && u <= 1) return { x: p.x + t * (q.x - p.x), z: p.z + t * (q.z - p.z) };
  }
  return null;
}
