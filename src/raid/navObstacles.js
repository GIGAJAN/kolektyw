// Walking round big things, and not seeing through them. The depot's large set pieces
// (the goods shed, the train on the siding, the dead lorry, the hut) are kept as flat
// rectangles on the ground: {x0, z0, x1, z1}. Guards and dogs steer round them corner
// to corner instead of walking through brick, and a guard can't see you through them.
// Crates stay small enough to ignore, as before.

import { paneAt } from './glass.js';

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
// The navigation graph (navGraph.js) uses the same box tests and the same stand-in rule.
export { hits as segHitsBox, inside as pointInBox };

/**
 * Where to head next to get from `from` to `to` without walking through a box.
 * Returns `to` itself when the way is clear; otherwise the first corner (an object with
 * x and z) on the shortest way round. The boxes are few, so this simply tries every
 * corner of every box (a tiny shortest-path search); because it always finds the same
 * route, nobody dithers between two ways round.
 */
export function steer(from, to, boxes, margin = 0.8) {
  // Tight gaps (two crates close together, a wagon and a fence) have no corner nodes at the
  // full stand-off, so the search is repeated with a smaller one before giving up.
  for (const k of [1, 0.6, 0.35]) {
    const r = steerAt(from, to, boxes, margin * k);
    if (r.found) return r.goal;
  }
  return steerAt(from, to, boxes, margin * 0.35).goal;
}

