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

/**
 * True if any box stands between a and b (for the guard's eyes). `sound`: the question is about hearing, not
 * sight, so a sealed building's windows don't count as openings (only the open door does).
 */
export function blocksSight(a, b, boxes, sound = false) {
  for (const box of boxes) {
    const ia = inside(a, box), ib = inside(b, box);
    if (box.seal && ia !== ib) { if (!sealPasses(a, b, ia ? b : a, ia ? a : b, box, sound)) return true; continue; }   // a closed building: one of you is inside
    if (!ia && !ib && hits(a, b, box)) return true;
  }
  return false;
}

/**
 * What dulls a sound from b to a (the guard), as bit flags, without allocating: 1 = a closed building (sealed box:
 * only its open front door lets sound through, windows don't) stands in the way, 2 = some other big thing does.
 * Anyone on the roof (y above box.seal.roofY) is outdoors, so that building doesn't count.
 */
export function soundBlockers(a, b, boxes) {
  let r = 0;
  for (const box of boxes) {
    const s = box.seal, ia = inside(a, box), ib = inside(b, box);
    if (s) {
      if ((a.y ?? 0) >= s.roofY || (b.y ?? 0) >= s.roofY) continue;
      if (ia && ib) continue;
      if (ia !== ib ? !sealPasses(a, b, ia ? b : a, ia ? a : b, box, true) : hits(a, b, box)) r |= 1;
    } else if (!ia && !ib && hits(a, b, box)) r |= 2;
  }
  return r;
}

/**
 * True if b (the target, with a height y) is inside a sealed building, under its roof, and a (the guard) is outside
 * and can't see in: the walls count at any height, so hiding upstairs works. Only a target at ground-floor height
 * (below box.seal.seeY) can be seen through the open front door. A target above box.seal.roofY (on the roof) isn't sealed.
 * Used where the sight check skips the walls because the target is up high (guardAI.js clearLine).
 */
export function sealedFrom(a, b, boxes) {
  for (const box of boxes) {
    const s = box.seal;
    if (!s || b.y >= s.roofY || !inside(b, box) || inside(a, box)) continue;
    if (!sealPasses(a, b, a, b, box, false)) return true;
  }
  return false;
}

// A building you can walk into (the depot office): from outside you see in, and hear it clearly, only through its
// open front door, and you see (not hear) through its unboarded windows. box.seal = { at: the doorstep { x, z }, half: half
// the doorway's width, doors: the leaves of the front door, roofY: world y of the roof top, seeY: highest eye height that can
// be seen through the door (the ground storey), windows: [{ x0, z0, x1, z1, floor }] the panes on the outer wall }.
// `out` is the one outside, `i` the one inside (its y says which storey's door / windows count).
function sealPasses(a, b, out, i, box, sound) {
  const s = box.seal, upper = (i.y ?? 0) >= s.seeY;
  const open = !upper && s.doors.some((d) => d.open);
  if (!open && (sound || !s.windows)) return false;
  const t = entry(out, i, box);
  if (t < 0) return false;
  const cx = out.x + (i.x - out.x) * t, cz = out.z + (i.z - out.z) * t;   // where the line crosses the outer wall
  if (open && Math.hypot(cx - s.at.x, cz - s.at.z) <= s.half) return true;
  if (sound) return false;
  const fl = upper ? 2 : 1;
  for (const w of s.windows) if (w.floor === fl && cx >= w.x0 && cx <= w.x1 && cz >= w.z0 && cz <= w.z1) return true;
  return false;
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
