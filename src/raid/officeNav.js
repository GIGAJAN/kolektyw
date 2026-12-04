// How the guards move INSIDE the depot office's ground floor (issue #231, stage 4).
// Outdoors the whole office is one solid block (its navBox). This file makes the office a "room" for the
// guards (same idea as the goods shed: a door point outside, one just inside, hutVia0 in guardAI.js routes
// through them), plus a second walkable-points map (navGraph.js) of the ground floor made from its own walls,
// partitions, stairs and furniture, with a gate node in every doorway, the doors a guard opens on his way
// (never the toilet cubicles), the floor height he stands on, the rooms he searches and what blocks his eyes inside.
// Everything is in the building's local frame (depotOffice.js: x across, z along, the entrance in the +z wall)
// and handed to the game in world coordinates through office.frame. Upper floor and stairs: stage 5, not here.
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { GUARD_TUNING as G } from '../data/guards.js';
import { LV, PL, STAIRS } from './depotOfficeShell.js';
import { buildNavGraph, addNode, findPath } from './navGraph.js';
import { pointInBox } from './navObstacles.js';

const { F1, C1 } = LV;
const HX = O.W / 2, HZ = O.D / 2, IX = HX - O.T, IZ = HZ - O.T;
const OUT_Z = HZ + 2.4;      // the doorstep outside: a little past the canopy steps (and the office's navBox)
const IN_Z = IZ - 0.6;       // just inside the front door
const UPPER_Y = F1 + 2.4;    // a target this high is upstairs

// The ground-floor rooms: where to look (a free spot near each one's middle is picked below).
const ROOMS = [
  { name: 'hall', x0: -IX, x1: IX, z0: PL.hz + 0.06, z1: IZ, at: [0, 5.6] },
  { name: 'corridor', x0: -IX, x1: PL.cx - 0.06, z0: -IZ, z1: PL.hz - 0.06, at: [-3.1, 0.4] },
  { name: 'office', x0: PL.cx + 0.06, x1: IX, z0: PL.pa + 0.06, z1: PL.hz - 0.06, at: [1.6, 1.4] },
  { name: 'canteen', x0: PL.cx + 0.06, x1: IX, z0: PL.pb + 0.06, z1: PL.pa - 0.06, at: [1.4, -1.7] },
  { name: 'toilet', x0: PL.cx + 0.06, x1: IX, z0: -IZ, z1: PL.pb - 0.06, at: [0.6, -4.4] },
];

const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
// Do the segments a-b and c-d cross?
function segCross(a, b, c, d) {
  const o = (p, q, r) => (q.x - p.x) * (r.z - p.z) - (q.z - p.z) * (r.x - p.x);
  return o(a, b, c) * o(a, b, d) < 0 && o(c, d, a) * o(c, d, b) < 0;
}

/**
 * @param office  the placed office (depotOffice.js place()): colliders, doors, frame
 * @returns { room, graph, boxes, gates, floorAt, ... } see the bottom
 */
