// Step 1 of a generated building: decide WHICH rooms go WHERE on a grid and
// which walls get a doorway. No 3D here, only numbers.
//
// Grid coordinates: column c grows to the east (+x), row r grows to the north
// (-z). Row 0 is the front row; the entrance door is in its south wall.
// Walls live on the lines between cells:
//   'h' edge  h:c:L   runs along x, on line L (world z = -L * cell), above column c
//   'v' edge  v:K:r   runs along z, on line K (world x =  K * cell), beside row r
// Because every new room is attached to an existing room by a doorway, every
// room can be reached from the entrance by construction (checked again below).
import { GENERATOR } from '../../data/generator.js';

const DIRS = [
  { dc: 0, dr: -1, edge: (c, r) => `h:${c}:${r}` },     // south
  { dc: 0, dr: 1, edge: (c, r) => `h:${c}:${r + 1}` },  // north
  { dc: -1, dr: 0, edge: (c, r) => `v:${c}:${r}` },     // west
  { dc: 1, dr: 0, edge: (c, r) => `v:${c + 1}:${r}` },  // east
];

// World position of the middle of an edge.
export function edgeCentre(key, cell = GENERATOR.cell) {
  const [kind, a, b] = key.split(':');
  const i = Number(a), j = Number(b);
  return kind === 'h' ? { x: (i + 0.5) * cell, z: -j * cell } : { x: i * cell, z: -(j + 0.5) * cell };
}

export function generateLayout(rng, typeCfg) {
  const { cols, rows } = GENERATOR.grid;
  const T = GENERATOR.templates;
  const cell = typeCfg.scale?.cell ?? GENERATOR.cell; // a type may use smaller rooms (see data/generator.js)
  const roomAt = new Array(cols * rows).fill(-1);
  const rooms = [];
  const doors = new Set();
  const inGrid = (c, r) => c >= 0 && c < cols && r >= 0 && r < rows;
  const at = (c, r) => (inGrid(c, r) ? roomAt[r * cols + c] : -1);

  function addRoom(tpl, c0, r0, w, d) {
    const room = { id: rooms.length, tpl, c0, r0, w, d, doors: [] };
    rooms.push(room);
    for (let r = r0; r < r0 + d; r++) for (let c = c0; c < c0 + w; c++) roomAt[r * cols + c] = room.id;
    return room;
  }
  function addDoor(key) {
    doors.add(key);
  }

  // Entrance hall in the front row, door in its south wall.
  const entranceTpl = typeCfg.entrance;
  let [w, d] = rng.pick(T[entranceTpl].sizes.filter(([a, b]) => a <= cols && b <= rows));
  const entrance = addRoom(entranceTpl, rng.int(0, cols - w), 0, w, d);
  const entranceKey = `h:${rng.int(entrance.c0, entrance.c0 + w - 1)}:0`;
  addDoor(entranceKey);

  const target = rng.int(typeCfg.rooms[0], typeCfg.rooms[1]);
  const counts = { [entranceTpl]: 1 };
  for (let tries = 0; rooms.length < target && tries < 300; tries++) {
    const choices = Object.entries(typeCfg.weights).filter(([n]) => (counts[n] ?? 0) < (T[n].max ?? 99));
    if (!choices.length) break;
    const name = rng.weighted(choices);
    [w, d] = rng.pick(T[name].sizes);
    if (T[name].rotate && rng.chance(0.5)) [w, d] = [d, w];
    // Prefer attaching to hubs (halls, corridors) so they have several doors.
    const parent = rng.weighted(rooms.map((r) => [r, T[r.tpl].hub ? 3 : 1]));

    // All free spots for this room that touch the parent, with the shared wall pieces.
    const candidates = [];
    for (let r0 = 0; r0 + d <= rows; r0++) {
      for (let c0 = 0; c0 + w <= cols; c0++) {
        let free = true;
        for (let r = r0; r < r0 + d && free; r++) for (let c = c0; c < c0 + w; c++) if (at(c, r) !== -1) free = false;
        if (!free) continue;
        const shared = [];
        for (let r = r0; r < r0 + d; r++) {
          for (let c = c0; c < c0 + w; c++) {
            for (const dir of DIRS) if (at(c + dir.dc, r + dir.dr) === parent.id) shared.push(dir.edge(c, r));
          }
        }
        if (shared.length) candidates.push({ c0, r0, shared });
      }
    }
    if (!candidates.length) continue;
    const spot = rng.pick(candidates);
    addRoom(name, spot.c0, spot.r0, w, d);
    addDoor(rng.pick(spot.shared));
    counts[name] = (counts[name] ?? 0) + 1;
  }

  // A few extra doors between rooms that already touch, so there are loops.
  const loops = [];
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      for (const dir of [DIRS[1], DIRS[3]]) { // north and east are enough: each pair counted once
        const a = at(c, r), b = at(c + dir.dc, r + dir.dr);
        const key = dir.edge(c, r);
        if (a !== -1 && b !== -1 && a !== b && !doors.has(key)) loops.push(key);
      }
    }
  }
  let extra = 0;
  for (const key of rng.shuffle(loops)) {
    if (extra >= typeCfg.maxLoops) break;
    if (rng.chance(typeCfg.loopChance)) { addDoor(key); extra++; }
  }

  // Which rooms each doorway belongs to (for keeping props away from it).
  for (const key of doors) {
    const centre = edgeCentre(key, cell);
    for (const room of rooms) {
      if (touchesEdge(room, key)) room.doors.push({ key, ...centre });
    }
  }

  const layout = { cols, rows, rooms, doors, entranceKey, roomAt, at };
  if (!allReachable(layout)) throw new Error('generator: unreachable room');
  return layout;
}

// Does this room have a cell on either side of the edge?
function touchesEdge(room, key) {
  const [kind, a, b] = key.split(':');
  const i = Number(a), j = Number(b);
  const inside = (c, r) => c >= room.c0 && c < room.c0 + room.w && r >= room.r0 && r < room.r0 + room.d;
  return kind === 'h' ? inside(i, j) || inside(i, j - 1) : inside(i, j) || inside(i - 1, j);
}

// Walk through the doorways from the entrance room: did we see every room?
function allReachable(layout) {
  const { rooms, doors } = layout;
  const seen = new Set([0]);
  const queue = [0];
  while (queue.length) {
    const room = rooms[queue.pop()];
    for (const dr of room.doors) {
      for (const other of rooms) {
        if (!seen.has(other.id) && other.doors.some((o) => o.key === dr.key)) {
          seen.add(other.id);
          queue.push(other.id);
        }
      }
    }
  }
  // The entrance door is only on the entrance room, so a lone door key does not link anything.
  return seen.size === rooms.length && doors.size >= rooms.length - 1;
}
