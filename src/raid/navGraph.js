// A map of walkable points for one outdoor location (issue #231, stage 3). Built once when
// the location is made: the corners of every nav box (a little way out from each wall) are
// the nodes, and two nodes are joined when a straight walk between them touches no box.
// A guard then asks findPath() for the short way round and walks it (followPath), instead
// of re-solving the whole corner puzzle every frame like steer() in navObstacles.js does.
//
// The "can I walk straight there" rules are steer()'s: boxes holding either end of the walk
// are ignored, and every other box counts grown by half the stand-off.

import { segHitsBox, pointInBox, outsideOf } from './navObstacles.js';

const CELL = 4;   // m, side of a bucket in the box grid

/**
 * @param {Array} boxes  nav boxes {x0, z0, x1, z1}
 * @param {object} o     margin: stand-off from a wall (m); rings: shares of it for tight gaps;
 *                       ringCost: extra metres charged for using a node of that ring;
 *                       maxEdge: longest straight link kept (m)
 */
export function buildNavGraph(boxes, { margin = 0.8, rings = [1, 0.6, 0.35], ringCost = [0, 1.5, 3], maxEdge = 60 } = {}) {
  const g = {
    boxes, margin, rings, ringCost, maxEdge,
    nodes: [],          // { x, y: 0, z, m: stand-off it was made with, cost }
    adj: [], adjD: [],  // per node: neighbour indices and the lengths of those links
    cells: new Map(),   // bucket -> box indices
    stamp: new Int32Array(boxes.length), stampNo: 0,
    edges: 0, buildMs: 0,
  };
  const t0 = performance.now();
  const pad = margin * 0.5 + 0.9;   // a sampled point of a walk is within 0.75 m of anything the walk touches
  boxes.forEach((b, i) => {
    for (let cx = Math.floor((b.x0 - pad) / CELL); cx <= Math.floor((b.x1 + pad) / CELL); cx++) {
      for (let cz = Math.floor((b.z0 - pad) / CELL); cz <= Math.floor((b.z1 + pad) / CELL); cz++) {
        const k = cx * 100003 + cz;
        (g.cells.get(k) ?? g.cells.set(k, []).get(k)).push(i);
      }
    }
  });
  // Nodes: the four corners of each box, at each ring's stand-off, unless tucked against another box.
  boxes.forEach((b, i) => {
    rings.forEach((k, r) => {
      const m = margin * k;
      for (const [x, z] of [[b.x0 - m, b.z0 - m], [b.x1 + m, b.z0 - m], [b.x1 + m, b.z1 + m], [b.x0 - m, b.z1 + m]]) {
        if (g.nodes.some((n) => Math.abs(n.x - x) < 0.3 && Math.abs(n.z - z) < 0.3)) continue;   // touching boxes share corners
        const c = { x, z };
        const tucked = boxes.some((o, j) => {
          if (j === i) return false;
          const nested = b.x0 >= o.x0 && b.x1 <= o.x1 && b.z0 >= o.z0 && b.z1 <= o.z1;   // a crate inside the shed: its corners lie inside the shed on purpose
          return nested && pointInBox(c, o, 0) ? false : pointInBox(c, o, m * 0.5);
        });
        if (!tucked) g.nodes.push({ x, y: 0, z, m, cost: ringCost[r] ?? 0, in: holding(boxes, c) });
      }
    });
  });
  g.nodes.forEach(() => { g.adj.push([]); g.adjD.push([]); });
  const n = g.nodes.length;
  for (let i = 0; i < n; i++) {
    for (let j = i + 1; j < n; j++) {
      const a = g.nodes[i], b = g.nodes[j];
      const d = Math.hypot(a.x - b.x, a.z - b.z);
      if (d > maxEdge || a.in.join() !== b.in.join() || !clear(g, a, b, Math.min(a.m, b.m) * 0.5)) continue;
      g.adj[i].push(j); g.adjD[i].push(d);
      g.adj[j].push(i); g.adjD[j].push(d);
      g.edges++;
    }
  }
  g.buildMs = performance.now() - t0;
  return g;
}

/**
 * Hook for stage 4 (doorsteps as gate nodes): add one more node and link it to every node it
 * can walk to. Returns its index.
 */
export function addNode(g, p, m = g.margin) {
  const node = { x: p.x, y: 0, z: p.z, m, cost: 0, in: holding(g.boxes, p) };
  const i = g.nodes.push(node) - 1;
  g.adj.push([]); g.adjD.push([]);
  for (let j = 0; j < i; j++) {
    const o = g.nodes[j];
    const d = Math.hypot(o.x - node.x, o.z - node.z);
    if (d > g.maxEdge || o.in.join() !== node.in.join() || !clear(g, node, o, Math.min(o.m, m) * 0.5)) continue;
    g.adj[i].push(j); g.adjD[i].push(d);
    g.adj[j].push(i); g.adjD[j].push(d);
    g.edges++;
  }
  return i;
}

