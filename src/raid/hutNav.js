// How the guards move INSIDE the guards' hut (issue #231, stage 5, part B). One small room with a stove, a sofa and a
// table: a tiny walkable-points map (navGraph.js) from that furniture, so he walks round it instead of bumping into it,
// and two places to look when he lost you in here (by the sofa, by the stove). The hut itself is the "room"
// (inside / inDoorway / door: guardHut.js); sight and hearing through its walls are the sightBoxes' business.
import * as THREE from 'three';
import { GUARD_TUNING as G } from '../data/guards.js';
import { buildNavGraph } from './navGraph.js';
import { pointInBox } from './navObstacles.js';

// Search spots in the hut's local frame (x toward the door, z along the wall): in front of the sofa, by the stove.
const SPOTS = [{ name: 'sofa', at: [-0.7, 0.9] }, { name: 'stove', at: [-0.8, -0.9] }];
const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

/** @param hut  the placed hut (guardHut.js after place()) */
export function createHutNav(hut) {
  const cx = (hut.navBox.x0 + hut.navBox.x1 - 0.5) / 2, cz = (hut.navBox.z0 + hut.navBox.z1) / 2;   // (the navBox is 0.5 m wider on the door side)
  // Furniture only: boxes lying wholly inside the walls and between knee and head height.
  const boxes = hut.colliders()
    .filter((b) => b.max.y > 0.25 && b.min.y < 1.5 && [[b.min.x, b.min.z], [b.max.x, b.max.z]].every(([x, z]) => hut.inside({ x, z }, 0.05)))
    .map((b) => ({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z }));
  const graph = buildNavGraph(boxes, { margin: G.officeMargin });
  const free = (p) => !boxes.some((b) => pointInBox(p, b, 0.5));
  const spots = SPOTS.map((s) => {
    let best = null;
    for (let dx = -0.8; dx <= 0.8; dx += 0.1) for (let dz = -0.8; dz <= 0.8; dz += 0.1) {
      const p = { x: cx + s.at[0] + dx, z: cz + s.at[1] + dz };
      if (!hut.inside(p, -0.6) || !free(p)) continue;
      const d = Math.hypot(dx, dz);
      if (!best || d < best.d) best = { d, p };
    }
    return { name: s.name, point: new THREE.Vector3(best?.p.x ?? cx + s.at[0], 0.04, best?.p.z ?? cz + s.at[1]) };
  });
  const floor = { y: 0.04 };

  return {
    room: hut, graph, rooms: spots, floor, boxes,
    leg(from, goal) {
      return hut.inside(goal) ? { goal, graph, floor } : { goal, graph: null };
    },
    /** Where to look for a guard who lost you at `at` (inside the hut): the spot nearer to you first. */
    searchPoints(from, at, count) {
      const list = [...spots].sort((u, v) => ground(u.point, at) - ground(v.point, at));
      return list.slice(0, count).map((r) => ({ x: r.point.x, y: r.point.y, z: r.point.z, spot: null, lookFor: G.officeLookFor, room: r.name }));
    },
  };
}
