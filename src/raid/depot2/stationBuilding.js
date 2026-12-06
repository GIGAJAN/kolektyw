// The station building of the new depot (#306, stage 2a): a low brick station with a gable roof, a canopy over the
// entrance and one over the platform, a station name board and a clock; inside a waiting room, a ticket hall, a ticket
// office behind a partition and the dispatcher's room with a desk full of relays. The WALLS and roof are the shell
// (always drawn near); the rooms are a separate interior zone that only draws when you are close (docs section 4.2).
// Plain boxes in palette colours; one collider box per wall piece; doors are plain gaps.
import { createZone, unitBox } from './kit.js';
import { wallRun, slope, bench, indicators, nearOnly, shadowsOnly, bakeBig } from './parts.js';
import { sign } from './signs.js';
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

const K = { cream: 0xb5b1a0, glass: 0x3a4448, plank: 0x41352a, green: 0x4f6b4c, greenLine: 0x2f4a2e, tile: 0x7f8a82, boards: 0x4f3d2b,
  lino: 0x3a3d36, black: 0x1e1d1b, brass: 0xb39a4a, copper: 0xc87533, seat: 0x5a4632, stone: 0x5f5d56, belt: 0x8f8d84, rust: 0x5a3a26 };

const st = P.station, wg = P.wing, F = P.stationFit;
const T = F.wall, PT = F.part, FL = F.floor;
const DOOR_TOP = FL + F.door;           // 2.78
const gapsN = [[-1.2, 1.2], [-10, -8.6], [9.5, 10.7]];  // platform doors, on the north wall (z -5)
const gapsS = [[-1.2, 1.2]];                             // the hall's door to the entrance vestibule
const winN = [[-7.8, -6.5], [-3.8, -2.5], [2.5, 3.8], [5.3, 8.8]];
const winS = [[-9.8, -8.4], [-7.4, -6.0], [6.5, 8.0], [9.0, 10.5]];
const winW = [[-9.4, -7.9]], winE = [[-11.5, -10.3]];
const WY0 = 1.35, WY1 = 2.95;

// A box on the face of a wall: axis 'x' = a wall running along x at z = plane; dir = +1/-1 the way the face looks; d0..d1 metres out from the plane.
function at(zone, axis, plane, dir, d0, d1, c0, c1, y0, y1, color) {
  const p0 = plane + dir * Math.min(d0, d1), p1 = plane + dir * Math.max(d0, d1), lo = Math.min(p0, p1), hi = Math.max(p0, p1);
  return axis === 'x' ? zone.box(c0, c1, y0, y1, lo, hi, color, false, false) : zone.box(lo, hi, y0, y1, c0, c1, color, false, false);
}
// A window: cream frame, dirty glass, a cross bar. Outside faces get a sill as well.
function pane(zone, axis, plane, dir, c0, c1, sill = false) {
  at(zone, axis, plane, dir, 0, 0.05, c0 - 0.07, c1 + 0.07, WY0 - 0.07, WY1 + 0.07, K.cream);
  at(zone, axis, plane, dir, 0.04, 0.07, c0, c1, WY0, WY1, K.glass);
  at(zone, axis, plane, dir, 0.04, 0.09, (c0 + c1) / 2 - 0.03, (c0 + c1) / 2 + 0.03, WY0, WY1, K.cream);
  at(zone, axis, plane, dir, 0.04, 0.09, c0, c1, (WY0 + WY1) / 2 - 0.03, (WY0 + WY1) / 2 + 0.03, K.cream);
  if (sill) at(zone, axis, plane, dir, 0, 0.14, c0 - 0.14, c1 + 0.14, WY0 - 0.14, WY0 - 0.07, K.belt);
}
function doorFrame(zone, axis, plane, dir, g0, g1, top = DOOR_TOP) {
  at(zone, axis, plane, dir, 0, 0.07, g0 - 0.1, g0, 0, top + 0.08, K.cream);
  at(zone, axis, plane, dir, 0, 0.07, g1, g1 + 0.1, 0, top + 0.08, K.cream);
  at(zone, axis, plane, dir, 0, 0.07, g0 - 0.1, g1 + 0.1, top, top + 0.08, K.cream);
}
const lamperia = (y1) => [[FL, 1.4, K.green], [1.4, 1.46, K.greenLine], [1.46, y1, K.cream]];

