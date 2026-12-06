// Inside the high nave (#308): concrete floor, the two inspection pits, a locomotive under repair on track 1, a wagon on
// trestles without its bogies on track 2, removed bogies and wheelsets, the wheel lathe, a welder, shelves, the overhead
// crane, roof ties, and the foreman's office on a mezzanine. Drawn only when you are near (see works.js).
import * as THREE from 'three';
import { wall, hangLamps, place, boxesGeo } from './worksKit.js';
import { pits, PIT } from './pits.js';
import { wheelset, bogie, shelf, drum, bottle } from './worksParts.js';
import { createShunter } from '../depotTrain.js';
import { PLACES as P, TRACKS as TR, BUILD_COLORS as C } from '../../data/depot2.js';

const N = P.hall.nave, M = P.hall.mezz;
const IX0 = N.x0 + 0.4, IX1 = N.x1 - 0.4, IZ0 = N.z0 + 0.4, IZ1 = N.z1 - 0.4;   // the nave's inside
const RAIL = 0.28;   // top of the rails
const [X1, X2] = TR.hallTrackX;

/** A solid footprint: collider from y0 to y1. */
const solid = (zone, x0, x1, y0, y1, z0, z1) => zone.wall(x0, x1, y0, y1, z0, z1);

function floorAndPits(zone) {
  const xs = [IX0, pits[0].x0, pits[0].x1, pits[1].x0, pits[1].x1, IX1];
  for (let i = 0; i < 5; i++) {
    if (i % 2 === 0) zone.box(xs[i], xs[i + 1], 0, 0.05, N.z0, IZ1, C.darkConcrete, false, false);
    else {
      zone.box(xs[i], xs[i + 1], 0, 0.05, N.z0, PIT.z0, C.darkConcrete, false, false);
      zone.box(xs[i], xs[i + 1], 0, 0.05, PIT.z1, IZ1, C.darkConcrete, false, false);
    }
  }
  for (const p of pits) {
    const D = PIT.depth;
    zone.box(p.x0, p.x1, -D - 0.05, -D, p.z0 + PIT.ramp, p.z1, C.mud, false, false);                         // the floor
    const ramp = zone.box(-0.5, 0.5, -0.025, 0.025, -0.5, 0.5, C.mud, false, false);                        // the ramp at the south end
    ramp.scale.set(p.x1 - p.x0, 0.05, Math.hypot(PIT.ramp, D));
    ramp.position.set(p.x, -D / 2, p.z0 + PIT.ramp / 2);
    ramp.rotation.x = Math.atan2(D, PIT.ramp);
    for (const [a, b] of [[p.x0 - 0.3, p.x0], [p.x1, p.x1 + 0.3]]) zone.box(a, b, -D, 0.12, p.z0, p.z1, C.concrete, false, false);   // the walls carry the rails
    zone.box(p.x0 - 0.3, p.x1 + 0.3, -D, 0.12, p.z1, p.z1 + 0.3, C.concrete, false, false);                  // the back wall
    // Keep you inside: the pit's walls only stop someone who is already down in it (they end just under the floor line),
    // set 0.34 m out so the body, 0.35 m wide, fits exactly in the hole.
    solid(zone, p.x1 + 0.34, p.x1 + 0.7, -D - 0.1, -0.001, p.z0, p.z1 + 0.7);
    solid(zone, p.x0 - 0.7, p.x0 - 0.34, -D - 0.1, -0.001, p.z0, p.z1 + 0.7);
    solid(zone, p.x0 - 0.7, p.x1 + 0.7, -D - 0.1, -0.001, p.z1 + 0.34, p.z1 + 0.7);
  }
}

