// How the guards move INSIDE the depot office (issue #231, stages 4-5).
// Outdoors the whole office is one solid block (its navBox). This file makes the office a "room" for the
// guards (same idea as the goods shed: a door point outside, one just inside, hutVia0 in guardAI.js routes
// through them), plus one walkable-points map (navGraph.js) per storey (officeNavFloor.js) made from its own walls,
// partitions and furniture, with a gate node in every doorway, the doors a guard opens on his way
// (never the toilet cubicles), the floor height he stands on (the stairs are a ramp), the rooms he searches and
// what blocks his eyes inside, between the storeys too (the slab, except up the stairwell).
// Between the storeys he walks the stairs in a straight line (leg()): the maps know nothing of them.
// Everything is in the building's local frame (depotOffice.js: x across, z along, the entrance in the +z wall)
// and handed to the game in world coordinates through office.frame.
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { GUARD_TUNING as G } from '../data/guards.js';
import { LV, PL, STAIRS } from './depotOfficeShell.js';
import { findPath } from './navGraph.js';
import { buildFloor } from './officeNavFloor.js';

const { F1, C1, F2, C2 } = LV;
const HX = O.W / 2, HZ = O.D / 2, IX = HX - O.T, IZ = HZ - O.T;
const OUT_Z = HZ + 2.4;      // the doorstep outside: a little past the canopy steps (and the office's navBox)
const IN_Z = IZ - 0.6;       // just inside the front door
const UPPER_Y = F1 + 2.4;    // a TARGET (your eye, or a search point) this high is upstairs
const UPPER_FEET = F1 + 1.5; // a WALKER whose feet are this high is on the upper storey (half way up the stairs)
const MOUTH = 0.9;           // m before the foot / past the head of the stairs where he stops following the map and takes the stairs
const SIDE = 0.25;           // m he keeps off the stairs' sides on that way

// The rooms: where to look (a free spot near each one's middle is picked in officeNavFloor.js).
const GROUND_ROOMS = [
  { name: 'hall', x0: -IX, x1: IX, z0: PL.hz + 0.06, z1: IZ, at: [0, 5.6] },
  { name: 'corridor', x0: -IX, x1: PL.cx - 0.06, z0: -IZ, z1: PL.hz - 0.06, at: [-3.1, 0.4] },
  { name: 'office', x0: PL.cx + 0.06, x1: IX, z0: PL.pa + 0.06, z1: PL.hz - 0.06, at: [1.6, 1.4] },
  { name: 'canteen', x0: PL.cx + 0.06, x1: IX, z0: PL.pb + 0.06, z1: PL.pa - 0.06, at: [1.4, -1.7] },
  { name: 'toilet', x0: PL.cx + 0.06, x1: IX, z0: -IZ, z1: PL.pb - 0.06, at: [0.6, -4.4] },
];
const UPPER_ROOMS = [
  { name: 'upperHall', x0: -IX, x1: IX, z0: PL.hz + 0.06, z1: IZ, at: [0, 5.6] },
  { name: 'upperCorridor', x0: -IX, x1: PL.cx - 0.06, z0: -IZ, z1: PL.hz - 0.06, at: [-3.1, 0.4] },
  { name: 'manager', x0: PL.cx + 0.06, x1: IX, z0: PL.pa2 + 0.06, z1: PL.hz - 0.06, at: [1.6, 0.9] },
  { name: 'meeting', x0: PL.cx + 0.06, x1: IX, z0: -IZ, z1: PL.pa2 - 0.06, at: [1.0, -2.4] },
];

const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
// Do the segments a-b and c-d cross?
function segCross(a, b, c, d) {
  const o = (p, q, r) => (q.x - p.x) * (r.z - p.z) - (q.z - p.z) * (r.x - p.x);
  return o(a, b, c) * o(a, b, d) < 0 && o(c, d, a) * o(c, d, b) < 0;
}

/**
 * @param office  the placed office (depotOffice.js place()): colliders, doors, frame
 * @returns { room, graph, upperGraph, floors, gates, floorAt, leg, ... } see the bottom
 */