/** The shell: floor, walls, roof, canopies, windows, signs. Goes in the main station zone. */
export function stationShell(zone) {
  // floors (the building's own slab: a step from the road and from the platform)
  zone.box(st.x0, st.x1, 0, FL, st.z0, st.z1, C.darkConcrete, true, false);
  zone.box(wg.x0, wg.x1, 0, FL, wg.z0, wg.z1, C.darkConcrete, true, false);
  // outer walls: brick, solid, doors are gaps
  const brick = (h) => [[0, 0.55, C.darkConcrete], [0.55, h, C.brick]];
  const col = (h) => [0, h];
  wallRun(zone, { axis: 'x', a0: st.x0, a1: st.x1, b0: st.z1 - T, b1: st.z1, layers: brick(st.h), solid: col(st.h), gaps: gapsN });   // north (platform side)
  wallRun(zone, { axis: 'x', a0: st.x0, a1: st.x1, b0: st.z0, b1: st.z0 + T, layers: brick(st.h), solid: col(st.h), gaps: gapsS });   // south (road side)
  wallRun(zone, { axis: 'z', a0: st.z0, a1: st.z1, b0: st.x0, b1: st.x0 + T, layers: brick(st.h), solid: col(st.h) });
  wallRun(zone, { axis: 'z', a0: st.z0, a1: st.z1, b0: st.x1 - T, b1: st.x1, layers: brick(st.h), solid: col(st.h) });
  // the wing = entrance vestibule
  wallRun(zone, { axis: 'x', a0: wg.x0, a1: wg.x1, b0: wg.z0, b1: wg.z0 + T, layers: brick(wg.h), solid: col(wg.h), gaps: [[-1.2, 1.2]], lintelY: DOOR_TOP });
  wallRun(zone, { axis: 'z', a0: wg.z0, a1: st.z0, b0: wg.x0, b1: wg.x0 + T, layers: brick(wg.h), solid: col(wg.h) });
  wallRun(zone, { axis: 'z', a0: wg.z0, a1: st.z0, b0: wg.x1 - T, b1: wg.x1, layers: brick(wg.h), solid: col(wg.h) });
  // windows and door frames on the outside
  for (const [a, b] of winN) pane(zone, 'x', st.z1, 1, a, b, true);
  for (const [a, b] of winS) pane(zone, 'x', st.z0, -1, a, b, true);
  for (const [a, b] of winW) pane(zone, 'z', st.x0, -1, a, b, true);
  for (const [a, b] of winE) pane(zone, 'z', st.x1, 1, a, b, true);
  for (const [a, b] of gapsN) doorFrame(zone, 'x', st.z1, 1, a, b);
  doorFrame(zone, 'x', wg.z0, -1, -1.2, 1.2);
  // ceilings (the hall's whitewash seen from inside; the roof hides it from outside)
  zone.box(st.x0 + T, st.x1 - T, F.ceil, st.h, st.z0 + T, st.z1 - T, K.cream, false, false);
  zone.box(wg.x0 + T, wg.x1 - T, wg.h - 0.2, wg.h, wg.z0 + T, wg.z1, K.cream, false, false);
  // gable roof (ridge along x) with an overhang, gable ends in steps, two chimneys
  const rz = (st.z0 + st.z1) / 2, rise = F.ridge, half = (st.z1 - st.z0) / 2, over = 0.5, drop = (rise / half) * over;
  const x0 = st.x0 - 0.4, x1 = st.x1 + 0.4;
  slope(zone, x0, x1, st.z0 - over, st.h - drop, rz, st.h + rise, 0.18, C.tar);
  slope(zone, x0, x1, rz, st.h + rise, st.z1 + over, st.h - drop, 0.18, C.tar);
  zone.box(x0, x1, st.h + rise - 0.02, st.h + rise + 0.14, rz - 0.16, rz + 0.16, 0x1e1d1b, false, false);
  for (const gx of [[st.x0, st.x0 + T], [st.x1 - T, st.x1]]) for (let i = 0; i < 4; i++) {
    zone.box(gx[0], gx[1], st.h, st.h + (rise / half) * (i + 1), st.z0 + i, st.z1 - i, C.brick, false, false);
  }
  for (const [cx, cz] of [[-8.2, -9.4], [9.0, -8.6]]) {
    zone.box(cx - 0.35, cx + 0.35, st.h, st.h + 2.3, cz - 0.35, cz + 0.35, C.brick, false, true);
    zone.box(cx - 0.45, cx + 0.45, st.h + 2.3, st.h + 2.45, cz - 0.45, cz + 0.45, C.darkConcrete, false, false);
  }
  // wing roof: flat tar paper with a low brick parapet
  zone.box(wg.x0 - 0.4, wg.x1 + 0.4, wg.h, wg.h + 0.22, wg.z0 - 0.4, wg.z1, C.tar, false, true);
  // canopy over the entrance (concrete slab on two rusty posts) with the name board on its front
  const cz1 = wg.z0 - 2.3;
  zone.box(-3, 3, 3.0, 3.2, cz1, wg.z0, K.belt, false, true);
  zone.box(-3, 3, 2.6, 3.0, cz1, cz1 + 0.12, K.belt, false, false);
  for (const x of [-2.6, 2.6]) zone.box(x - 0.1, x + 0.1, 0, 3.0, cz1 + 0.3 - 0.1, cz1 + 0.3 + 0.1, K.rust, true, false);
  sign(zone, 'name', 0, 2.8, cz1 - 0.01, 3.2, 0.5, '-z');
  // canopy over the platform doors: tar roof on steel posts (the posts stand on the platform)
  const ch = F.canopyH, cx0 = -9.8, cx1 = 9.8;
  zone.box(cx0, cx1, ch, ch + 0.15, st.z1, st.z1 + 2.2, C.tar, false, true);
  for (const x of [-9.4, -4.7, 0, 4.7, 9.4]) zone.box(x - 0.1, x + 0.1, P.platform.h, ch, st.z1 + 2.0, st.z1 + 2.2, C.steel, true, false);
  sign(zone, 'name', 0, ch + 0.5, st.z1 + 0.03, 3.4, 0.53, '+z');
  sign(zone, 'clock', 4.6, ch + 0.5, st.z1 + 0.03, 0.55, 0.55, '+z');
  // outside: a bench by the entrance, a concrete urn
  zone.benchBase = 0;
  bench(zone, -7.5, st.z0 - 0.3, 2.2, 'x', C.wood, 1);
  zone.box(3.4, 3.9, 0, 0.55, wg.z0 - 1.2, wg.z0 - 0.7, K.stone, true, false);
}

