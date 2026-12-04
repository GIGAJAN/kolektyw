// The office's shell: outer walls with the window holes, the partitions, the floor slab
// with its stairwell, the stairs, the flat roof with its parapet. All in the building's local
// frame (x across 9 m, z along 14 m, the entrance in the +z wall); see data/depotOffice.js.
//
// Floors (y): F1 ground floor on a 0.3 m plinth, C1 its ceiling, F2 the upper floor, C2 its ceiling,
// ROOF the top of the roof. The player's physics only knows boxes (playerControls.js), so
// everything you walk on or bump into here is a Box3, with one exception: the stairs are
// eleven solid boxes, each 0.3 m higher than the one before (less than a step, so you just walk up).
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { COL, mat, slab, put, buildWall, tiledBox, boardMaterial, BOARD_TILE, brickMaterial } from './depotOfficeParts.js';
import { WINDOWS, windowsOn, holeOf } from './depotOfficeWindows.js';

const HX = O.W / 2, HZ = O.D / 2, T = O.T, P = O.P;
const IX = HX - T, IZ = HZ - T;                       // inner faces: 4.2, 6.7
export const LV = { F1: O.F1, C1: O.F1 + O.STOREY, F2: O.F1 + O.STOREY + O.SLAB, C2: O.F1 + 2 * O.STOREY + O.SLAB, ROOF: O.F1 + 2 * O.STOREY + O.SLAB + O.ROOF_T };
const { F1, C1, F2, C2, ROOF } = LV;

// Where the partitions stand (centre lines) and their inner faces.
// Sized for the player's 0.35 m radius: aisles 1.2 m or more, doors 1.2 m, corridor 2 m.
export const PL = {
  cx: -2.1,             // the corridor's east wall (corridor 2.04 m wide)
  hz: 3.04,             // the wall between the entrance hall and the rooms
  pa: 0.0, pb: -3.42,   // ground: office | canteen | toilet
  pa2: -1.1,            // upper: manager | meeting room
};
const cxW = PL.cx - P / 2, cxE = PL.cx + P / 2;       // -2.16, -2.04
const hzS = PL.hz - P / 2, hzN = PL.hz + P / 2;       // 2.98, 3.10
const pbS = PL.pb - P / 2, pbN = PL.pb + P / 2;       // -3.48, -3.36

export const DOORS = {   // doorways in the partitions along x = -2.1: z centre
  ground: [{ z: 1.5 }, { z: -1.7 }, { z: -4.35 }],
  upper: [{ z: 1.5 }, { z: -3.6 }],
};
const DOOR_W = 1.3, DOOR_H = 2.1;

// The stairs: 11 steps along x in the hall, against the hz wall, going up eastwards, from the hall floor to the
// upper floor. 1.4 m wide; below them the hall is open (bottom landing), above them 1.3 m of upper floor (top landing).
export const STAIRS = { x1: IX - 1.3, z0: hzN, z1: hzN + 1.4, n: 11 };
STAIRS.x0 = STAIRS.x1 - STAIRS.n * O.STAIR_RUN;       // -0.29 .. 2.9

