// The signal box (nastawnia) of the new depot (#306, stage 2a): a brick relay room below, a glazed signalman's room above
// with a lever frame, reached by a steep inside stair. South of the ditch by turnout Z1, 6 x 6 m (docs section 1).
// Shell (walls, roof, glass) goes in the main station zone; the rooms are a separate zone that only draws when you are near.
import { createZone, unitBox } from './kit.js';
import { wallRun, indicators, nearOnly, shadowsOnly, bakeBig } from './parts.js';
import { sign } from './signs.js';
import { rack } from './stationBuilding.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

const K = { cream: 0xb5b1a0, glass: 0x3a4448, boards: 0x4f3d2b, wood: 0x4a3f2e, black: 0x1e1d1b, brass: 0xb39a4a, copper: 0xc87533, rust: 0x5a3a26 };
const sb = P.signalBox, G = P.signalFit;
const FLOOR = sb.h;                       // upper floor level, 3.2 m
const DOOR = [-87.6, -86.2];              // the door, on the north wall (facing the tracks)
const T = G.wall, UT = 0.2;               // lower and upper wall thickness
const SX = [sb.x0 + T, sb.x0 + T + 1.1];  // the stair's channel along the west wall
const STAIR_TOP_Z = sb.z1 - T - 1.0;      // the stair's low end: a metre from the north wall, so you can walk straight onto it (a step is 0.34 m deep, you are 0.7 m wide)
const stepZ = (k) => STAIR_TOP_Z - k * G.stairRun; // far edge of step k (k = 0 is the low end)
const WIN_N = [[-89.2, -88.2], [-85.6, -84.6]], WIN_W = [[-13.0, -12.2], [-11.2, -10.2]];  // small windows (racks stand on the other walls)
const STEPS = G.stairSteps;               // the last step is the landing, flush with the upper floor
const RISE = FLOOR / STEPS;               // 0.29 m. With stairRun it was measured: steeper than 0.85 in all (it was 0.32 up, 0.31 deep) the player's wide body stalls going up and drops at the foot going down (#1310)
const HOLE_X = SX[1] + G.stairGap;        // the hole in the upper floor is wider than the steps by more than half your width (0.35 m), or your head hits its edge when you climb along the open side (#1310)

// A glazed wall: panes between thin mullions, some panes missing. axis 'x': runs along x.
function glazed(zone, axis, a0, a1, b0, b1, missing = []) {
  const put = (s, e, y0, y1, c) => (axis === 'x' ? zone.box(s, e, y0, y1, b0, b1, c, false, false) : zone.box(b0, b1, y0, y1, s, e, c, false, false));
  const n = Math.round((a1 - a0) / 1.0), w = (a1 - a0) / n;
  put(a0, a1, FLOOR, 3.9, K.wood);                    // plank sill
  put(a0, a1, 5.4, G.roof, K.wood);                   // head
  for (let i = 0; i <= n; i++) put(a0 + i * w - 0.05, a0 + i * w + 0.05, 3.9, 5.4, C.steel);
  for (let i = 0; i < n; i++) if (!missing.includes(i)) {
    const m = (axis === 'x') ? zone.box(a0 + i * w + 0.05, a0 + (i + 1) * w - 0.05, 3.9, 5.4, (b0 + b1) / 2 - 0.02, (b0 + b1) / 2 + 0.02, K.glass, false, false)
      : zone.box((b0 + b1) / 2 - 0.02, (b0 + b1) / 2 + 0.02, 3.9, 5.4, a0 + i * w + 0.05, a0 + (i + 1) * w - 0.05, K.glass, false, false);
    m.castShadow = false;
  }
}

// A small inside window: cream frame and dirty glass on the plaster (dir = which way into the room).
function pane(zone, axis, plane, dir, c0, c1) {
  const f = (d, a, b, y0, y1, col) => (axis === 'x' ? zone.box(a, b, y0, y1, plane + Math.min(0, dir * d), plane + Math.max(0, dir * d), col, false, false)
    : zone.box(plane + Math.min(0, dir * d), plane + Math.max(0, dir * d), y0, y1, a, b, col, false, false));
  f(0.04, c0 - 0.07, c1 + 0.07, 1.23, 2.27, K.cream); f(0.06, c0, c1, 1.3, 2.2, K.glass);
}