/** The rooms. Goes in its own zone, switched on when you are within `insideRange` of the building. */
export function stationInside(colliders) {
  const zone = nearOnly(createZone('stationInside', { x0: st.x0, x1: st.x1, z0: wg.z0, z1: st.z1 }, colliders), F.insideRange);
  zone.benchBase = FL;
  const ix0 = st.x0 + T, ix1 = st.x1 - T, iz0 = st.z0 + T, iz1 = st.z1 - T;     // inner faces of the main building
  const S = 0.03;                                                              // plaster skin on the inner faces
  const skin = (o) => wallRun(zone, { layers: lamperia(F.ceil), ...o });
  skin({ axis: 'x', a0: ix0, a1: ix1, b0: iz1 - S, b1: iz1, gaps: gapsN });
  skin({ axis: 'x', a0: ix0, a1: ix1, b0: iz0, b1: iz0 + S, gaps: gapsS });
  skin({ axis: 'z', a0: iz0, a1: iz1, b0: ix0, b1: ix0 + S });
  skin({ axis: 'z', a0: iz0, a1: iz1, b0: ix1 - S, b1: ix1 });
  // the vestibule (the wing): same plaster, ceiling at wing height
  const wl = (y1) => [[FL, 1.4, K.green], [1.4, 1.46, K.greenLine], [1.46, y1, K.cream]];
  const wy = wg.h - 0.2;
  wallRun(zone, { axis: 'x', a0: wg.x0 + T, a1: wg.x1 - T, b0: wg.z0 + T, b1: wg.z0 + T + S, layers: wl(wy), gaps: [[-1.2, 1.2]] });
  wallRun(zone, { axis: 'z', a0: wg.z0 + T, a1: st.z0, b0: wg.x0 + T, b1: wg.x0 + T + S, layers: wl(wy) });
  wallRun(zone, { axis: 'z', a0: wg.z0 + T, a1: st.z0, b0: wg.x1 - T - S, b1: wg.x1 - T, layers: wl(wy) });
  wallRun(zone, { axis: 'x', a0: wg.x0 + T, a1: wg.x1 - T, b0: st.z0 - S, b1: st.z0, layers: wl(wy), gaps: [[-1.2, 1.2]] }); // the same wall seen from the vestibule
  // partitions (both faces the same: green below, whitewash above), one collider per piece
  const part = (o) => wallRun(zone, { layers: lamperia(F.ceil), solid: [0, F.ceil], ...o });
  part({ axis: 'z', a0: iz0, a1: iz1, b0: -4.5 - PT / 2, b1: -4.5 + PT / 2, gaps: [[-9.6, -8.2]] });             // waiting room | hall
  part({ axis: 'x', a0: 4.5 + PT / 2, a1: ix1, b0: -9 - PT / 2, b1: -9 + PT / 2, gaps: [[7.0, 8.2]] });         // ticket office | dispatcher
  // hall | east rooms, with the ticket window (a hole at counter height; the collider stays closed)
  const px0 = 4.5 - PT / 2, px1 = 4.5 + PT / 2;
  wallRun(zone, { axis: 'z', a0: -10.2, a1: iz1, b0: px0, b1: px1, layers: lamperia(F.ceil), gaps: [[-7.6, -6.2]] });
  wallRun(zone, { axis: 'z', a0: iz0, a1: -12.4, b0: px0, b1: px1, layers: lamperia(F.ceil) });
  zone.box(px0, px1, FL, 1.15, -12.4, -10.2, K.green, false, false);
  zone.box(px0, px1, 2.3, F.ceil, -12.4, -10.2, K.cream, false, false);
  zone.wall(px0, px1, 0, F.ceil, iz0, -7.6);
  zone.wall(px0, px1, 0, F.ceil, -6.2, iz1);
  for (const [z0, z1] of [[-12.4, -12.32], [-10.28, -10.2]]) zone.box(px0 - 0.02, px1 + 0.02, 1.15, 2.3, z0, z1, K.cream, false, false);  // window frame
  for (const x of [px0 - 0.02, px1 - 0.02]) zone.box(x, x + 0.04, 1.2, 2.3, -11.3 - 0.015, -11.3 + 0.015, K.black, false, false);        // bars
  // interior windows (inside faces)
  for (const [a, b] of winN) pane(zone, 'x', iz1, -1, a, b);
  for (const [a, b] of winS) pane(zone, 'x', iz0, 1, a, b);
  for (const [a, b] of winW) pane(zone, 'z', ix0, 1, a, b);
  for (const [a, b] of winE) pane(zone, 'z', ix1, -1, a, b);
  for (const [a, b] of gapsN) doorFrame(zone, 'x', iz1, -1, a, b);
  doorFrame(zone, 'x', iz0, 1, -1.2, 1.2);
  doorFrame(zone, 'z', -4.5 - PT / 2, -1, -9.6, -8.2); doorFrame(zone, 'z', 4.5 + PT / 2, 1, -7.6, -6.2);
  doorFrame(zone, 'x', -9 + PT / 2, 1, 7.0, 8.2);
  // floors: boards in the waiting room and the ticket office, linoleum in the dispatcher's room
  const f = (x0, x1, z0, z1, c) => zone.box(x0, x1, FL, FL + 0.012, z0, z1, c, false, false);
  f(ix0, -4.5 - PT / 2, iz0, iz1, K.boards);
  f(4.5 + PT / 2, ix1, iz0, -9 - PT / 2, K.boards);
  f(4.5 + PT / 2, ix1, -9 + PT / 2, iz1, K.lino);

  waitingRoom(zone, ix0, iz0, iz1);
  hall(zone);
  ticketOffice(zone, ix1, iz0);
  dispatcher(zone, ix1, iz1);
  vestibule(zone);
  shadowsOnly(zone, []);
  bakeBig(zone, 40);
  return zone;
}

