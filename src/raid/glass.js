// Windows you can see, shine and listen through (the depot office; walls, the roof and boards stay solid).
// The window panes are kept as little boxes ("panes": { box: Box3, k }) that sit inside the wall collider they
// cut through. A line that crosses a wall collider only inside one pane box goes through the window: k = 1 for a
// missing pane (a plain hole), GLASS.light for a glass pane (it dims light a little). Used by:
//   stealth.js (lamps, the moon and torch beams lighting you), lightEscape.js (your torch showing outside),
//   navObstacles.js (a guard's eyes and ears, through the building's sealed sight box).
// Bodies are not affected: the wall colliders themselves stay solid (nobody walks or vaults through a window).
import { GLASS } from '../data/stealth.js';

const EPS = 0.03;

// Where a segment from a to b (any {x,y,z}) is inside `box`: fills out[0] (enter) and out[1] (leave) as 0..1; false if it misses.
const _span = [0, 0];
function span(a, b, box) {
  let t0 = 0, t1 = 1;
  const A = [a.x, a.y, a.z], D = [b.x - a.x, b.y - a.y, b.z - a.z];
  const lo = [box.min.x, box.min.y, box.min.z], hi = [box.max.x, box.max.y, box.max.z];
  for (let i = 0; i < 3; i++) {
    if (Math.abs(D[i]) < 1e-9) { if (A[i] < lo[i] || A[i] > hi[i]) return false; continue; }
    let u = (lo[i] - A[i]) / D[i], v = (hi[i] - A[i]) / D[i];
    if (u > v) { const w = u; u = v; v = w; }
    if (u > t0) t0 = u;
    if (v < t1) t1 = v;
    if (t0 > t1) return false;
  }
  _span[0] = t0; _span[1] = t1;
  return true;
}

const inPane = (pb, x, y, z) => x >= pb.min.x - EPS && x <= pb.max.x + EPS && y >= pb.min.y - EPS && y <= pb.max.y + EPS && z >= pb.min.z - EPS && z <= pb.max.z + EPS;

/**
 * The part of the line a -> b that is inside the wall collider `wall` (which has .panes) goes through one window:
 * returns the share of light that gets through (1 hole, GLASS.light glass), or 0 if the wall blocks it.
 */
export function paneFactor(a, b, wall) {
  if (!wall.panes || !span(a, b, wall)) return 0;
  const t0 = _span[0], t1 = _span[1];
  const dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z;
  for (const p of wall.panes) {
    if (inPane(p.box, a.x + dx * t0, a.y + dy * t0, a.z + dz * t0) && inPane(p.box, a.x + dx * t1, a.y + dy * t1, a.z + dz * t1)) return p.k;
  }
  return 0;
}

/** The point (x, y, z) is inside a window opening: its k (see above), else 0. */
export function paneAt(panes, x, y, z) {
  if (!panes) return 0;
  for (const p of panes) if (inPane(p.box, x, y, z)) return p.k;
  return 0;
}

/** Hang each window pane on every wall collider it cuts through. */
export function attachPanes(walls, panes) {
  for (const w of walls) {
    w.panes = null;
    for (const p of panes) if (w.intersectsBox(p.box)) (w.panes ??= []).push(p);
  }
}

export const paneK = (gone) => (gone ? 1 : GLASS.light);
