// How the guards move INSIDE the goods shed and its south annex (issue #231, stage 5, part B).
// Outdoors the whole building is one solid block (its navBox). Inside, one walkable-points map (navGraph.js) made of
// the crates, drums and heaps plus the inner wall faces, so a route goes round the crates and never hugs the outside
// of a wall. The wide arch between the old shed and the annex is open: the wall stubs beside it are boxes, the gap
// between them is not. Search rooms: the old shed's north half, its south half, the annex.
// The shed object itself is the "room" (inside / inDoorway / door / leg for the dock steps: depotWarehouse.js).
import * as THREE from 'three';
import { GUARD_TUNING as G } from '../data/guards.js';
import { FLOOR } from './depotWarehouseParts.js';
import { buildNavGraph, addNode } from './navGraph.js';
import { pointInBox } from './navObstacles.js';

const DX = 5, DZ = 12, T = 0.3, AZ = -24;   // the shed's half sizes, wall thickness, annex south end (depotWarehouse.js)
const ARCH = 2.8;                            // half width of the arch in the old south wall
const DOOR_GAP = 1.1;                        // m either side of the back door's middle that is left open in the east wall

// Search rooms in the shed's local frame: where to look (a free spot near `at` is picked).
const ROOMS = [
  { name: 'shedNorth', x0: -DX + T, x1: DX - T, z0: 0, z1: DZ - T, at: [0, 5] },
  { name: 'shedSouth', x0: -DX + T, x1: DX - T, z0: -DZ + T, z1: 0, at: [0, -6] },
  { name: 'annex', x0: -DX + T, x1: DX - T, z0: AZ + T, z1: -DZ - T, at: [0, -18] },
];

const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

/** @param shed  the placed goods shed (depotWarehouse.js after place()) */
export function createShedNav(shed) {
  // Its centre in the world, from the navBox's north-east corner.
  const cx = shed.navBox.x1 - DX, cz = shed.navBox.z1 - DZ;
  const X0 = (lx) => cx + lx, Z0 = (lz) => cz + lz;
  const R = (x0, z0, x1, z1) => ({ x0: X0(x0), z0: Z0(z0), x1: X0(x1), z1: Z0(z1) });
  // The inner faces of the walls as thin boxes just outside them: a crate stacked against a wall must not put route nodes behind it.
  const dz = shed.door.in.z - cz;
  const walls = [
    R(-DX - 1, AZ - 1, -DX + T, DZ + 1),                           // west (the track side: its gate is shut to guards)
    R(-DX - 1, DZ - T, DX + 1, DZ + 1),                            // north gable
    R(-DX - 1, AZ - 1, DX + 1, AZ + T),                            // annex south end
    R(DX - T, AZ - 1, DX + 1, dz - DOOR_GAP),                      // east, either side of the back door
    R(DX - T, dz + DOOR_GAP, DX + 1, DZ + 1),
  ];
  // Everything solid wholly inside the walls: the crates, drums and heaps (not only the ones the yard map knows: some have no nav
  // box), and the wall stubs beside the arch (shed.innerNavBoxes has them: they stand in the wall line, so not "wholly inside").
  const stubs = [R(-DX, -DZ, -ARCH, -DZ + T), R(ARCH, -DZ, DX, -DZ + T)];
  const things = shed.colliders
    .filter((b) => b.max.y > 0.5 && b.min.y < FLOOR + 1.5 && [[b.min.x, b.min.z], [b.max.x, b.max.z]].every(([x, z]) => shed.inside({ x, z }, 0.05)))
    .map((b) => ({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z }));
  const boxes = [...things, ...stubs, ...walls];
  const graph = buildNavGraph(boxes, { margin: G.officeMargin });
  // A node in the middle of the arch (and one each side) so a route goes through it.
  for (const z of [-DZ + 0.8, -DZ, -DZ - 0.8]) addNode(graph, { x: X0(0), z: Z0(z) }, G.officeMargin * 0.6);

  const free = (p, m = 0.6) => !things.some((b) => pointInBox(p, b, m));
  const rooms = ROOMS.map((r) => {
    let best = null;
    for (let ddx = -2.5; ddx <= 2.5; ddx += 0.25) for (let ddz = -2.5; ddz <= 2.5; ddz += 0.25) {
      const lx = r.at[0] + ddx, lz = r.at[1] + ddz;
      const p = { x: X0(lx), z: Z0(lz) };
      if (lx < r.x0 + 0.8 || lx > r.x1 - 0.8 || lz < r.z0 + 0.8 || lz > r.z1 - 0.8 || !free(p)) continue;
      const d = Math.hypot(ddx, ddz);
      if (!best || d < best.d) best = { d, p };
    }
    const p = best ? best.p : { x: X0(r.at[0]), z: Z0(r.at[1]) };
    return { ...r, point: new THREE.Vector3(p.x, FLOOR, p.z) };
  });
  const roomAt = (p) => {
    const lz = p.z - cz;
    return rooms.find((r) => lz >= r.z0 - 0.3 && lz < r.z1 + 0.3) ?? rooms[0];
  };
  const floor = { y: FLOOR };

  return {
    room: shed, graph, rooms, floor,
    /** Where he heads for to get from `from` (inside) to `goal`: the map of the shed; a goal outside (the doorway) straight on. */
    leg(from, goal) {
      return shed.inside(goal) ? { goal, graph, floor } : { goal, graph: null };
    },
    /** Search spots for a guard who lost you at `at` (inside): the part you were in first, then the others, nearest first. */
    searchPoints(from, at, count) {
      const first = roomAt(at);
      const rest = rooms.filter((r) => r !== first).sort((u, v) => ground(u.point, first.point) - ground(v.point, first.point));
      return [first, ...rest].slice(0, count).map((r) => ({ x: r.point.x, y: FLOOR, z: r.point.z, spot: null, lookFor: G.officeLookFor, room: r.name }));
    },
  };
}