function waitingRoom(zone, ix0, iz0, iz1) {
  // tiled stove in the south-west corner: a column of grey-green tile with a dark band, a pipe to the ceiling
  zone.box(ix0, ix0 + 1.0, FL, 3.0, iz0, iz0 + 1.0, K.tile, true, false);
  zone.box(ix0 - 0.02, ix0 + 1.02, 1.1, 1.18, iz0 - 0.02, iz0 + 1.02, K.stone, false, false);
  zone.box(ix0 - 0.02, ix0 + 1.02, 2.9, 3.05, iz0 - 0.02, iz0 + 1.02, K.stone, false, false);
  zone.box(ix0 + 0.25, ix0 + 0.5, 3.0, F.ceil, iz0 + 0.3, iz0 + 0.55, C.steel, false, false);
  zone.box(ix0 + 1.0, ix0 + 1.03, 0.6, 1.0, iz0 + 0.3, iz0 + 0.7, K.black, false, false);                    // the fire door
  zone.box(ix0 + 1.03, ix0 + 1.06, 0.78, 0.84, iz0 + 0.55, iz0 + 0.65, K.brass, false, false);
  // benches: along the west wall, along the south wall, a back-to-back pair in the middle
  bench(zone, ix0 + 0.4, -6.9, 3.0, 'z', K.seat, -1);
  bench(zone, -8.3, iz0 + 0.35, 3.0, 'x', K.seat, -1);
  bench(zone, -7.4, -10.85, 2.4, 'x', K.seat, 1);
  bench(zone, -7.4, -10.15, 2.4, 'x', K.seat, -1);
  sign(zone, 'timetable', -4.5 - PT / 2 - 0.01, 1.95, -11.4, 1.5, 1.1, '-x');
  sign(zone, 'waiting', -4.5 - PT / 2 - 0.01, 3.15, -8.9, 1.6, 0.4, '-x');
  sign(zone, 'notice', -5.6, 1.9, iz1 - 0.04, 0.9, 0.45, '-z');
  // litter: a crumpled paper sheet, a bottle (flat boxes, no collision)
  zone.box(-9.6, -9.3, FL + 0.012, FL + 0.02, -9.3, -9.0, K.cream, false, false);
  zone.box(-6.0, -5.92, FL + 0.012, FL + 0.2, -7.0, -6.92, 0x4a3324, false, false);
}

