// One storey of the depot office as the guards walk it (issue #231, stages 4-5): a walkable-points map (navGraph.js)
// made from that storey's own walls, partitions and furniture, a gate node in every doorway, and the rooms
// he searches. officeNav.js builds one for the ground floor and one for the upper floor; this is the shared recipe.
// Everything is in the building's local frame (depotOffice.js) and handed on in world coordinates through office.frame.
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { GUARD_TUNING as G } from '../data/guards.js';
import { buildNavGraph, addNode } from './navGraph.js';
import { pointInBox } from './navObstacles.js';

const HX = O.W / 2, HZ = O.D / 2;

/**
 * @param office  the placed office (colliders, doors, frame)
 * @param o       y: the floor's height; level: 'ground' | 'upper'; roomDefs: [{ name, x0, x1, z0, z1, at }] (local);
 *                extra: more world rectangles that are walls here (cubicle doors, the stairwell hole);
 *                doors: the real doors of this storey, grouped into gates (the front door's two leaves are one)
 */
export function buildFloor(office, { y, level, roomDefs, extra = [], doorGroups }) {
  const { frame } = office;
  const W = (lx, lz) => { const p = frame.toWorld(lx, lz); return new THREE.Vector3(p.x, y, p.z); };
  const L = (p) => frame.toLocal(p.x, p.z);
  const rect = (b) => ({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z });

  // The boxes a guard walks round: everything between his knees and his head on this storey.
  const walk = office.colliders.filter((b) => {
    if (b.max.y < y + 0.25 || b.min.y > y + 1.5) return false;    // the plinth, the ceiling, the other storey
    const l0 = frame.toLocal(b.min.x, b.min.z), l1 = frame.toLocal(b.max.x, b.max.z);
    const lz0 = Math.min(l0.z, l1.z), lz1 = Math.max(l0.z, l1.z), lx0 = Math.min(l0.x, l1.x), lx1 = Math.max(l0.x, l1.x);
    return lz0 < HZ - 0.01 && lz1 > -HZ && lx0 < HX && lx1 > -HX;   // inside the walls (the canopy, steps and ladder are not)
  }).map(rect);
  walk.push(...extra);
  const graph = buildNavGraph(walk, { margin: G.officeMargin });

  // A gate per doorway: one node in its middle and one each side along the walking line, so a route goes through, not round.
  const gates = doorGroups.filter((doors) => doors.length).map((doors) => {
    const bb = doors.reduce((u, d) => u.union(d.closed), new THREE.Box3());
    const alongX = bb.max.x - bb.min.x > bb.max.z - bb.min.z;   // the wall runs along world x
    const c = { x: (bb.min.x + bb.max.x) / 2, z: (bb.min.z + bb.max.z) / 2 };
    const a = alongX ? { x: bb.min.x, z: c.z } : { x: c.x, z: bb.min.z };
    const b = alongX ? { x: bb.max.x, z: c.z } : { x: c.x, z: bb.max.z };
    const gate = { doors, a, b, c, nodes: [], level };
    for (const s of [-0.6, 0, 0.6]) gate.nodes.push(addNode(graph, alongX ? { x: c.x, z: c.z + s } : { x: c.x + s, z: c.z }, G.officeMargin * 0.6));
    return gate;
  });

  // The rooms to search: a free spot near each one's middle.
  const free = (p, m = 0.55) => !walk.some((b) => pointInBox(p, b, m));
  const rooms = roomDefs.map((r) => {
    let best = null;
    for (let dx = -1.5; dx <= 1.5; dx += 0.25) for (let dz = -1.5; dz <= 1.5; dz += 0.25) {
      const l = { x: r.at[0] + dx, z: r.at[1] + dz };
      const p = W(l.x, l.z);
      if (l.x < r.x0 + 0.5 || l.x > r.x1 - 0.5 || l.z < r.z0 + 0.5 || l.z > r.z1 - 0.5 || !free(p)) continue;
      const d = Math.hypot(dx, dz);
      if (!best || d < best.d) best = { d, p };
    }
    return { ...r, level, point: best ? best.p : W(...r.at) };
  });
  const roomAt = (p) => {
    const l = L(p);
    return rooms.find((r) => l.x >= r.x0 - 0.06 && l.x <= r.x1 + 0.06 && l.z >= r.z0 - 0.06 && l.z <= r.z1 + 0.06) ?? null;
  };
  return { y, level, graph, boxes: walk, gates, rooms, roomAt, free };
}