// Indices of the boxes a point is strictly inside. A node inside the goods shed's box (a crate corner)
// belongs to the inside: walkers outside can't reach it, or the shed's wall would be ignored.
const holding = (boxes, p) => boxes.reduce((a, b, i) => (pointInBox(p, b, 0) ? (a.push(i), a) : a), []);
const within = (inner, outer) => inner.every((i) => outer.includes(i));

/** Can he walk straight a -> b? Boxes holding either end don't count; the rest count grown by `grow`. */
export function clear(g, a, b, grow = g.margin * 0.5) {
  const { boxes, cells, stamp } = g;
  const no = ++g.stampNo;
  const len = Math.hypot(b.x - a.x, b.z - a.z);
  const steps = Math.max(1, Math.ceil(len / 1.5));
  for (let s = 0; s <= steps; s++) {
    const t = s / steps;
    const list = cells.get(Math.floor((a.x + (b.x - a.x) * t) / CELL) * 100003 + Math.floor((a.z + (b.z - a.z) * t) / CELL));
    if (!list) continue;
    for (const i of list) {
      if (stamp[i] === no) continue;
      stamp[i] = no;
      const box = boxes[i];
      if (pointInBox(a, box, 0) || pointInBox(b, box, 0)) continue;   // the box he stands in (or is going into) is not in his way
      // Right up against a wall the box itself counts, so he can still step away from it.
      if (segHitsBox(a, b, box, pointInBox(a, box, grow) || pointInBox(b, box, grow) ? 0 : grow)) return false;
    }
  }
  return true;
}

// A goal inside a box he isn't in can't be walked to: the nearest spot just outside every such box.
function standIn(g, from, to) {
  const hold = g.boxes.filter((b) => !pointInBox(from, b, 0) && pointInBox(to, b, 0));
  if (!hold.length) return null;
  for (const k of g.rings) {   // tight spots: a smaller stand-off if the first lands inside another box
    const p = outsideOf(to, hold, g.margin * k);
    if (!g.boxes.some((b) => !hold.includes(b) && pointInBox(p, b, 0))) return p;
  }
  return outsideOf(to, hold, g.margin * g.rings[g.rings.length - 1]);
}

// --- a tiny binary heap of [key, value] pairs, in two flat arrays ---
class Heap {
  constructor() { this.k = []; this.v = []; }
  get size() { return this.k.length; }
  push(key, val) {
    const { k, v } = this;
    let i = k.push(key) - 1; v.push(val);
    while (i > 0) {
      const p = (i - 1) >> 1;
      if (k[p] <= key) break;
      k[i] = k[p]; v[i] = v[p]; i = p;
    }
    k[i] = key; v[i] = val;
  }
  pop() {
    const { k, v } = this;
    const val = v[0], lk = k.pop(), lv = v.pop();
    const n = k.length;
    if (n) {
      let i = 0;
      for (;;) {
        let c = 2 * i + 1;
        if (c >= n) break;
        if (c + 1 < n && k[c + 1] < k[c]) c++;
        if (k[c] >= lk) break;
        k[i] = k[c]; v[i] = v[c]; i = c;
      }
      k[i] = lk; v[i] = lv;
    }
    return val;
  }
}

/**
 * The short way from `from` to `to` round the boxes: A* over the nodes, with the two ends
 * joined to whatever they can see (lazily: a node's walk from `from` is only checked when the
 * search gets to it). Returns { pts, found, stand }: waypoints ending in the goal (`to` itself
 * unless it was pushed out of a box: then `stand`, the point just outside). If there is no way,
 * pts is the nearest node he can reach, found false.
 * `push: false` leaves a goal inside a box alone (a door point inside its building's box).
 */