export function createOfficeNav(office) {
  const { frame } = office;
  const S = STAIRS, zMid = (S.z0 + S.z1) / 2;
  const W = (lx, lz, y = 0) => { const p = frame.toWorld(lx, lz); return new THREE.Vector3(p.x, y, p.z); };
  const L = (p) => frame.toLocal(p.x, p.z);
  const inLocal = (p, m = 0) => { const l = L(p); return Math.abs(l.x) < IX + m && Math.abs(l.z) < IZ + m; };

  // ---- the two storeys: maps, gates, rooms ----
  // The toilet cubicles are never entered: their (always shut) doors are walls here.
  const cubicles = office.doors.filter((d) => d.closed.min.y > F1 + 0.3 && d.closed.min.y < C1 - 1);
  const rectOf = (b) => ({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z });
  // The stairwell hole is a wall on the upper map: he goes into it by the stairs only.
  const hole = rectOf(frame.box(new THREE.Box3(new THREE.Vector3(S.x0, F2, S.z0), new THREE.Vector3(S.x1, F2 + 1, S.z1))));
  const groundDoors = office.doors.filter((d) => d.closed.min.y < F1 + 0.1 && d.closed.max.y > F1 + 2);
  const front = groundDoors.filter((d) => d.onUse);   // the front door: both leaves are one gate
  const upperDoors = office.doors.filter((d) => d.closed.min.y < F2 + 0.1 && d.closed.min.y > F2 - 0.1 && d.closed.max.y > F2 + 2);
  const low = buildFloor(office, {
    y: F1, level: 'ground', roomDefs: GROUND_ROOMS, extra: cubicles.map((d) => rectOf(d.closed)),
    doorGroups: [front, ...groundDoors.filter((d) => !d.onUse).map((d) => [d])],
  });
  const up = buildFloor(office, {
    y: F2, level: 'upper', roomDefs: UPPER_ROOMS, extra: [hole],
    doorGroups: upperDoors.map((d) => [d]),
  });
  const floors = { ground: low, upper: up };
  const gates = [...low.gates, ...up.gates];
  const rooms = [...low.rooms, ...up.rooms];

  // ---- what blocks his eyes inside: partitions, the stairs, the slab between the storeys, shut doors (outer walls are the seal's business) ----
  const wallBoxes = office.colliders.filter((b) => {
    const l0 = frame.toLocal(b.min.x, b.min.z), l1 = frame.toLocal(b.max.x, b.max.z);
    if (!(Math.abs(l0.x) < IX + 0.01 && Math.abs(l1.x) < IX + 0.01 && Math.abs(l0.z) < IZ + 0.01 && Math.abs(l1.z) < IZ + 0.01)) return false;
    const spans = (y) => b.max.y >= y + 1.8 && b.min.y <= y + 1.2;       // a wall across the eye line of that storey
    return spans(F1) || spans(F2) || (b.min.y >= C1 - 0.05 && b.max.y <= F2 + 0.05);   // ...or the slab (with its stairwell hole)
  });
  const doorBoxes = [...groundDoors, ...upperDoors].map((d) => d.collider);   // live: empty while the door is open
  const ray = new THREE.Ray(), hitP = new THREE.Vector3(), eye = new THREE.Vector3(), tgt = new THREE.Vector3();

  const door = { in: W(0, IN_Z, F1), out: W(0, OUT_Z, 0) };
  // Both ends of the stairs: he stands here, the stairs themselves are walked in a straight line.
  const stairFoot = W(S.x0 - 0.6, zMid, F1);
  stairFoot.standIn = true;
  const stairHead = W(S.x1 + 0.5, zMid, F2);
  stairHead.standIn = true;
  const onRamp = (l) => l.x >= S.x0 && l.x <= S.x1 && l.z >= S.z0 && l.z <= S.z1;
  const inLane = (l) => l.z > S.z0 + SIDE && l.z < S.z1 - SIDE;

  // Which storey is a walker (feet) / a target (your eye, a search point) on? Roof and outdoors count as ground / upper by height.
  const levelOf = (p, target = false) => (p.y ?? 0) > (target ? UPPER_Y : UPPER_FEET) ? 'upper' : 'ground';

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
    room, graph: low.graph, upperGraph: up.graph, floors, boxes: low.boxes, gates, door, stairFoot, stairHead, rooms, cubicles,
    /** Is p (a target) on the upper storey or above (the roof counts: nobody reaches it, he looks for you upstairs)? */
    upstairs: (p) => (p.y ?? 0) > UPPER_Y && inLocal(p),
    levelOf,
    /** Are a (a guard, feet) and t (you, eye) both inside the office's walls and t under its roof (not on it)? */
    shares: (a, t) => inLocal(a) && inLocal(t) && t.y < C2 + 0.5,
    /** How far your feet are above his (negative: below), for you inside with him. */
    levelGap: (a, t) => (t.y - 1.6) - (a.y ?? F1),
    /**
     * The floor under (x, z) for a walker at height y: the plinth or the upper floor inside (the storey he is on), the
     * stairs a ramp from the hall floor to the upper floor, a ramp over the two steps in front; null elsewhere.
     */
    floorAt(x, z, y = F1) {
      const l = L({ x, z });
      if (Math.abs(l.x) <= HX && Math.abs(l.z) <= HZ) {
        if (onRamp(l)) return Math.min(F2, Math.max(F1, F1 + (l.x - S.x0) / (S.x1 - S.x0) * (F2 - F1)));
        return y > UPPER_FEET ? F2 : F1;
      }
      if (Math.abs(l.x) <= 1.9 && l.z > HZ && l.z < HZ + 1.2) return F1 * (HZ + 1.2 - l.z) / 1.2;
      return null;
    },
    /**
     * Where he heads for to get from `from` to `target` (both inside the office): { goal, graph }. On the stairs and
     * at their ends it is the other end in a straight line (graph null); otherwise the map of his storey, with the
     * foot / head of the stairs as the goal if the target is on the other storey.
     */
    leg(from, target) {
      const lf = levelOf(from), lt = levelOf(target, true);
      const l = L(from);
      if (onRamp(l)) return { goal: lt === 'upper' ? stairHead : stairFoot, graph: null };
      if (lf === 'ground') {
        if (lt === 'ground') return { goal: target, graph: low.graph, floor: low };
        if (inLane(l) && l.x > S.x0 - MOUTH && l.x < S.x0) return { goal: stairHead, graph: null };
        return { goal: stairFoot, graph: low.graph, floor: low };
      }
      if (lt === 'upper') return { goal: target, graph: up.graph, floor: up };
      if (inLane(l) && l.x > S.x1 && l.x < S.x1 + MOUTH) return { goal: stairFoot, graph: null };
      return { goal: stairHead, graph: up.graph, floor: up };
    },
    /** A closed gate (on his storey) his next stretch from -> to crosses and he is close to (else null). Opening it is the caller's job. */
    gateAhead(from, to, reach = G.doorReach) {
      const lf = levelOf(from);
      for (const g of gates) {
        if (g.level !== lf || g.doors.every((d) => d.open) || ground(from, g.c) > reach) continue;
        if (segCross(from, to, g.a, g.b)) return g;
      }
      return null;
    },
    /** His eyes (feet at a) to a point of you: true if a wall, the stairs, the floor or a shut room door is in the way. Only for you inside. */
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
    /**
     * Search spots for a guard who lost you at `at` (inside): that room first, then the others on the same storey,
     * nearest first, then (if there is room in the list) the other storey's. Each point carries its floor height y.
     */
    searchPoints(from, at, count) {
      const lv = levelOf(at, true);
      const mine = lv === 'upper' ? up : low, other = lv === 'upper' ? low : up;
      const first = mine.roomAt(at) ?? mine.rooms[0];
      const byDist = (list) => list.filter((r) => r !== first).sort((u, v) => ground(u.point, first.point) - ground(v.point, first.point));
      return [first, ...byDist(mine.rooms), ...byDist(other.rooms)].slice(0, count)
        .map((r) => ({ x: r.point.x, y: r.point.y, z: r.point.z, spot: null, lookFor: G.officeLookFor, room: r.name }));
    },
    /** Test helper: the route inside on one storey, as the points of the polyline. */
    route(from, to, floor = low) { return findPath(floor.graph, from, to).pts; },
  };
}