export function signalShell(zone) {
  const brick = [[0, 0.5, C.darkConcrete], [0.5, G.ceil, C.brick]];
  const solid = [0, G.ceil];
  wallRun(zone, { axis: 'x', a0: sb.x0, a1: sb.x1, b0: sb.z1 - T, b1: sb.z1, layers: brick, solid, gaps: [DOOR], lintelY: 2.4 });    // north: the door
  wallRun(zone, { axis: 'x', a0: sb.x0, a1: sb.x1, b0: sb.z0, b1: sb.z0 + T, layers: brick, solid });
  wallRun(zone, { axis: 'z', a0: sb.z0, a1: sb.z1, b0: sb.x0, b1: sb.x0 + T, layers: brick, solid });
  wallRun(zone, { axis: 'z', a0: sb.z0, a1: sb.z1, b0: sb.x1 - T, b1: sb.x1, layers: brick, solid });
  // small barred windows below (frame, glass); a door frame
  const win = (axis, plane, dir, c0, c1) => {
    const f = (d0, d1, a, b, y0, y1, col) => (axis === 'x' ? zone.box(a, b, y0, y1, plane + Math.min(dir * d0, dir * d1), plane + Math.max(dir * d0, dir * d1), col, false, false)
      : zone.box(plane + Math.min(dir * d0, dir * d1), plane + Math.max(dir * d0, dir * d1), y0, y1, a, b, col, false, false));
    f(0, 0.05, c0 - 0.07, c1 + 0.07, 1.23, 2.27, K.cream); f(0.04, 0.07, c0, c1, 1.3, 2.2, K.glass); f(0.04, 0.09, (c0 + c1) / 2 - 0.02, (c0 + c1) / 2 + 0.02, 1.3, 2.2, K.cream);
  };
  for (const [a, b] of WIN_N) win('x', sb.z1, 1, a, b);
  for (const [a, b] of WIN_W) win('z', sb.x0, -1, a, b);
  zone.box(DOOR[0] - 0.1, DOOR[0], 0, 2.5, sb.z1, sb.z1 + 0.07, K.cream, false, false);
  zone.box(DOOR[1], DOOR[1] + 0.1, 0, 2.5, sb.z1, sb.z1 + 0.07, K.cream, false, false);
  zone.box(DOOR[0] - 0.1, DOOR[1] + 0.1, 2.4, 2.5, sb.z1, sb.z1 + 0.07, K.cream, false, false);
  sign(zone, 'post', (DOOR[0] + DOOR[1]) / 2, 2.72, sb.z1 + 0.02, 1.3, 0.3, '+z');
  zone.box(sb.x0 - 0.4, DOOR[0] - 0.3, 0, 0.18, sb.z1, sb.z1 + 0.7, C.concrete, false, false);        // a concrete apron before the door
  zone.box(DOOR[0] - 0.3, DOOR[1] + 0.3, 0, 0.18, sb.z1, sb.z1 + 0.7, C.concrete, false, false);
  // the floor slab of the upper room, with the stair opening along the west wall; the stair itself: solid steps
  const zEnd = stepZ(STEPS);                                                              // the stair runs south from STAIR_TOP_Z to zEnd
  zone.box(sb.x0, sb.x1, G.ceil, FLOOR, sb.z0, zEnd, C.darkConcrete, true, false);        // upper floor, south part (the landing joins it)
  zone.box(HOLE_X, sb.x1, G.ceil, FLOOR, zEnd, sb.z1, C.darkConcrete, true, false);        // east part
  zone.box(sb.x0, HOLE_X, G.ceil, FLOOR, STAIR_TOP_Z, sb.z1, C.darkConcrete, true, false); // north-west part, over the foot of the stair
  zone.box(sb.x0, SX[0], G.ceil, FLOOR, zEnd, STAIR_TOP_Z, C.darkConcrete, false, false); // over the west wall (the wall's own collider holds it)
  for (let k = 1; k <= STEPS; k++) zone.box(SX[0], SX[1], 0, k * RISE, stepZ(k), stepZ(k - 1), k % 2 ? C.steel : C.rust, true, false);
  // rails along the open edges of the stair hole (east side and north end), so you don't drop into it from above
  zone.box(HOLE_X - 0.05, HOLE_X, FLOOR, FLOOR + 1.0, stepZ(STEPS - 1), STAIR_TOP_Z, C.steel, false, false);   // (it starts one step before the landing, so you can walk off the landing eastwards)
  zone.wall(HOLE_X - 0.05, HOLE_X, FLOOR, FLOOR + 1.0, stepZ(STEPS - 1), STAIR_TOP_Z);
  zone.box(SX[0], HOLE_X, FLOOR, FLOOR + 1.0, STAIR_TOP_Z, STAIR_TOP_Z + 0.05, C.steel, false, false);
  zone.wall(SX[0], HOLE_X, FLOOR, FLOOR + 1.0, STAIR_TOP_Z, STAIR_TOP_Z + 0.05);
  // upper room: three glazed sides, a plank south wall; one solid collider per side
  const uy0 = G.ceil, uy1 = G.roof;
  zone.wall(sb.x0, sb.x1, uy0, uy1, sb.z1 - UT, sb.z1);
  zone.wall(sb.x0, sb.x1, uy0, uy1, sb.z0, sb.z0 + UT);
  zone.wall(sb.x0, sb.x0 + UT, uy0, uy1, sb.z0, sb.z1);
  zone.wall(sb.x1 - UT, sb.x1, uy0, uy1, sb.z0, sb.z1);
  glazed(zone, 'x', sb.x0, sb.x1, sb.z1 - UT, sb.z1, [2]);
  glazed(zone, 'z', sb.z0, sb.z1, sb.x0, sb.x0 + UT, [1]);
  glazed(zone, 'z', sb.z0, sb.z1, sb.x1 - UT, sb.x1, [3, 4]);
  zone.box(sb.x0, sb.x1, G.ceil, uy1, sb.z0, sb.z0 + UT, K.wood, false, false);            // the plank south wall
  zone.box(sb.x0 - 0.05, sb.x1 + 0.05, G.ceil, G.ceil + 0.2, sb.z0 - 0.05, sb.z1 + 0.05, C.darkConcrete, false, false);  // concrete belt between the floors
  // roof: flat tar with an overhang, a stove pipe
  zone.box(sb.x0 - 0.5, sb.x1 + 0.5, G.roof, G.roof + 0.25, sb.z0 - 0.5, sb.z1 + 0.5, C.tar, false, true);
  zone.box(sb.x1 - 0.62, sb.x1 - 0.37, G.roof, G.roof + 1.6, sb.z0 + 0.37, sb.z0 + 0.62, C.steel, false, true);
}