export function findPath(g, from, to, { push = true } = {}) {
  const stand = push ? standIn(g, from, to) : null;
  const goal = stand ?? to;
  const g0 = g.margin * 0.5;
  if (clear(g, from, goal, g0)) return { pts: [goal], found: true, stand };
  const { nodes, adj, adjD } = g, n = nodes.length;
  const gs = new Float64Array(n).fill(Infinity), parent = new Int32Array(n).fill(-1), closed = new Uint8Array(n);
  const heap = new Heap();
  const h = (p) => Math.hypot(p.x - goal.x, p.z - goal.z);
  const fromIn = holding(g.boxes, from), goalIn = holding(g.boxes, goal);
  const GOAL = -2;   // heap entries are node * 2 + (1 if "from `from`, not yet checked"); the goal is GOAL
  for (let i = 0; i < n; i++) {
    const a = nodes[i];
    if (Math.hypot(a.x - from.x, a.z - from.z) < 0.35) continue;   // standing on it already
    if (!within(a.in, fromIn)) continue;                           // inside a box he isn't in
    heap.push(Math.hypot(a.x - from.x, a.z - from.z) + a.cost + h(a), i * 2 + 1);
  }
  let goalG = Infinity, goalVia = -1, done = false;
  while (heap.size && !done) {
    const e = heap.pop();
    if (e === GOAL) { done = true; break; }
    const u = e >> 1;
    if (closed[u]) continue;
    const a = nodes[u];
    if (e & 1) {   // the straight walk from `from`: check it now
      const d = Math.hypot(a.x - from.x, a.z - from.z) + a.cost;
      if (d >= gs[u] || !clear(g, from, a, Math.min(a.m, g.margin) * 0.5)) continue;
      gs[u] = d; parent[u] = -1;
    }
    closed[u] = 1;
    if (gs[u] + h(a) >= goalG) continue;
    if (within(a.in, goalIn) && clear(g, a, goal, Math.min(a.m, g.margin) * 0.5)) {   // he can walk from here to the goal
      const d = gs[u] + h(a);
      if (d < goalG) { goalG = d; goalVia = u; heap.push(d, GOAL); }
    }
    for (let k = 0; k < adj[u].length; k++) {
      const v = adj[u][k];
      if (closed[v]) continue;
      const ng = gs[u] + adjD[u][k] + nodes[v].cost;
      if (ng < gs[v]) { gs[v] = ng; parent[v] = u; heap.push(ng + h(nodes[v]), v * 2); }
    }
  }
  if (goalVia >= 0) {
    const pts = [goal];
    for (let u = goalVia; u >= 0; u = parent[u]) pts.push(nodes[u]);
    return { pts: pts.reverse(), found: true, stand };
  }
  // No way round (shouldn't happen out in the open yard): the nearest node he can walk to, else straight on.
  let near = -1, nd = Infinity;
  for (let i = 0; i < n; i++) {
    const d = Math.hypot(nodes[i].x - from.x, nodes[i].z - from.z);
    if (d > 0.35 && d < nd && within(nodes[i].in, fromIn) && clear(g, from, nodes[i], g0)) { nd = d; near = i; }
  }
  return { pts: [near >= 0 ? nodes[near] : goal], found: false, stand };
}

/**
 * Where to head next on the way from `from` to `to`. `st` is that walker's own memory (one
 * object per guard / dog): the route is kept and walked, and only re-planned when the target
 * has moved (> repathDist), every repathTime seconds, or when it runs out. Walking, he cuts
 * every corner he can see past (the furthest waypoint he can reach in a straight line).
 * Returns `to` itself on the last leg, so callers can still tell "arrived".
 */
export function followPath(g, st, from, to, now, { repathDist = 1, repathTime = 0.75, push = true, gate = null } = {}) {
  const stale = !st.path || st.push !== push || Math.hypot(to.x - st.tx, to.z - st.tz) > repathDist || now - st.at > repathTime || now < st.at;
  // gate (pathQueue.js): when too many guards want to search in this one frame he keeps the old route and asks again next frame.
  const mayPlan = () => !gate || st.push !== push || gate(st);
  if (stale && mayPlan()) plan(g, st, from, to, now, push);
  for (let tries = 0; ; tries++) {
    const pts = st.path, last = pts.length - 1;
    while (st.i < last && Math.hypot(pts[st.i].x - from.x, pts[st.i].z - from.z) < 0.5) st.i++;
    // The furthest waypoint (looking a few ahead) he can walk straight to.
    let pick = -1;
    for (let j = Math.min(last, st.i + 8); j >= st.i; j--) {
      const w = pts[j];
      if (clear(g, from, w, Math.min(w.m ?? g.margin, g.margin) * 0.5)) { pick = j; break; }
    }
    if (pick < 0 && tries === 0 && now - st.at > 0.2 && mayPlan()) { plan(g, st, from, to, now, push); continue; }   // shoved off the route: plan again
    if (pick < 0) pick = st.i;
    st.i = pick;
    return pick === last && st.found ? (st.stand ?? to) : pts[pick];
  }
}

function plan(g, st, from, to, now, push) {
  const r = findPath(g, from, to, { push });
  Object.assign(st, { path: r.pts, found: r.found, stand: r.stand, i: 0, at: now, tx: to.x, tz: to.z, push });
}