/** Walls' inside: pilasters on the west wall, the crane's runways, roof ties with king posts, windows' inner panes are in worksHall. */
function structure(zone) {
  const mid = (N.x0 + N.x1) / 2;
  for (let z = N.z0 + 2; z < N.z1; z += 5) zone.box(IX0, IX0 + 0.3, 0, 7.4, z - 0.3, z + 0.3, C.brickDark, false);
  zone.box(IX0, IX0 + 0.45, 6.9, 7.3, IZ0, IZ1, C.steel, false, false);     // crane runway, west
  zone.box(IX1 - 0.45, IX1, 6.9, 7.3, IZ0, IZ1, C.steel, false, false);     // east
  for (let z = N.z0 + 2.5; z < N.z1; z += 5) {
    zone.box(IX0, IX1, 8.2, 8.45, z - 0.1, z + 0.1, C.steel, false, false);      // roof tie
    zone.box(mid - 0.07, mid + 0.07, 8.4, 11.7, z - 0.07, z + 0.07, C.steel, false, false);   // king post
    for (const s of [-1, 1]) {   // struts
      const m = zone.box(-0.5, 0.5, -0.04, 0.04, -0.04, 0.04, C.steel, false, false);
      m.scale.set(4.2, 0.08, 0.12); m.position.set(mid + s * 1.7, 9.7, z); m.rotation.z = -s * 0.62;
    }
  }
  // the overhead crane: a bridge girder over both tracks, a trolley, a chain and a hook, a small cab hanging under one end
  const cz = 129;
  zone.box(IX0, IX1, 7.3, 8.1, cz - 0.4, cz + 0.4, C.rust, false, false);
  zone.box(IX0, IX0 + 1.0, 7.0, 7.3, cz - 0.9, cz + 0.9, C.steel, false, false);
  zone.box(IX1 - 1.0, IX1, 7.0, 7.3, cz - 0.9, cz + 0.9, C.steel, false, false);
  zone.box(-87.6, -86.2, 6.7, 7.3, cz - 0.6, cz + 0.6, C.steel, false, false);                // trolley
  zone.box(-86.94, -86.86, 4.9, 6.7, cz - 0.04, cz + 0.04, C.steel, false, false);            // chain
  zone.box(-87.1, -86.7, 4.4, 4.9, cz - 0.15, cz + 0.15, C.yellow, false, false);             // hook block
  zone.box(IX0 + 0.1, IX0 + 1.4, 5.5, 7.0, cz - 0.7, cz + 0.7, C.green, false, false);        // cab
  zone.box(IX0 + 1.38, IX0 + 1.42, 5.9, 6.7, cz - 0.5, cz + 0.5, C.glass, false, false);
}

/** The loco under repair on track 1: a diesel shunter (depotTrain.js) with its hood and one pair of wheels taken off. */
function loco(zone, z) {
  const { group } = createShunter(7);
  for (const c of [...group.children]) {
    const p = c.position;
    const wheelAt = (zz) => c.geometry?.parameters?.radiusTop === 0.52 && Math.abs(p.z - zz) < 0.01;
    if ((p.z > -1.8 && p.y > 1.5) || wheelAt(2.2) || (Math.abs(p.z - 2.2) < 0.01 && p.y > 0.7 && p.y < 0.8)) group.remove(c);   // the hood, doors, radiator, lamp, one wheelset and its crank pins
  }
  group.position.set(X1, RAIL, z);
  zone.group.add(group);
  const gx = X1, w = RAIL;
  // the engine block, left bare where the hood was, and its cylinder heads
  zone.box(gx - 0.8, gx + 0.8, w + 1.4, w + 2.3, z - 1.7, z + 2.9, C.rail, false);
  for (let i = 0; i < 4; i++) for (const s of [-1, 1]) zone.box(gx + s * 0.45 - 0.2, gx + s * 0.45 + 0.2, w + 2.3, w + 2.7, z - 1.4 + i * 0.95, z - 0.9 + i * 0.95, C.steel, false, false);
  zone.box(gx - 0.1, gx + 0.1, w + 2.7, w + 2.85, z - 1.6, z + 2.8, C.copper, false, false);                // a copper pipe
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) zone.box(gx + sx * 1.1 - 0.17, gx + sx * 1.1 + 0.17, 0.1, w + 0.86, z + sz * 3.4 - 0.17, z + sz * 3.4 + 0.17, C.steel, false);   // jack stands under the frame
  solid(zone, gx - 1.5, gx + 1.5, 0.5, 4.5, z - 4.6, z + 4.6);
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) solid(zone, gx + sx * 1.1 - 0.17, gx + sx * 1.1 + 0.17, 0, 0.5, z + sz * 3.4 - 0.17, z + sz * 3.4 + 0.17);
}