function hall(zone) {
  bench(zone, -4.0, -11.4, 2.5, 'z', K.seat, -1);
  bench(zone, -4.0, -6.6, 2.5, 'z', K.seat, -1);
  // the ledge at the ticket window and the signs above the windows and doors
  zone.box(3.95, 4.375, 1.12, 1.18, -12.5, -10.1, K.seat, false, false);
  sign(zone, 'kassa', 4.375 - 0.01, 2.62, -11.3, 1.5, 0.375, '-x');
  sign(zone, 'dsp', 4.375 - 0.01, 3.12, -6.9, 1.6, 0.4, '-x');
  sign(zone, 'clock', 0, 3.15, st.z1 - T - 0.04, 0.55, 0.55, '-z');
  sign(zone, 'notice', -2.8, 1.9, st.z0 + T + 0.04, 0.9, 0.45, '+z');
  sign(zone, 'notice', 2.8, 1.9, st.z0 + T + 0.04, 0.9, 0.45, '+z');
}

function ticketOffice(zone, ix1, iz0) {
  const x0 = 4.5 + PT / 2;
  zone.box(x0, x0 + 0.8, FL, 1.12, -12.45, -10.15, K.seat, true, false);                                   // the counter under the window
  zone.box(x0 + 0.8, x0 + 1.9, FL, 1.0, -12.2, -10.4, 0x4a3f2e, true, false);                              // the cashier's desk
  zone.box(x0 + 0.85, x0 + 1.25, 1.0, 1.1, -11.9, -11.5, K.black, false, false);                           // a stamp press
  zone.box(x0 + 1.4, x0 + 1.8, 1.0, 1.04, -11.0, -10.6, K.cream, false, false);                            // tickets
  zone.box(ix1 - 0.8, ix1, FL, 1.4, iz0, iz0 + 0.9, C.steel, true, false);                                 // a steel safe
  zone.box(ix1 - 0.82, ix1 - 0.8, 0.95, 1.1, iz0 + 0.35, iz0 + 0.55, K.brass, false, false);               // its dial
  zone.box(4.8, 6.3, 1.6, 1.65, iz0, iz0 + 0.25, K.seat, false, false);                                    // a shelf with ticket boxes
  for (let i = 0; i < 3; i++) zone.box(4.9 + i * 0.45, 5.25 + i * 0.45, 1.65, 1.85, iz0 + 0.04, iz0 + 0.2, i % 2 ? K.cream : K.rust, false, false);
  // a stool
  zone.box(6.6, 7.0, FL, FL + 0.45, -11.7, -11.3, K.seat, true, false);
}

