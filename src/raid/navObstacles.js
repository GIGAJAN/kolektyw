// Walking round big things, and not seeing through them. The depot's large set pieces
// (the goods shed, the train on the siding, the dead lorry, the hut) are kept as flat
// rectangles on the ground: {x0, z0, x1, z1}. Guards and dogs steer round them corner
// to corner instead of walking through brick, and a guard can't see you through them.
// Crates stay small enough to ignore, as before.

const EPS = 1e-3;

// Where along a -> b (0 at a, 1 at b) does the segment enter box (grown by m)? -1 if it
// never passes through the inside. Slab test on x and z.
function entry(a, b, box, m = 0) {
  const x0 = box.x0 - m, x1 = box.x1 + m, z0 = box.z0 - m, z1 = box.z1 + m;
  let t0 = 0, t1 = 1;
  const dx = b.x - a.x, dz = b.z - a.z;
  for (const [p, d, lo, hi] of [[a.x, dx, x0, x1], [a.z, dz, z0, z1]]) {
    if (Math.abs(d) < EPS) {
      if (p <= lo + EPS || p >= hi - EPS) return -1;
    } else {
      let u = (lo - p) / d, v = (hi - p) / d;
      if (u > v) [u, v] = [v, u];
      t0 = Math.max(t0, u);
      t1 = Math.min(t1, v);
      if (t0 >= t1 - EPS) return -1;
    }
  }
  return t1 > EPS && t0 < 1 - EPS ? t0 : -1;
}
const hits = (a, b, box, m = 0) => entry(a, b, box, m) >= 0;

const inside = (p, box, m = 0) => p.x > box.x0 - m && p.x < box.x1 + m && p.z > box.z0 - m && p.z < box.z1 + m;
const flat = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

/**
 * Where to head next to get from `from` to `to` without walking through a box.
 * Returns `to` itself when the way is clear; otherwise the first corner (an object with
 * x and z) on the shortest way round. The boxes are few, so this simply tries every
 * corner of every box (a tiny shortest-path search); because it always finds the same
 * route, nobody dithers between two ways round.
 */
export function steer(from, to, boxes, margin = 0.8) {
  const m = margin;
  // A goal inside a box he isn't in (you on the loading platform, or hiding in the gap
  // between the train and the shed) can't be walked to: he heads for the nearest point
  // just outside that box instead. Dropping the box, as before, sent him straight into
  // the wall, where he stuck.
  to = outsideOf(to, boxes.filter((b) => !inside(from, b, 0) && inside(to, b, 0)), m);
  // Boxes that matter: not the one he (or the goal) is inside; the hut, with its door,
  // takes care of itself.
  const live = boxes.filter((b) => !inside(from, b, 0) && !inside(to, b, 0));
  // A straight walk a -> b is clear if it misses every box grown by half the corner
  // stand-off (thinner than the corners, so the walk along a wall from one corner to the
  // next counts as clear). Right up against a wall the box itself counts, so he can still
  // step away from it.
  const clear = (a, b) => live.every((box) => !hits(a, b, box, inside(a, box, m * 0.5) || inside(b, box, m * 0.5) ? 0 : m * 0.5));
  if (clear(from, to)) return to;

  const nodes = [];
  for (const b of live) {
    for (const c of [
      { x: b.x0 - m, y: 0, z: b.z0 - m }, { x: b.x1 + m, y: 0, z: b.z0 - m },
      { x: b.x1 + m, y: 0, z: b.z1 + m }, { x: b.x0 - m, y: 0, z: b.z1 + m },
    ]) {
      if (flat(from, c) < 0.35) continue;                       // standing on it already
      if (live.some((o) => inside(c, o, 0.3))) continue;         // tucked against another box
      nodes.push(c);
    }
  }
  // Dijkstra from `from` over the corners; the goal is reached from any corner that sees it.
  const n = nodes.length;
  const dist = new Array(n).fill(Infinity), firstHop = new Array(n).fill(-1), done = new Array(n).fill(false);
  for (let k = 0; k < n; k++) if (clear(from, nodes[k])) { dist[k] = flat(from, nodes[k]); firstHop[k] = k; }
  let best = -1, bestD = Infinity;
  for (;;) {
    let u = -1;
    for (let k = 0; k < n; k++) if (!done[k] && dist[k] < Infinity && (u < 0 || dist[k] < dist[u])) u = k;
    if (u < 0 || dist[u] >= bestD) break;
    done[u] = true;
    if (clear(nodes[u], to)) {
      const d = dist[u] + flat(nodes[u], to);
      if (d < bestD) { bestD = d; best = firstHop[u]; }
    }
    for (let k = 0; k < n; k++) {
      if (done[k]) continue;
      const d = dist[u] + flat(nodes[u], nodes[k]);
      if (d < dist[k] && clear(nodes[u], nodes[k])) { dist[k] = d; firstHop[k] = firstHop[u]; }
    }
  }
  if (best >= 0) return nodes[best];
  // No way round found (shouldn't happen out in the open yard): the nearest corner he can
  // walk to, else straight on.
  let near = -1;
  for (let k = 0; k < n; k++) if (firstHop[k] === k && (near < 0 || dist[k] < dist[near])) near = k;
  return near >= 0 ? nodes[near] : to;
}

// Push a point out of each box it's inside, to the nearest side, a little past the edge.
function outsideOf(p, boxes, m) {
  if (!boxes.length) return p;
  let { x, z } = p;
  for (const b of boxes) {
    if (!inside({ x, z }, b, 0)) continue;
    const out = [[b.x0 - m, z, x - b.x0], [b.x1 + m, z, b.x1 - x], [x, b.z0 - m, z - b.z0], [x, b.z1 + m, b.z1 - z]];
    out.sort((u, v) => u[2] - v[2]);
    [x, z] = out[0];
  }
  return { x, y: 0, z, standIn: true };   // moveToward counts reaching it as arriving
}

/** True if any box stands between a and b (for the guard's eyes). */
export function blocksSight(a, b, boxes) {
  for (const box of boxes) if (!inside(a, box) && !inside(b, box) && hits(a, b, box)) return true;
  return false;
}
