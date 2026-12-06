// What the guards walk round and cannot see through in the new depot (#314, part 3b), made once at load from what the
// depot already has: the colliders (every solid box the player bumps into) plus a few whole buildings.
//
// The old depot lists its obstacles by hand. Here the map has ~800 colliders (a building is a ring of thin wall boxes with
// rooms inside), so we sort them instead:
//   nav boxes    flat rectangles the guards walk round (navGraph.js, steer()); a building counts as ONE solid block
//   sight boxes  the same kind of rectangle, for things taller than a man's eyes (they hide you); fed to the obstacle grid
//   blockers     the small solid things (crates, benches, posts) as real 3D boxes for the ray test; also a grid
// Everything inside a building's outline is dropped (its walls and furniture): a guard never walks through a door here
// except the office and the hut, which have their own room maps (officeNav.js, hutNav.js).
import { OBSTACLES as O } from '../../data/depot2Guards.js';

const inside = (r, b, m) => r.x0 >= b.x0 - m && r.x1 <= b.x1 + m && r.z0 >= b.z0 - m && r.z1 <= b.z1 + m;

/**
 * @param colliders  the depot's Box3 list
 * @param blocks     whole buildings: [{ rect: { x0, z0, x1, z1 }, nav?: [rects], sight?: [rects] }]. Colliders inside `rect` are dropped;
 *                   the block goes on the guards' map as `rect` itself unless `nav` / `sight` say otherwise (the office has its own
 *                   boxes with a door and panes, the hut is no sight box: its walls are the hut's own business, see GuardPost.wallBetween)
 * @param skip       [{ x0, x1, z0, z1 }] places a guard may walk (the platform, steps): colliders wholly inside are ignored
 * @param extraNav   rectangles that only block walking (the ditch)
 * @param extraSight rectangles that only block sight (thick thickets of shrubs, #330)
 */
export function sortObstacles({ colliders, blocks, skip = [], extraNav = [], extraSight = [] }) {
  const nav = [...extraNav];
  const sight = [...extraSight];
  for (const b of blocks) { nav.push(...(b.nav ?? [b.rect])); sight.push(...(b.sight ?? [b.rect])); }
  const rects = blocks.map((b) => b.rect);
  const blockers = [];
  const stats = { all: colliders.length, empty: 0, inBuilding: 0, skipped: 0, nav: 0, sight: 0, blockers: 0, high: 0 };
  for (const b of colliders) {
    if (b.isEmpty()) { stats.empty++; continue; }
    const r = { x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z };
    const w = Math.max(r.x1 - r.x0, r.z1 - r.z0);
    if (w > O.mapEdgeLength) continue;                                   // the invisible walls round the map
    if (b.min.y > O.walkAbove) { stats.high++; continue; }               // a bridge deck, a canopy: you walk under it
    if (rects.some((o) => inside(r, o, 0.2))) { stats.inBuilding++; continue; }
    if (skip.some((o) => inside(r, o, 0.1))) { stats.skipped++; continue; }
    if (b.max.y < O.lowest) continue;                                    // a kerb, a slab: you step over it
    const bulky = w >= O.navMin;                                         // thin poles and trunks are walked round by the steering, not mapped
    if (bulky && b.max.y >= O.navHeight) nav.push(r);
    if (bulky && b.max.y >= O.sightHeight && b.min.y <= O.eyeLevel) sight.push(r);
    else blockers.push(b);
  }
  stats.nav = nav.length; stats.sight = sight.length; stats.blockers = blockers.length;
  return { nav, sight, blockers, stats };
}