/** The wagon on trestles on track 2: a body without its bogies, raised on four steel stands. */
function wagonOnTrestles(zone, z) {
  const LIFT = 1.1;
  const body = boxesGeo([[0, 2.175, 0, 10, 2.45, 2.8]]);   // like the goods wagons' body (rollingStock.js), without bogies
  const frame = boxesGeo([[0, 0.91, 0, 10.2, 0.22, 2.86], [0, 3.46, 0, 10.1, 0.12, 2.9],
    ...[-1, 1].flatMap((e) => [-0.9, 0.9].map((s) => [e * 5.35, 1.05, s, 0.4, 0.28, 0.28]))]);
  for (const g of [{ geo: body, color: C.wagon }, { geo: frame, color: C.steel }]) zone.instances(g.geo, g.color, [{ x: X2, y: LIFT, z, ry: Math.PI / 2 }], true);
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
    const x = X2 + sx * 1.0, zz = z + sz * 3.6;
    zone.box(x - 0.25, x + 0.25, 0.1, 0.91 + LIFT - 0.11, zz - 0.25, zz + 0.25, C.steel, true);
    zone.box(x - 0.4, x + 0.4, 0.1, 0.18, zz - 0.4, zz + 0.4, C.rust, false, false);
  }
  solid(zone, X2 - 1.45, X2 + 1.45, 0.8 + LIFT, 3.6 + LIFT, z - 5.2, z + 5.2);   // from the underframe up: you can walk under it
}

