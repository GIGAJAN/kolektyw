// The office's shell: outer walls with the window holes, the partitions, the floor slab
// with its stairwell, the stairs, the flat roof with its parapet. All in the building's local
// frame (x across 8 m, z along 12 m, the entrance in the +z wall); see data/depotOffice.js.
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
const IX = HX - T, IZ = HZ - T;                       // inner faces: 3.7, 5.7
export const LV = { F1: O.F1, C1: O.F1 + O.STOREY, F2: O.F1 + O.STOREY + O.SLAB, C2: O.F1 + 2 * O.STOREY + O.SLAB, ROOF: O.F1 + 2 * O.STOREY + O.SLAB + O.ROOF_T };
const { F1, C1, F2, C2, ROOF } = LV;

// Where the partitions stand (centre lines) and their inner faces.
export const PL = {
  cx: -1.9,             // the corridor's east wall
  hz: 1.5,              // the wall between the entrance hall and the rooms
  pa: -0.9, pb: -3.5,   // ground: office | canteen | toilet
  pa2: -2.22,           // upper: manager | meeting room
};
const cxW = PL.cx - P / 2, cxE = PL.cx + P / 2;       // -1.96, -1.84
const hzS = PL.hz - P / 2, hzN = PL.hz + P / 2;       // 1.44, 1.56
const pbS = PL.pb - P / 2, pbN = PL.pb + P / 2;       // -3.56, -3.44

export const DOORS = {   // doorways in the partitions along x = -1.9: z centre, width
  ground: [{ z: 0.3 }, { z: -2.2 }, { z: -4.6 }],
  upper: [{ z: -0.4 }, { z: -3.9 }],
};
const DOOR_W = 0.9, DOOR_H = 2.1;

// The stairs: 11 steps along z at the east wall, going up southwards, from the hall floor to the upper floor.
export const STAIRS = { x0: 2.2, x1: IX, zBottom: 4.75, n: 11 };
export const STAIR_TOP_Z = STAIRS.zBottom - STAIRS.n * O.STAIR_RUN;   // 1.56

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
  const hole = { x0: STAIRS.x0, z0: STAIR_TOP_Z, z1: STAIRS.zBottom };
  const pieces = [[-IX, hole.x0, -IZ, IZ], [hole.x0, IX, hole.z1, IZ], [hole.x0, IX, -IZ, hole.z0]];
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
  floor(-IX, hole.x0, hzN, IZ, lino, F2);                  // upper waiting hall
  floor(hole.x0, IX, hole.z1, IZ, lino, F2);
  floor(-IX, cxW, -IZ, hzS, lino, F2);                     // upper corridor
  floor(cxE, IX, PL.pa2 + P / 2, hzS, planks, F2);         // manager's office
  floor(cxE, IX, -IZ, PL.pa2 - P / 2, planks, F2);         // meeting room

  // ---- the stairs ----
  const wood = mat(COL.plankDark), tread = mat(COL.plankMid);
  for (let i = 1; i <= STAIRS.n; i++) {
    const z1 = STAIRS.zBottom - (i - 1) * O.STAIR_RUN, z0 = z1 - O.STAIR_RUN, top = F1 + O.STAIR_RISE * i;
    slab(ctx.stairs, tread, STAIRS.x0, STAIRS.x1, top - O.STAIR_RISE, top, z0, z1);
    slab(ctx.stairs, wood, STAIRS.x0, STAIRS.x1, top - O.STAIR_RISE, top - 0.02, z1 - 0.015, z1);   // dark riser
    ctx.solid(STAIRS.x0, STAIRS.x1, 0, top, z0, z1);
    // the open side of the lower steps is fenced, so you can't step off into the air (the slab fences the upper ones)
    if (i <= 6) ctx.solid(STAIRS.x0 - 0.06, STAIRS.x0, 0, top + 0.9, z0, z1);
  }
  // steel balustrade up the open side, and round the stairwell upstairs
  const rail = mat(COL.steel);
  const rx = STAIRS.x0 - 0.03;
  for (const i of [1, 4, 7, 10]) {
    const z = STAIRS.zBottom - (i - 0.5) * O.STAIR_RUN;
    put(g, rail, 0.04, 0.95, 0.04, rx, F1 + O.STAIR_RISE * i + 0.475, z);
  }
  const rise = F2 - F1, runLen = STAIRS.zBottom - STAIR_TOP_Z + 0.2;
  const handrail = put(g, rail, 0.04, 0.04, Math.hypot(rise, runLen), rx, (F1 + F2) / 2 + 0.95, (STAIRS.zBottom + STAIR_TOP_Z) / 2 - 0.1);
  handrail.rotation.x = Math.atan2(rise, runLen);
  for (const z of [STAIRS.zBottom, 3.7, 2.7]) put(g, rail, 0.04, 1.0, 0.04, rx, F2 + 0.5, z);
  put(g, rail, 0.04, 0.04, STAIRS.zBottom - 2.7, rx, F2 + 1.0, (STAIRS.zBottom + 2.7) / 2);
  put(g, rail, 0.04, 0.04, 0.04 + IX - STAIRS.x0, (STAIRS.x0 + IX) / 2, F2 + 1.0, STAIRS.zBottom);
  put(g, rail, 0.04, 1.0, 0.04, IX - 0.05, F2 + 0.5, STAIRS.zBottom);
  ctx.solid(STAIRS.x0 - 0.05, STAIRS.x0 + 0.02, F2, F2 + 1.0, 2.7, STAIRS.zBottom + 0.05);     // west edge of the hole
  ctx.solid(STAIRS.x0, IX, F2, F2 + 1.0, STAIRS.zBottom, STAIRS.zBottom + 0.07);               // north edge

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
