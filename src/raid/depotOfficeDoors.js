// The office's doors, all real ones (doors.js: look at one and press F; crouch = slow and quiet).
// The double front door, the doors of the rooms off the corridor (both floors) and the two toilet
// cubicles. Everything starts shut except the first cubicle and two doors left ajar for atmosphere.
// Hinge sides are chosen so no leaf swings into furniture or the stairs (checked with a script, see the PR).
// Opening the front door while the alarm is armed sets it off (ctx.hooks.entrance, wired in depot.js).
import { makeDoor } from './doors.js';
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { COL, mat, slab } from './depotOfficeParts.js';
import { LV, PL, DOORS } from './depotOfficeShell.js';

const { F1, F2 } = LV;
const HZ = O.D / 2;

// Doors in the partition along x = PL.cx: z of the doorway, which floor, hinge side, how far ajar (+ = swung east, into the room).
// flip: hinged on the north (higher z) jamb. All are 1.3 m doorways.
const ROOM_DOORS = [
  { z: DOORS.ground[0].z, floor: F1, flip: false },
  { z: DOORS.ground[1].z, floor: F1, flip: false, ajar: 1.2 },
  { z: DOORS.ground[2].z, floor: F1, flip: false },
  { z: DOORS.upper[0].z, floor: F2, flip: false, ajar: 1.2 },
  { z: DOORS.upper[1].z, floor: F2, flip: false },
];
const DOOR_W = 1.3, DOOR_H = 2.1;

// A strip on a leaf, measured from the hinge along the leaf (a0..a1), up (y0..y1), on the side `side` (+1 / -1) of it.
function onLeaf(door, w, a0, a1, y0, y1, side, thick, color) {
  const dir = door.flip ? -1 : 1;
  const x0 = Math.min(dir * a0, dir * a1), x1 = Math.max(dir * a0, dir * a1);
  const z0 = side > 0 ? 0.025 : -0.025 - thick, z1 = side > 0 ? 0.025 + thick : -0.025;
  slab(door.group, color, x0, x1, y0, y1, z0, z1);
}

function register(ctx, door, floor) {
  door.group.position.y = floor;
  door.closed.translate(new THREE.Vector3(0, floor, 0));
  if (!door.collider.isEmpty()) door.collider.copy(door.closed);
  door.group.userData.noMerge = true;       // it moves: kept out of the merge
  door.group.userData.acoustic = 'wood';
  ctx.group.add(door.group);
  ctx.doors.push(door);
  return door;
}

export function buildOfficeDoors(ctx) {
  // ---- the front door: two heavy dark leaves, 0.9 m each, with steel kick plates and brass handles ----
  const zd = HZ - O.T / 2;
  for (const flip of [false, true]) {
    const d = makeDoor({
      alongX: true, mid: flip ? 0.45 : -0.45, fixed: zd, width: 0.9, height: 2.2, T: O.T, mat: mat(COL.plankDark), flip,
      onUse: (door) => { if (door.open) ctx.hooks.entrance?.(door); },
    });
    const w = 0.84;
    for (const a of [0.2, 0.6]) onLeaf(d, w, a - 0.04, a + 0.04, 0.1, 2.06, 1, 0.02, COL.plankMid);   // battens, outside
    onLeaf(d, w, 0, w, 0, 0.4, 1, 0.03, COL.steel);                                                  // kick plate
    onLeaf(d, w, 0.7, 0.78, 1.0, 1.15, 1, 0.045, COL.yellow);                                        // a worn brass handle
    register(ctx, d, F1);
  }

  // ---- the rooms' doors: plank leaves with a kick plate and a brass handle ----
  for (const r of ROOM_DOORS) {
    const d = makeDoor({
      alongX: false, mid: r.z, fixed: PL.cx, width: DOOR_W, height: DOOR_H, T: 0.12, mat: mat(COL.plank), flip: r.flip, ajar: r.ajar ?? 0,
    });
    const w = DOOR_W - 0.06;
    for (const side of [1, -1]) {
      onLeaf(d, w, 0, w, 0, 0.3, side, 0.012, COL.plankDark);
      onLeaf(d, w, w - 0.17, w - 0.09, 0.95, 1.05, side, 0.03, COL.yellow);
    }
    register(ctx, d, r.floor);
  }

  // ---- the toilet cubicles (back wall of the toilet, z = -5.1): short green doors, the first one open ----
  for (const [mid, ajar] of [[1.95, 1.25], [3.45, 0]]) {
    const d = makeDoor({ alongX: true, mid, fixed: -5.1, width: 1.5, height: 1.8, T: 0.06, mat: mat(COL.guardGreen), lift: 0.45, ajar });
    onLeaf(d, 1.44, 1.2, 1.3, 1.0, 1.1, 1, 0.03, COL.steel);                                          // a latch
    onLeaf(d, 1.44, 1.2, 1.3, 1.0, 1.1, -1, 0.03, COL.steel);
    register(ctx, d, F1);
  }
}