function steerAt(from, to, boxes, margin) {
  const m = margin;
  // A goal inside a box he isn't in (you on the loading platform, or hiding in the gap
  // between the train and the shed) can't be walked to: he heads for the nearest point
  // just outside that box instead. Dropping the box, as before, sent him straight into
  // the wall, where he stuck.
  to = outsideOf(to, boxes.filter((b) => !inside(from, b, 0) && inside(to, b, 0)), m);
  // Boxes that matter: not the one he (or the goal) is inside; the hut, with its door,
  // takes care of itself.
  let live = boxes.filter((b) => !inside(from, b, 0) && !inside(to, b, 0));
  // A box wholly inside another live one (the shed's crates, seen from the yard) is just
  // noise from outside: its corners sit against the big box's walls and made him dither.
  live = live.filter((b) => !live.some((o) => o !== b && b.x0 >= o.x0 && b.x1 <= o.x1 && b.z0 >= o.z0 && b.z1 <= o.z1));
  // A straight walk a -> b is clear if it misses every box grown by half the corner
  // stand-off (thinner than the corners, so the walk along a wall from one corner to the
  // next counts as clear). Right up against a wall the box itself counts, so he can still
  // step away from it.
  const clear = (a, b) => live.every((box) => !hits(a, b, box, inside(a, box, m * 0.5) || inside(b, box, m * 0.5) ? 0 : m * 0.5));
  if (clear(from, to)) return { found: true, goal: to };

  const nodes = [];
  for (const b of live) {
    for (const c of [
      { x: b.x0 - m, y: 0, z: b.z0 - m }, { x: b.x1 + m, y: 0, z: b.z0 - m },
      { x: b.x1 + m, y: 0, z: b.z1 + m }, { x: b.x0 - m, y: 0, z: b.z1 + m },
    ]) {
      if (flat(from, c) < 0.35) continue;                       // standing on it already
      if (live.some((o) => inside(c, o, m * 0.5))) continue;     // tucked against another box (inside what clear() grows)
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
  if (best >= 0) return { found: true, goal: nodes[best] };
  // No way round found (shouldn't happen out in the open yard): the nearest corner he can
  // walk to, else straight on.
  let near = -1;
  for (let k = 0; k < n; k++) if (firstHop[k] === k && (near < 0 || dist[k] < dist[near])) near = k;
  return { found: false, goal: near >= 0 ? nodes[near] : to };
}

// Push a point out of each box it's inside, to the nearest side, a little past the edge.
export function outsideOf(p, boxes, m) {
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

/**
 * What stands between a (the guard: his eyes are 1.6 m above a.y) and b (you), for eyes and ears:
 * SIGHT.clear (nothing), SIGHT.glass (only a window pane: seen, a little muffled), SIGHT.big (a wagon, a shed side...),
 * SIGHT.wall (the wall of a sealed building, boards and shut doors included).
 */
export const SIGHT = { clear: 0, glass: 1, big: 2, wall: 3 };
export function sightKind(a, b, boxes) {
  let kind = SIGHT.clear;
  if (boxes.query) boxes = boxes.query(a, b);   // an obstacle grid (obstacleGrid.js): only the boxes the ray passes near, same answer
  for (const box of boxes) {
    const s = box.seal;
    if (s && ((a.y ?? 0) >= s.roofY || (b.y ?? 0) >= s.roofY)) continue;   // anyone up on its roof is outdoors: that building doesn't count
    const ia = inside(a, box), ib = inside(b, box);
    if (s && ia !== ib) {   // a building you can walk into: one of you is inside
      const k = sealKind(a, b, ia ? b : a, box);
      if (k > kind) kind = k;
    } else if (!ia && !ib && hits(a, b, box)) {
      const k = s ? SIGHT.wall : SIGHT.big;   // a closed building in the way dulls sound like a wall, a wagon only a little
      if (k > kind) kind = k;
    }
  }
  return kind;
}

/**
 * True if b (the target, with a height y) is inside a sealed building, under its roof, and a (the guard) is outside
 * and can't see in: the walls count at any height, so hiding upstairs works. A target above box.seal.roofY (on the roof)
 * isn't sealed. Used where the sight check skips the walls because the target is up high (guardAI.js clearLine).
 */
export function sealedFrom(a, b, boxes) {
  if (boxes.query) boxes = boxes.query(a, b);   // (see sightKind)
  for (const box of boxes) {
    const s = box.seal;
    if (!s || b.y >= s.roofY || !inside(b, box) || inside(a, box)) continue;
    if (sealKind(a, b, a, box) >= SIGHT.big) return true;
  }
  return false;
}

/** True if any box stands between a and b (for the guard's eyes). */
export function blocksSight(a, b, boxes) {
  return sightKind(a, b, boxes) >= SIGHT.big;
}

// A building you can walk into (the depot office): from outside you see in, and hear it clearly, only through its
// open front door, a missing window pane or (dimmer, a little muffled) a glass pane (glass.js).
// box.seal = { at: the doorstep { x, z }, half: half the doorway's width, doors: the leaves of the front door, panes,
// roofY: world y of the roof top, seeY: the ground storey's ceiling (someone above it is upstairs: the door doesn't show them) }.
function sealKind(a, b, out, box) {
  const i = out === a ? b : a;
  const t = entry(out, i, box);
  if (t < 0) return SIGHT.wall;
  const cx = out.x + (i.x - out.x) * t, cz = out.z + (i.z - out.z) * t;   // where the line crosses the outer wall
  const upstairs = (i.y ?? 0) >= box.seal.seeY;
  if (!upstairs && box.seal.doors.some((d) => d.open) && Math.hypot(cx - box.seal.at.x, cz - box.seal.at.z) <= box.seal.half) return SIGHT.clear;
  if (!box.seal.panes) return SIGHT.wall;
  const eye = (p) => (p === a ? a.y + 1.6 : p.y);   // `a` is the guard (feet y), `b` is a point on you
  const y = eye(out) + (eye(i) - eye(out)) * t;
  const k = paneAt(box.seal.panes, cx, y, cz);
  return k === 0 ? SIGHT.wall : k >= 1 ? SIGHT.clear : SIGHT.glass;
}

/**
 * A free spot a couple of metres from `from`, reached by a clear straight walk and as far
 * from every box as possible: where to step to when he has stopped getting anywhere
 * (wedged in a gap, dithering between two corners). Null if boxed in completely.
 */
export function freeSpotNear(from, boxes, r = 2.2) {
  let best = null, bestScore = -Infinity;
  for (let k = 0; k < 16; k++) {
    const a = (k / 16) * Math.PI * 2;
    const c = { x: from.x + Math.cos(a) * r, y: 0, z: from.z + Math.sin(a) * r };
    const live = boxes.filter((b) => !inside(from, b, 0));
    if (live.some((b) => inside(c, b, 0.3) || hits(from, c, b, 0.1))) continue;
    // Room around it: the distance to the nearest box edge, capped.
    let room = 3;
    for (const b of live) room = Math.min(room, Math.hypot(Math.max(b.x0 - c.x, 0, c.x - b.x1), Math.max(b.z0 - c.z, 0, c.z - b.z1)));
    if (room > bestScore) { bestScore = room; best = c; }
  }
  return best;
}
