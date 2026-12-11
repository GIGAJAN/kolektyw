// Depot 6 hall cells (#376, DEPOT6_BUILD.md 3.3): the shell is always drawn with its zone; the INTERIOR of a cell
// (floor now, machines later) is drawn only when you are inside the cell or within OPEN_RANGE of one of its openings.
import { createZone } from '../depot2/kit.js';
import { wall } from '../depot2/worksKit.js';
import { BACK } from '../../data/depot6/buildings.js';
import * as S from '../../data/depot6/shells.js';

const onBoundary = (d, r) => {   // is this door in one of the rect's four walls?
  const inRange = (v, a, b) => v >= a - 0.02 && v <= b + 0.02;
  if (d.axis === 'z') return (Math.abs(d.c - r.x0) < 0.05 || Math.abs(d.c - r.x1) < 0.05) && inRange(d.z, r.z0, r.z1);
  return (Math.abs(d.c - r.z0) < 0.05 || Math.abs(d.c - r.z1) < 0.05) && inRange(d.x, r.x0, r.x1);
};

/** The zaplecze rooms: thin walls between rooms and along the row line, with the BACK.doors gaps. */
function partitions(zone) {
  const T = S.INNER_T, h = S.INNER_H, col = S.COLOR.silicate, { z0, row, z1, rooms } = BACK;
  const xs = [...new Set(rooms.flatMap(([a, b]) => [a, b]))].filter((x) => x > rooms[0][0] && x < rooms.at(-1)[1]);
  for (const x of xs) wall(zone, 'z', z0 + S.WALL_T / 2, row, x - T / 2, x + T / 2, h, col);
  for (const [a, b, no] of rooms) {   // a numbered room has a wall towards the corridor; a passage stays open
    if (!no) continue;
    const gaps = BACK.doors.filter((d) => d[1] === row && d[3] === row && d[0] >= a - 0.01 && d[2] <= b + 0.01)
      .map((d) => ({ a: d[0], b: d[2], top: S.DOOR.top })).sort((p, q) => p.a - q.a);
    wall(zone, 'x', a - T / 2, b + T / 2, row - T / 2, row + T / 2, h, col, gaps);
  }
}

/** rectsById: id -> [rect...] (wall rectangles); doors: normalised door list. */
export function buildCells(rectsById, doors, colliders) {
  const cells = [];
  for (const [id, members] of Object.entries(S.CELLS)) {
    const rs = members.flatMap((m) => rectsById[m] ?? []);
    const rect = { x0: Math.min(...rs.map((r) => r.x0)), x1: Math.max(...rs.map((r) => r.x1)), z0: Math.min(...rs.map((r) => r.z0)), z1: Math.max(...rs.map((r) => r.z1)) };
    const zone = createZone(`cell_${id}`, rect, colliders);
    zone.group.name = `cell_${id}`;
    for (const r of rs) zone.box(r.x0, r.x1, 0, S.FLOOR_H, r.z0, r.z1, S.COLOR.concrete, false, false);   // walls stand inside the rect
    if (id === 'zaplecze') partitions(zone);
    zone.bake();
    const openings = [], seen = new Set();
    for (const d of doors) {
      if (!rs.some((r) => onBoundary(d, r))) continue;
      const k = `${d.x.toFixed(2)},${d.z.toFixed(2)}`;
      if (!seen.has(k)) { seen.add(k); openings.push({ x: d.x, z: d.z }); }
    }
    cells.push({ id, rect, interior: zone.group, openings });
  }
  return cells;
}

/** Switch every interior on/off for a player at (px, pz). */
export function updateCells(cells, px, pz) {
  for (const c of cells) {
    const r = c.rect;
    let on = px >= r.x0 && px <= r.x1 && pz >= r.z0 && pz <= r.z1;
    for (let i = 0; !on && i < c.openings.length; i++) on = Math.hypot(px - c.openings[i].x, pz - c.openings[i].z) < S.OPEN_RANGE;
    c.interior.visible = on;
  }
}