export function buildShell(ctx) {
  const g = ctx.group;
  const doorHole = (d, floor) => ({ a0: d.z - DOOR_W / 2, a1: d.z + DOOR_W / 2, y0: floor, y1: floor + DOOR_H, door: true });
  const windowHoles = (wall) => windowsOn(wall).map(holeOf);
  const inst = (a0, a1, y0, y1) => ({ a0, a1, style: 'inst', y0, y1 });
  const tile = (a0, a1, y0, y1) => ({ a0, a1, style: 'tile', y0, y1 });
  const both = (a0, a1) => [inst(a0, a1, F1, C1), inst(a0, a1, F2, C2)];

  // ---- the plinth: you walk on the ground floor at F1 ----
  ctx.solid(-HX, HX, 0, F1, -HZ, HZ);

  // ---- outer walls (bricks run from the ground to the roof; the skins are per floor) ----
  const entrance = { a0: -0.9, a1: 0.9, y0: F1, y1: F1 + 2.2, door: true };
  const core = { y0: 0, y1: C2 + 0.1, ext: true };   // the tar-paper roof slab sits on top
  const collide = [0, ROOF];
  buildWall(ctx, { axis: 'x', c: HZ - T / 2, a0: -HX, a1: HX, t: T, core, collide, holes: [...windowHoles('N'), entrance], skins: { neg: both(-IX, IX) } });
  buildWall(ctx, { axis: 'x', c: -HZ + T / 2, a0: -HX, a1: HX, t: T, core, collide, holes: windowHoles('S'),
    skins: { pos: [inst(-IX, cxW, F1, C1), tile(cxE, IX, F1, C1), inst(-IX, IX, F2, C2)] } });
  buildWall(ctx, { axis: 'z', c: -HX + T / 2, a0: -IZ, a1: IZ, t: T, core, collide, holes: windowHoles('W'), skins: { pos: both(-IZ, IZ) } });
  buildWall(ctx, { axis: 'z', c: HX - T / 2, a0: -IZ, a1: IZ, t: T, core, collide, holes: windowHoles('E'),
    skins: { neg: [tile(-IZ, pbS, F1, C1), inst(pbS, IZ, F1, C1), inst(-IZ, IZ, F2, C2)] } });

  // ---- partitions ----
  const part = { ext: false };
  const gz = (arr, floor) => arr.map((d) => doorHole(d, floor));
  // the corridor's wall: ground floor, then upper floor
  buildWall(ctx, { axis: 'z', c: PL.cx, a0: -IZ, a1: hzS, t: P, core: { ...part, y0: F1, y1: C1 }, holes: gz(DOORS.ground, F1),
    skins: { neg: [inst(-IZ, hzS, F1, C1)], pos: [tile(-IZ, pbS, F1, C1), inst(pbS, hzS, F1, C1)] } });
  buildWall(ctx, { axis: 'z', c: PL.cx, a0: -IZ, a1: hzS, t: P, core: { ...part, y0: F2, y1: C2 }, holes: gz(DOORS.upper, F2),
    skins: { neg: [inst(-IZ, hzS, F2, C2)], pos: [inst(-IZ, hzS, F2, C2)] } });
  // the hall's south wall, both floors
  for (const [y0, y1] of [[F1, C1], [F2, C2]]) {
    buildWall(ctx, { axis: 'x', c: PL.hz, a0: cxW, a1: IX, t: P, core: { ...part, y0, y1 }, skins: { neg: [inst(cxE, IX, y0, y1)], pos: [inst(cxW, IX, y0, y1)] } });
  }
  // ground: office | canteen | toilet
  buildWall(ctx, { axis: 'x', c: PL.pa, a0: cxE, a1: IX, t: P, core: { ...part, y0: F1, y1: C1 }, skins: { neg: [inst(cxE, IX, F1, C1)], pos: [inst(cxE, IX, F1, C1)] } });
  buildWall(ctx, { axis: 'x', c: PL.pb, a0: cxE, a1: IX, t: P, core: { ...part, y0: F1, y1: C1 }, skins: { neg: [tile(cxE, IX, F1, C1)], pos: [inst(cxE, IX, F1, C1)] } });
  // upper: manager | meeting room
  buildWall(ctx, { axis: 'x', c: PL.pa2, a0: cxE, a1: IX, t: P, core: { ...part, y0: F2, y1: C2 }, skins: { neg: [inst(cxE, IX, F2, C2)], pos: [inst(cxE, IX, F2, C2)] } });

  // ---- the floor between the storeys, with the stairwell hole (cream underneath) ----
  const hole = STAIRS;
  const pieces = [[-IX, IX, -IZ, hole.z0], [-IX, hole.x0, hole.z0, hole.z1], [hole.x1, IX, hole.z0, hole.z1], [-IX, IX, hole.z1, IZ]];
  for (const [x0, x1, z0, z1] of pieces) {
    slab(g, COL.cream, x0, x1, C1, F2 - 0.02, z0, z1);
    ctx.solid(x0, x1, C1, F2, z0, z1);
  }
  // ---- floors you see: boards (rooms), linoleum (corridor, upper hall), concrete (entrance hall, toilet) ----
  const planks = boardMaterial();
  const lino = mat(COL.floorDark), conc = mat(COL.mortar);
  const floor = (x0, x1, z0, z1, m, y) => {
    const isBoard = m === planks;
    const mesh = new THREE.Mesh(isBoard ? tiledBox(x0, x1, y - 0.02, y, z0, z1, BOARD_TILE) : new THREE.BoxGeometry(x1 - x0, 0.02, z1 - z0), m);
    mesh.position.set((x0 + x1) / 2, y - 0.01, (z0 + z1) / 2);
    (m === conc ? ctx.hard : ctx.floors).add(mesh);
  };
  floor(-IX, IX, hzN, IZ, conc, F1);                       // entrance hall
  floor(-IX, cxW, -IZ, hzS, lino, F1);                     // corridor
  floor(cxE, IX, PL.pa + P / 2, hzS, planks, F1);          // office
  floor(cxE, IX, pbN, PL.pa - P / 2, planks, F1);          // canteen
  floor(cxE, IX, -IZ, pbS, conc, F1);                      // toilet
  floor(-IX, hole.x0, hzN, IZ, lino, F2);                  // upper waiting hall (round the stairwell)
  floor(hole.x0, hole.x1, hole.z1, IZ, lino, F2);
  floor(hole.x1, IX, hzN, IZ, lino, F2);
  floor(-IX, cxW, -IZ, hzS, lino, F2);                     // upper corridor
  floor(cxE, IX, PL.pa2 + P / 2, hzS, planks, F2);         // manager's office
  floor(cxE, IX, -IZ, PL.pa2 - P / 2, planks, F2);         // meeting room

  // ---- the stairs: each step a solid box, 0.3 m higher than the one before ----
  const wood = mat(COL.plankDark), tread = mat(COL.plankMid);
  for (let i = 1; i <= STAIRS.n; i++) {
    const x0 = STAIRS.x0 + (i - 1) * O.STAIR_RUN, x1 = x0 + O.STAIR_RUN, top = F1 + O.STAIR_RISE * i;
    slab(ctx.stairs, tread, x0, x1, top - O.STAIR_RISE, top, STAIRS.z0, STAIRS.z1);
    slab(ctx.stairs, wood, x0, x0 + 0.015, top - O.STAIR_RISE, top - 0.02, STAIRS.z0, STAIRS.z1);   // dark riser
    ctx.solid(x0, x1, 0, top, STAIRS.z0, STAIRS.z1);
    // the open side of the lower steps is fenced, so you can't step off into the air (the slab fences the upper ones)
    if (i <= 6) ctx.solid(x0, x1, 0, top + 0.9, STAIRS.z1, STAIRS.z1 + 0.06);
  }
  // steel balustrade up the open (south) side, and round the stairwell upstairs
  const rail = mat(COL.steel);
  const rz = STAIRS.z1 + 0.03;
  for (const i of [1, 4, 7, 10]) {
    const x = STAIRS.x0 + (i - 0.5) * O.STAIR_RUN;
    put(g, rail, 0.04, 0.95, 0.04, x, F1 + O.STAIR_RISE * i + 0.475, rz);
  }
  const rise = F2 - F1, runLen = STAIRS.x1 - STAIRS.x0 + 0.2;
  const handrail = put(g, rail, Math.hypot(rise, runLen), 0.04, 0.04, (STAIRS.x0 + STAIRS.x1) / 2 - 0.1, (F1 + F2) / 2 + 0.95, rz);
  handrail.rotation.z = Math.atan2(rise, runLen);
  const railEnd = STAIRS.x0 + 9 * O.STAIR_RUN;                // upstairs the rail stops where the top steps let you step off
  for (const x of [STAIRS.x0, 1.0, railEnd]) put(g, rail, 0.04, 1.0, 0.04, x, F2 + 0.5, rz);
  put(g, rail, railEnd - STAIRS.x0, 0.04, 0.04, (STAIRS.x0 + railEnd) / 2, F2 + 1.0, rz);
  put(g, rail, 0.04, 0.04, STAIRS.z1 - STAIRS.z0, STAIRS.x0, F2 + 1.0, (STAIRS.z0 + STAIRS.z1) / 2 + 0.03);
  put(g, rail, 0.04, 1.0, 0.04, STAIRS.x0, F2 + 0.5, STAIRS.z0 + 0.1);
  ctx.solid(STAIRS.x0, railEnd, F2, F2 + 1.0, STAIRS.z1, STAIRS.z1 + 0.07);                    // the south edge of the hole
  ctx.solid(STAIRS.x0 - 0.07, STAIRS.x0, F2, F2 + 1.0, STAIRS.z0, STAIRS.z1 + 0.07);           // its west edge

  // ---- the flat roof: cream ceiling, tar paper on top, a low brick parapet ----
  slab(g, COL.cream, -IX, IX, C2, C2 + 0.1, -IZ, IZ);
  slab(g, COL.tar, -HX, HX, C2 + 0.1, ROOF, -HZ, HZ);
  ctx.solid(-IX, IX, C2, ROOF, -IZ, IZ);
  for (let z = -4; z <= 4; z += 4) slab(g, COL.tarSeam, -HX + 0.1, HX - 0.1, ROOF + 0.004, ROOF + 0.012, z - 0.02, z + 0.02);   // tar-paper seams
  const pt = 0.25, ph = O.PARAPET;
  const parapet = [[-HX, HX, HZ - pt, HZ], [-HX, HX, -HZ, -HZ + pt], [-HX, -HX + pt, -HZ + pt, HZ - pt], [HX - pt, HX, -HZ + pt, HZ - pt]];
  for (const [x0, x1, z0, z1] of parapet) {
    const m = new THREE.Mesh(tiledBox(x0, x1, ROOF, ROOF + ph, z0, z1), brickMaterial());
    m.position.set((x0 + x1) / 2, ROOF + ph / 2, (z0 + z1) / 2);
    g.add(m);
    slab(g, COL.tar, x0 - 0.04, x1 + 0.04, ROOF + ph, ROOF + ph + 0.05, z0 - 0.04, z1 + 0.04);   // the tar-paper cap
    ctx.solid(x0, x1, ROOF, ROOF + ph, z0, z1);
  }
}

export { WINDOWS };