function machines(zone, L) {
  // removed bogies and wheelsets in the corridor between the tracks and along the west wall
  const midX = (X1 + X2) / 2;
  L.bogie.push({ x: midX + 0.2, z: 107.6, ry: 0 }, { x: midX - 0.2, z: 111.3, ry: 0.15 });
  solid(zone, midX - 1.0, midX + 1.2, 0, 1.0, 106.3, 108.9);
  solid(zone, midX - 1.1, midX + 1.0, 0, 1.0, 110.1, 112.5);
  for (let i = 0; i < 5; i++) L.wheelset.push({ x: -93.45, z: 107.6 + i * 2.0, ry: 0 });
  solid(zone, -94.5, -92.4, 0, 0.95, 106.9, 115.7);
  L.wheelset.push({ x: midX, z: 116.5, ry: 1.2 });
  solid(zone, midX - 0.5, midX + 0.5, 0, 0.95, 115.8, 117.2);
  // the engine lifted out of the loco, on timber
  zone.box(-94.0, -92.7, 0.05, 0.25, 132.2, 135.2, C.wood, false, false);
  zone.box(-93.9, -92.8, 0.25, 1.15, 132.5, 134.9, C.rail, false);
  for (let i = 0; i < 4; i++) zone.box(-93.7, -93.0, 1.15, 1.45, 132.7 + i * 0.6, 133.05 + i * 0.6, C.steel, false, false);
  solid(zone, -94.0, -92.7, 0, 1.45, 132.2, 135.2);
  // the wheel lathe between the tracks at the north end: a bed, two headstocks, a wheelset between centres
  const lz = 148;
  zone.box(midX - 1.2, midX + 1.2, 0.05, 0.7, lz - 1.6, lz + 1.6, C.green, false);
  zone.box(midX - 1.2, midX + 1.2, 0.7, 1.9, lz - 1.6, lz - 1.0, C.green, false);
  zone.box(midX - 1.2, midX + 1.2, 0.7, 1.9, lz + 1.0, lz + 1.6, C.green, false);
  zone.box(midX - 0.2, midX + 0.2, 0.7, 1.0, lz - 0.9, lz + 0.9, C.steel, false, false);
  zone.box(midX - 1.0, midX + 1.0, 0.7, 0.85, lz - 0.2, lz + 0.2, C.steel, false, false);
  for (const s of [-1, 1]) zone.box(midX - 0.07, midX + 0.07, 1.0, 1.9, lz + s * 0.9 - 0.01, lz + s * 0.9 + 0.01, C.steel, false, false);
  L.wheelset.push({ x: midX, z: lz, ry: Math.PI / 2, y: 0.7 });
  solid(zone, midX - 1.2, midX + 1.2, 0, 1.9, lz - 1.6, lz + 1.6);
  // a welding set and its bottles, a work table
  zone.box(-94.2, -93.4, 0.05, 1.0, 138.0, 139.0, C.green, false);
  zone.box(-94.1, -93.5, 1.0, 1.1, 138.1, 138.9, C.steel, false, false);
  L.bottle.push({ x: -93.0, z: 138.3 }, { x: -92.8, z: 138.7 }, { x: -94.3, z: 139.7 });
  zone.box(-94.2, -92.6, 0.7, 0.8, 140.0, 141.0, C.rail, false);
  for (const [x, z] of [[-94.1, 140.1], [-92.7, 140.1], [-94.1, 140.9], [-92.7, 140.9]]) zone.box(x - 0.04, x + 0.04, 0.05, 0.7, z - 0.04, z + 0.04, C.steel, false, false);
  solid(zone, -94.3, -92.5, 0, 1.4, 137.9, 141.1);
  // shelves along the west wall at the north end
  for (let i = 0; i < 5; i++) L.shelf.push({ x: IX0 + 0.3, z: 142.4 + i * 1.8, ry: Math.PI / 2 });
  solid(zone, IX0, IX0 + 0.6, 0, 2.2, 141.5, 151.4);
  // oil drums by the south gates
  for (const [x, z] of [[-93.9, 105.3], [-93.4, 105.9], [-81.3, 105.2]]) { L.drum.push({ x, z }); solid(zone, x - 0.3, x + 0.3, 0, 0.9, z - 0.3, z + 0.3); }
}