// The dispatcher's room: a desk along the window, buried in relays and cables; relay racks on two walls.
function dispatcher(zone, ix1, iz1) {
  const dx0 = 5.0, dx1 = 9.6, dz0 = iz1 - 1.05, dz1 = iz1, top = FL + 0.75;
  zone.box(dx0, dx1, top - 0.06, top, dz0, dz1, K.seat, true, false);
  zone.box(dx0 + 0.05, dx0 + 0.15, FL, top, dz0 + 0.05, dz1 - 0.05, C.steel, false, false);
  zone.box(dx1 - 0.15, dx1 - 0.05, FL, top, dz0 + 0.05, dz1 - 0.05, C.steel, false, false);
  zone.box(dx0, dx1, FL, top - 0.06, dz1 - 0.1, dz1, K.seat, false, false);                              // the back panel
  // relays on the desk: lots of small boxes of grey, black and bakelite brown
  const relays = { grey: [], black: [], brown: [], cream: [] };
  let seed = 7; const rnd = () => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
  for (let i = 0; i < 38; i++) {
    const w = 0.1 + rnd() * 0.1, h = 0.08 + rnd() * 0.12, d = 0.1 + rnd() * 0.1;
    const x = dx0 + 0.2 + rnd() * (dx1 - dx0 - 0.4), z = dz0 + 0.12 + rnd() * (dz1 - dz0 - 0.24);
    const list = relays[['grey', 'black', 'brown', 'cream'][i % 4 === 3 ? (i % 8 === 3 ? 3 : 2) : i % 2]];
    list.push({ x, y: top + h / 2, z, sx: w, sy: h, sz: d });
  }
  zone.instances(unitBox, 0x6a675e, relays.grey); zone.instances(unitBox, K.black, relays.black);
  zone.instances(unitBox, 0x4a3324, relays.brown); zone.instances(unitBox, K.cream, relays.cream);
  // a telephone, a log book, a tin ashtray
  zone.box(dx1 - 0.7, dx1 - 0.4, top, top + 0.1, dz0 + 0.15, dz0 + 0.4, K.black, false, false);
  zone.box(dx0 + 0.3, dx0 + 0.6, top, top + 0.03, dz0 + 0.1, dz0 + 0.5, K.rust, false, false);
  // cables: black bundles across the desk, over the edge and down to the floor, to the rack, copper ends showing
  const cab = (x0, x1, y0, y1, z0, z1) => zone.box(x0, x1, y0, y1, z0, z1, K.black, false, false);
  const cu = (x, y, z) => zone.box(x - 0.025, x + 0.025, y - 0.025, y + 0.025, z - 0.025, z + 0.025, K.copper, false, false);
  for (let i = 0; i < 5; i++) {
    const x = dx0 + 0.4 + i * 0.9;
    cab(x, x + 0.04, top, top + 0.04, dz0 + 0.1, dz1 - 0.05); cab(x, x + 0.04, FL, top, dz0 - 0.03, dz0); cab(x, x + 0.04, FL, FL + 0.04, dz0 - 1.2 - i * 0.1, dz0);
    cu(x + 0.02, top + 0.06, dz0 + 0.1);
  }
  cab(dx1, ix1 - 0.5, FL, FL + 0.05, iz1 - 2.0, iz1 - 1.95);
  // relay rack against the east wall (front faces west) and a second along the partition (front faces north)
  rack(zone, ix1 - 0.5, ix1, -8.25, -6.0, 'x', -1);
  rack(zone, 9.2, 11.4, -9 + PT / 2, -9 + PT / 2 + 0.5, 'z', 1);
  // ceiling cable tray from the rack across the room, with a drop to the desk
  cab(7.0, ix1 - 0.5, F.ceil - 0.12, F.ceil - 0.06, -8.5, -8.3);
  cab(7.0, 7.06, F.ceil - 0.12, F.ceil - 0.06, -8.5, dz0 + 0.06);
  cab(7.0, 7.06, top + 0.04, F.ceil - 0.06, dz0, dz0 + 0.06);
  cu(7.03, top + 0.06, dz0 + 0.03);
  // a chair
  zone.box(7.0, 7.45, FL, FL + 0.45, -7.7, -7.25, K.seat, true, false);
  zone.box(7.0, 7.45, FL + 0.45, FL + 0.9, -7.7, -7.65, K.seat, false, false);
  sign(zone, 'diagram', 5.8, 1.9, -9 + PT / 2 + 0.02, 1.4, 0.7, '+z');
}