export function createOfficeNav(office) {
  const { frame } = office;
  const W = (lx, lz, y = 0) => { const p = frame.toWorld(lx, lz); return new THREE.Vector3(p.x, y, p.z); };
  const L = (p) => frame.toLocal(p.x, p.z);
  const inLocal = (p, m = 0) => { const l = L(p); return Math.abs(l.x) < IX + m && Math.abs(l.z) < IZ + m; };

  // ---- the boxes a guard walks round on the ground floor (world rectangles) ----
  const rect = (b) => ({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z });
  const walk = office.colliders.filter((b) => {
    if (b.max.y < F1 + 0.25 || b.min.y > F1 + 1.5) return false;    // the plinth, the ceiling, the upper floor
    const l0 = frame.toLocal(b.min.x, b.min.z), l1 = frame.toLocal(b.max.x, b.max.z);
    const lz0 = Math.min(l0.z, l1.z), lz1 = Math.max(l0.z, l1.z), lx0 = Math.min(l0.x, l1.x), lx1 = Math.max(l0.x, l1.x);
    return lz0 < HZ - 0.01 && lz1 > -HZ && lx0 < HX && lx1 > -HX;   // inside the walls (the canopy, steps and ladder are not)
  }).map(rect);
  // The toilet cubicles are never entered: their (always shut) doors are walls here.
  const cubicles = office.doors.filter((d) => d.closed.min.y > F1 + 0.3 && d.closed.min.y < C1 - 1);
  for (const d of cubicles) walk.push(rect(d.closed));
  const graph = buildNavGraph(walk, { margin: G.officeMargin });

  // ---- the doors a guard opens: the front door (both leaves) and every ground-floor room door ----
  const groundDoors = office.doors.filter((d) => d.closed.min.y < F1 + 0.1 && d.closed.max.y > F1 + 2);
  const front = groundDoors.filter((d) => d.onUse);
  const gates = [front, ...groundDoors.filter((d) => !d.onUse).map((d) => [d])].map((doors) => {
    const bb = doors.reduce((u, d) => u.union(d.closed), new THREE.Box3());
    const alongX = bb.max.x - bb.min.x > bb.max.z - bb.min.z;   // the wall runs along world x
    const c = { x: (bb.min.x + bb.max.x) / 2, z: (bb.min.z + bb.max.z) / 2 };
    const a = alongX ? { x: bb.min.x, z: c.z } : { x: c.x, z: bb.min.z };
    const b = alongX ? { x: bb.max.x, z: c.z } : { x: c.x, z: bb.max.z };
    const gate = { doors, a, b, c, nodes: [] };
    // One node in the doorway's middle and one each side along the walking line, so a route goes through, not round.
    for (const s of [-0.6, 0, 0.6]) gate.nodes.push(addNode(graph, alongX ? { x: c.x, z: c.z + s } : { x: c.x + s, z: c.z }, G.officeMargin * 0.6));
    return gate;
  });

  // ---- the rooms to search: a free spot near each one's middle ----
  const free = (p, m = 0.55) => !walk.some((b) => pointInBox(p, b, m));
  const rooms = ROOMS.map((r) => {
    let best = null;
    for (let dx = -1.5; dx <= 1.5; dx += 0.25) for (let dz = -1.5; dz <= 1.5; dz += 0.25) {
      const p = W(r.at[0] + dx, r.at[1] + dz);
      const l = { x: r.at[0] + dx, z: r.at[1] + dz };
      if (l.x < r.x0 + 0.5 || l.x > r.x1 - 0.5 || l.z < r.z0 + 0.5 || l.z > r.z1 - 0.5 || !free(p)) continue;
      const d = Math.hypot(dx, dz);
      if (!best || d < best.d) best = { d, p };
    }
    return { ...r, point: best ? best.p : W(...r.at) };
  });
  const roomAt = (p) => {
    const l = L(p);
    return rooms.find((r) => l.x >= r.x0 - 0.06 && l.x <= r.x1 + 0.06 && l.z >= r.z0 - 0.06 && l.z <= r.z1 + 0.06) ?? null;
  };

  // ---- what blocks his eyes inside: partitions, the stairs, shut doors (outer walls are the seal's business) ----
  const wallBoxes = office.colliders.filter((b) => {
    if (b.max.y < F1 + 1.8 || b.min.y > F1 + 1.2) return false;
    const l0 = frame.toLocal(b.min.x, b.min.z), l1 = frame.toLocal(b.max.x, b.max.z);
    return Math.abs(l0.x) < IX + 0.01 && Math.abs(l1.x) < IX + 0.01 && Math.abs(l0.z) < IZ + 0.01 && Math.abs(l1.z) < IZ + 0.01;
  });
  const doorBoxes = groundDoors.map((d) => d.collider);   // live: empty while the door is open
  const ray = new THREE.Ray(), hitP = new THREE.Vector3(), eye = new THREE.Vector3(), tgt = new THREE.Vector3();

  const door = { in: W(0, IN_Z, F1), out: W(0, OUT_Z, 0) };
  const stairFoot = W(STAIRS.x0 - 0.6, STAIRS.z0 + 0.7, F1);   // the bottom of the stairs: he stands here and looks up
  stairFoot.standIn = true;

  const room = {
    // The ground floor between the inner faces (the doorway doesn't count: see inDoorway).
    inside: (p, m = 0) => inLocal(p, m),
    // The wall's thickness, the canopy and its steps, up to the doorstep outside: where he is neither in nor out.
    inDoorway(p) { const l = L(p); return Math.abs(l.x) < 1.4 && l.z > IN_Z - 0.2 && l.z < OUT_Z + 0.1; },
    beforeOut: (p) => L(p).z < OUT_Z - 0.3,
    door,
    noWall: true,   // you see into it through the open door and its windows (navObstacles.js seal), not "wall between inside and outside"
  };

  return {
    room, graph, boxes: walk, gates, door, stairFoot, rooms, cubicles,
    /** Is p upstairs (a floor stage 5 does)? */
    upstairs: (p) => (p.y ?? 0) > UPPER_Y && inLocal(p),
    /** The floor under (x, z): the plinth inside, a ramp over the two steps in front; null elsewhere. */
    floorAt(x, z) {
      const l = L({ x, z });
      if (Math.abs(l.x) <= HX && Math.abs(l.z) <= HZ) return F1;
      if (Math.abs(l.x) <= 1.9 && l.z > HZ && l.z < HZ + 1.2) return F1 * (HZ + 1.2 - l.z) / 1.2;
      return null;
    },
    /** A closed gate his next stretch from -> to crosses and he is close to (else null). Opening it is the caller's job. */
    gateAhead(from, to, reach = G.doorReach) {
      for (const g of gates) {
        if (g.doors.every((d) => d.open) || ground(from, g.c) > reach) continue;
        if (segCross(from, to, g.a, g.b)) return g;
      }
      return null;
    },
    /** His eyes (feet at a) to a point of you: true if a wall, the stairs or a shut room door is in the way. Only for you inside. */
    blocked(a, t) {
      if (!inLocal(t, 0.1)) return false;   // (from outside, the seal in navObstacles.js has already let the open door through)
      eye.set(a.x, (a.y ?? F1) + 1.6, a.z);
      tgt.set(t.x, t.y, t.z).sub(eye);
      const dist = tgt.length();
      ray.set(eye, tgt.normalize());
      for (const b of [...wallBoxes, ...doorBoxes]) {
        if (b.isEmpty() || b.containsPoint(eye)) continue;
        if (ray.intersectBox(b, hitP) && hitP.distanceTo(eye) < dist - 0.05) return true;
      }
      return false;
    },
    /** Search spots for a guard who lost you at `at` (inside): that room first, then the others, nearest first. */
    searchPoints(from, at, count) {
      const first = roomAt(at) ?? rooms[0];
      const rest = rooms.filter((r) => r !== first).sort((u, v) => ground(u.point, first.point) - ground(v.point, first.point));
      return [first, ...rest].slice(0, count).map((r) => ({ x: r.point.x, z: r.point.z, spot: null, lookFor: G.officeLookFor, room: r.name }));
    },
    /** Test helper: the route inside, as the points of the polyline. */
    route(from, to) { return findPath(graph, from, to).pts; },
  };
}