/** The foreman's office on a mezzanine over the east wall (z 106.5..118, floor 3 m up), with stairs from the north. */
function mezzanine(zone) {
  const Y = M.y;
  zone.box(M.x0, M.x1, Y - 0.2, Y, M.z0, M.z1, C.wood, false);
  solid(zone, M.x0, M.x1, Y - 0.2, Y, M.z0, M.z1);
  for (const [x, z] of [[M.x0 + 0.15, M.z0 + 0.15], [M.x0 + 0.15, M.z1 - 0.15], [M.x0 + 0.15, (M.z0 + M.z1) / 2]]) {
    zone.box(x - 0.12, x + 0.12, 0, Y - 0.2, z - 0.12, z + 0.12, C.steel, false);
    solid(zone, x - 0.12, x + 0.12, 0, Y - 0.2, z - 0.12, z + 0.12);
  }
  // the office room: z 106.5..113.5, windows toward the hall, a door onto the deck in its north wall
  const oz1 = 113.5, h = 2.9;
  wall(zone, 'z', M.z0, oz1, M.x0, M.x0 + 0.2, h, C.hutGrey, [], true, Y);
  zone.box(M.x0 - 0.04, M.x0 + 0.24, Y + 1.0, Y + 2.2, M.z0 + 0.5, oz1 - 0.5, C.glass, false, false);   // the long window over the hall
  wall(zone, 'x', M.x0, M.x1, M.z0, M.z0 + 0.2, h, C.hutGrey, [], true, Y);
  wall(zone, 'x', M.x0, M.x1, oz1 - 0.2, oz1, h, C.hutGrey, [{ a: M.x1 - 1.5, b: M.x1 - 0.5, top: 2.1 }], true, Y);
  zone.box(M.x0 - 0.1, M.x1 + 0.1, Y + h, Y + h + 0.2, M.z0 - 0.1, oz1 + 0.1, C.tar);
  // furniture: a desk with a lamp, a chair, a cabinet, a drawing board on the wall
  zone.box(M.x1 - 1.7, M.x1 - 0.6, Y, Y + 0.75, 108.0, 110.2, C.wood, true);
  zone.box(M.x1 - 1.6, M.x1 - 1.3, Y + 0.75, Y + 0.95, 108.8, 109.4, C.paper, false, false);
  zone.box(M.x1 - 2.4, M.x1 - 1.9, Y, Y + 0.45, 108.7, 109.2, C.wood, false, false);
  zone.box(M.x1 - 0.55, M.x1 - 0.05, Y, Y + 1.8, 111.0, 112.4, C.steel, true);
  zone.box(M.x1 - 0.1, M.x1, Y + 1.0, Y + 1.9, 106.9, 108.0, C.paper, false, false);
  hangLamps(zone, [{ x: M.x0 + 1.5, z: 109.5, top: Y + h, drop: 0.5, floor: Y, pool: 2.4 }]);
  // the deck in front of the room, a railing on the hall side, and the stairs down to the floor
  const sx0 = M.x0 + 0.5, sx1 = sx0 + 1.4, steps = 9, run = 0.55;
  for (const [a, b] of [[oz1 + 0.1, M.z1]]) {
    zone.box(M.x0, M.x0 + 0.05, Y + 0.9, Y + 1.0, a, b, C.steel, false, false);
    zone.box(M.x0, M.x0 + 0.05, Y, Y + 0.9, a, a + 0.05, C.steel, false, false);
    zone.wall(M.x0 - 0.05, M.x0 + 0.1, Y, Y + 1.0, a, b);
  }
  for (const [a, b] of [[M.x0, sx0 - 0.1], [sx1, M.x1]]) {                  // the deck's north edge, either side of the stairs
    zone.wall(a, b, Y, Y + 1.0, M.z1 - 0.1, M.z1);
    zone.box(a, b, Y + 0.9, Y + 1.0, M.z1 - 0.06, M.z1, C.steel, false, false);
  }
  for (let k = 1; k <= steps; k++) {
    const top = Y * k / steps, z0 = M.z1 + (steps - k) * run, z1 = z0 + run;   // step 9 is the top one, next to the deck
    zone.box(sx0, sx1, 0, top, z0, z1, C.concrete, true);
    zone.box(sx0 - 0.05, sx0, top, top + 0.9, z0, z1, C.steel, false, false);        // the stair's rail on the open side
    zone.wall(sx0 - 0.1, sx0 + 0.02, top, top + 1.0, z0, z1);
  }
  zone.box(sx0 - 0.05, sx0 + 0.02, Y + 0.9, Y + 1.0, M.z1, M.z1 + steps * run, C.steel, false, false);
}

export function buildNaveInside(zone) {
  const L = { shelf: [], bogie: [], wheelset: [], drum: [], bottle: [] };
  floorAndPits(zone);
  structure(zone);
  loco(zone, 126);
  wagonOnTrestles(zone, 134);
  machines(zone, L);
  mezzanine(zone);
  place(zone, shelf(), L.shelf);
  place(zone, bogie(), L.bogie, true);
  place(zone, wheelset(), L.wheelset);
  place(zone, drum(), L.drum);
  place(zone, bottle(), L.bottle);
  hangLamps(zone, [108.5, 122, 138, 150].map((z) => ({ x: (X1 + X2) / 2, z, top: 8.2, drop: 2.4, pool: 4.2 })));
  return L;
}