export function signalInside(colliders) {
  const zone = nearOnly(createZone('signalInside', { x0: sb.x0, x1: sb.x1, z0: sb.z0, z1: sb.z1 }, colliders), G.insideRange);
  const ix0 = sb.x0 + T, ix1 = sb.x1 - T, iz0 = sb.z0 + T, iz1 = sb.z1 - T;
  // ground floor: whitewash above a green lamperia, concrete floor (the slab outside is concrete too), racks and cables
  const lam = [[0, 1.4, 0x4f6b4c], [1.4, 1.46, 0x2f4a2e], [1.46, G.ceil, K.cream]];
  const S = 0.03;
  wallRun(zone, { axis: 'x', a0: ix0, a1: ix1, b0: iz1 - S, b1: iz1, layers: lam, gaps: [DOOR] });
  wallRun(zone, { axis: 'x', a0: ix0, a1: ix1, b0: iz0, b1: iz0 + S, layers: lam });
  wallRun(zone, { axis: 'z', a0: iz0, a1: iz1, b0: ix0, b1: ix0 + S, layers: lam });
  wallRun(zone, { axis: 'z', a0: iz0, a1: iz1, b0: ix1 - S, b1: ix1, layers: lam });
  zone.box(ix0, ix1, 0, 0.012, iz0, iz1, 0x3a3d36, false, false);
  rack(zone, ix1 - 0.5, ix1, -13.2, -9.2, 'x', -1, 0, 2.2, G.ceil);              // two racks of relays along the east wall
  rack(zone, ix0 + 1.4, ix0 + 4.4, iz0, iz0 + 0.5, 'z', 1, 0, 2.2, G.ceil);        // and one along the south wall
  // loose cables on the floor and from the rack tops across the ceiling, copper ends where they're cut
  const cab = (x0, x1, y0, y1, z0, z1, c = K.black) => zone.box(x0, x1, y0, y1, z0, z1, c, false, false);
  cab(ix1 - 0.6, ix1 - 0.5, G.ceil - 0.15, G.ceil - 0.08, -13.2, -9.2);                    // along the rack tops
  cab(ix0 + 1.4, ix1 - 0.5, G.ceil - 0.15, G.ceil - 0.08, iz0 + 0.2, iz0 + 0.3);           // and over to the south rack
  cab(ix1 - 3.0, ix1 - 2.94, 0.7, G.ceil - 0.08, -11.2, -11.14);                           // a drop to the floor
  cab(ix1 - 3.0, ix1 - 1.4, 0.012, 0.06, -11.2, -11.1);
  zone.box(ix1 - 1.43, ix1 - 1.37, 0.012, 0.06, -11.23, -11.07, K.copper, false, false);
  zone.box(ix1 - 1.6, ix1 - 0.6, 0, 0.5, -9.6, -9.0, K.wood, true, false);                 // a crate of spares
  zone.box(ix1 - 1.55, ix1 - 0.65, 0.5, 0.56, -9.55, -9.05, K.cream, false, false);
  for (const [a, b] of WIN_N) pane(zone, 'x', iz1 - S, -1, a, b);
  for (const [a, b] of WIN_W) pane(zone, 'z', ix0 + S, 1, a, b);

  // upper room
  const y = FLOOR, uz0 = sb.z0 + UT, uz1 = sb.z1 - UT, ux0 = sb.x0 + UT, ux1 = sb.x1 - UT;
  zone.box(ux0, ux1, y, y + 0.012, uz0, uz1, K.boards, false, false);
  // ceiling boards (underside of the roof)
  zone.box(ux0, ux1, G.roof - 0.1, G.roof, uz0, uz1, K.wood, false, false);
  // the lever frame along the north windows: a steel bed with ten levers, colour caps by function
  const lx0 = -88.4, lx1 = -85.0, lz0 = uz1 - 0.95, lz1 = uz1 - 0.45;
  zone.box(lx0, lx1, y, y + 0.35, lz0, lz1, C.steel, false, false);
  zone.wall(lx0, lx1, y, y + 1.4, lz0, lz1);
  const caps = { 0xd9583b: [], 0x4a6a8a: [], 0x1e1d1b: [], 0x5a3a26: [] }, keys = Object.keys(caps), stems = [];
  for (let i = 0; i < 10; i++) {
    const x = lx0 + 0.17 + i * 0.34, h = 0.85 + (i % 3) * 0.08;
    stems.push({ x, y: y + 0.35 + h / 2, z: lz0 + 0.18, sx: 0.04, sy: h, sz: 0.04 });
    caps[keys[i % 4]].push({ x, y: y + 0.35 + h + 0.05, z: lz0 + 0.18, sx: 0.07, sy: 0.12, sz: 0.1 });
    zone.box(x - 0.06, x + 0.06, y + 0.2, y + 0.3, lz0 - 0.01, lz0 + 0.0, K.cream, false, false);   // a tag plate
  }
  zone.instances(unitBox, C.steel, stems);
  for (const k of keys) zone.instances(unitBox, Number(k), caps[k]);
  // a desk by the east wall with a log book, a telephone and a few relays; a stool
  zone.box(ux1 - 0.8, ux1, y + 0.7, y + 0.76, -12.6, -10.6, K.wood, true, false);
  zone.box(ux1 - 0.75, ux1 - 0.7, y, y + 0.7, -12.55, -10.65, C.steel, false, false);
  zone.box(ux1 - 0.6, ux1 - 0.25, y + 0.76, y + 0.79, -12.4, -11.9, K.cream, false, false);
  zone.box(ux1 - 0.5, ux1 - 0.25, y + 0.76, y + 0.86, -11.4, -11.15, K.black, false, false);
  zone.box(ux1 - 0.5, ux1 - 0.3, y + 0.76, y + 0.84, -10.95, -10.75, 0x6a675e, false, false);
  zone.box(-86.6, -86.2, y, y + 0.48, -11.7, -11.3, K.wood, true, false);
  // a small iron stove in the south-east corner (its pipe goes out through the roof)
  zone.box(ux1 - 0.6, ux1, y, y + 0.7, uz0, uz0 + 0.6, C.steel, true, false);
  zone.box(ux1 - 0.42, ux1 - 0.17, y + 0.7, G.roof, uz0 + 0.17, uz0 + 0.42, C.steel, false, false);
  // the track diagram on the plank wall, a notice, relay lamps above the levers' end
  sign(zone, 'diagram', -87.0, y + 1.5, uz0 + 0.02, 2.0, 1.0, '+z');
  sign(zone, 'notice', -85.4, y + 1.4, uz0 + 0.02, 0.8, 0.4, '+z');
  const lamps = [];
  for (let i = 0; i < 10; i++) lamps.push({ x: lx0 + 0.17 + i * 0.34, y: y + 0.36, z: lz0 - 0.02, c: [0xd9583b, 0x3d5a3a, 0xe0b25a][i % 3] });
  indicators(zone, lamps, 0.05);
  shadowsOnly(zone, []);
  bakeBig(zone, 40);
  return zone;
}