// A steel cabinet with a grid of relay boxes on its front and a few indicator lamps (red, green, amber).
// front: 'x' = the front faces along x (west if dir -1), 'z' = along z (north if dir +1).
export function rack(zone, x0, x1, z0, z1, front, dir, bottom = FL, height = 2.1, ceilY = F.ceil) {
  zone.box(x0, x1, bottom, bottom + height, z0, z1, C.steel, true, true);
  const items = [], lamps = [];
  const cols = Math.floor(((front === 'x' ? z1 - z0 : x1 - x0) - 0.2) / 0.2), rows = Math.floor((height - 0.3) / 0.28);
  const colours = [0xd9583b, 0x3d5a3a, 0xe0b25a];
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
    const u = (front === 'x' ? z0 : x0) + 0.2 + c * 0.2, y = bottom + 0.3 + r * 0.28;
    const fx = dir < 0 ? x0 - 0.03 : x1 + 0.03, fz = dir < 0 ? z0 - 0.03 : z1 + 0.03;
    items.push(front === 'x' ? { x: fx, y, z: u, sx: 0.07, sy: 0.16, sz: 0.13 } : { x: u, y, z: fz, sx: 0.13, sy: 0.16, sz: 0.07 });
    if ((r * 7 + c * 3) % 5 === 0) {
      const lx = dir < 0 ? x0 - 0.075 : x1 + 0.075, lz = dir < 0 ? z0 - 0.075 : z1 + 0.075, col = colours[(r + c) % 3];
      lamps.push(front === 'x' ? { x: lx, y: y + 0.12, z: u, c: col } : { x: u, y: y + 0.12, z: lz, c: col });
    }
  }
  zone.instances(unitBox, K.black, items);
  indicators(zone, lamps, 0.04);
  // cable bundle going up from the top of the cabinet
  zone.box((x0 + x1) / 2 - 0.05, (x0 + x1) / 2 + 0.05, bottom + height, ceilY, (z0 + z1) / 2 - 0.05, (z0 + z1) / 2 + 0.05, K.black, false, false);
}

function vestibule(zone) {
  bench(zone, 3.7, -15.5, 2.4, 'z', K.seat, 1);
  zone.box(-3.9, -3.5, FL, FL + 0.6, -17.3, -16.9, C.steel, true, false);                                    // a rubbish bin
  zone.box(-4.17, -4.1, 1.7, 1.8, -16.2, -14.4, K.seat, false, false);                                       // a coat hook board
  for (let i = 0; i < 5; i++) zone.box(-4.1, -3.98, 1.62, 1.7, -16.1 + i * 0.35, -16.05 + i * 0.35, C.steel, false, false);
  sign(zone, 'notice', -4.15, 2.2, -14.2, 0.9, 0.45, '+x');
}
