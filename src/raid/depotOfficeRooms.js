// What is in the office's rooms (local frame, see depotOfficeShell.js for the walls):
// ground floor: entrance hall, corridor, accounts office with a safe, canteen, toilet;
// upper floor: waiting hall with a sofa and a small archive, the manager's office, the meeting room.
// Doors in the partitions hang ajar (leaves with no collider). Loot spots go to ctx.loot.
import * as THREE from 'three';
import { COL, mat, slab, put, cylinder, canvasTex } from './depotOfficeParts.js';
import { LV, PL, DOORS } from './depotOfficeShell.js';
import { desk, chair, stool, table, cabinet, safe, shelves, sofa, thing, decal, posterTex, ceilingLamp } from './depotOfficeFurniture.js';

const { F1, C1, F2, C2 } = LV;

// A door leaf hanging ajar in a doorway (1.2 m) of the wall along x = PL.cx: hinge on the north side, swung east
// nearly flat against the room's wall, so it never looks like it blocks the way.
function ajarDoor(ctx, z, floor, angle = 1.4) {
  const pivot = new THREE.Group();
  pivot.position.set(PL.cx, floor, z + 0.58);
  pivot.rotation.y = Math.PI / 2 - angle;           // from "towards -z" (closed), swung open into the room (+x)
  slab(pivot, COL.plank, 0.02, 1.16, 0.02, 2.05, -0.025, 0.025);
  slab(pivot, COL.plankDark, 0.02, 1.16, 0.02, 0.3, -0.03, 0.03);
  slab(pivot, COL.yellow, 1.05, 1.12, 0.95, 1.05, -0.04, 0.04);
  ctx.group.add(pivot);
}

const noticeTex = () => canvasTex(128, 96, (g) => {
  g.fillStyle = '#5a4632'; g.fillRect(0, 0, 128, 96);                 // cork board in a wooden frame
  g.fillStyle = '#7a6c44'; g.fillRect(4, 4, 120, 88);
  const sheets = [[8, 8, 34, 44, '#cdb98a'], [48, 10, 30, 28, '#a8a497'], [84, 8, 36, 50, '#b5b1a0'], [10, 58, 30, 30, '#a8a497'], [50, 46, 34, 40, '#cdb98a'], [90, 64, 30, 24, '#94543c']];
  for (const [x, y, w, h, c] of sheets) {
    g.fillStyle = c; g.fillRect(x, y, w, h);
    g.fillStyle = 'rgba(38,34,27,0.7)'; g.fillRect(x + 3, y + 4, w - 6, 3);
    for (let i = 0; i < 4; i++) g.fillRect(x + 3, y + 11 + i * 5, (w - 6) * (0.4 + ((i * 37 + x) % 5) / 10), 1);
    g.fillStyle = '#2b2d27'; g.fillRect(x + w / 2 - 1, y - 1, 2, 2);       // a pin
  }
  g.fillStyle = 'rgba(20,18,14,0.35)'; g.fillRect(0, 0, 128, 14);       // damp
  g.fillStyle = '#cdb98a'; g.font = 'bold 9px monospace'; g.fillText('ОБЪЯВЛЕНИЯ', 36, 91);
});
const calendarTex = () => posterTex(48, 64, (g) => {
  g.fillStyle = '#cdb98a'; g.fillRect(2, 2, 44, 60);
  g.fillStyle = '#4f6b4c'; g.fillRect(2, 2, 44, 24);
  g.fillStyle = '#26221b'; g.font = 'bold 9px monospace'; g.fillText('МАРТ', 14, 40);
  for (let i = 0; i < 5; i++) for (let j = 0; j < 6; j++) g.fillRect(6 + j * 6, 44 + i * 3, 3, 1);
});
const mapTex = () => canvasTex(160, 96, (g) => {
  g.fillStyle = '#cdb98a'; g.fillRect(0, 0, 160, 96);
  g.strokeStyle = '#26221b'; g.lineWidth = 1; g.strokeRect(2, 2, 156, 92);
  g.strokeStyle = '#5a3a26'; g.lineWidth = 2;                                        // the lines
  for (const pts of [[[10, 80], [50, 60], [90, 62], [150, 20]], [[50, 60], [70, 30], [110, 14]], [[90, 62], [120, 84]]]) {
    g.beginPath(); g.moveTo(...pts[0]); for (const p of pts.slice(1)) g.lineTo(...p); g.stroke();
  }
  g.fillStyle = '#26221b';
  for (const [x, y] of [[10, 80], [50, 60], [90, 62], [150, 20], [70, 30], [110, 14], [120, 84]]) g.fillRect(x - 2, y - 2, 5, 5);   // stations
  g.fillStyle = 'rgba(90,70,50,0.35)'; g.fillRect(0, 60, 160, 14);               // a water stain
});
const chalkTex = () => canvasTex(128, 64, (g) => {
  g.fillStyle = '#5a4632'; g.fillRect(0, 0, 128, 64);
  g.fillStyle = '#2f4a2e'; g.fillRect(4, 4, 120, 56);
  g.fillStyle = 'rgba(200,196,180,0.45)';
  for (let i = 0; i < 6; i++) g.fillRect(10 + (i * 7) % 30, 10 + i * 8, 40 + (i * 23) % 50, 1);
  g.fillRect(24, 16, 30, 14);
});
const mirrorTex = () => canvasTex(40, 56, (g) => {
  g.fillStyle = '#3a4448'; g.fillRect(0, 0, 40, 56);
  g.fillStyle = '#a7adaf'; g.fillRect(3, 3, 34, 50);
  g.strokeStyle = '#2b2d27'; g.lineWidth = 1;                                       // the crack
  g.beginPath(); g.moveTo(8, 3); g.lineTo(18, 24); g.lineTo(12, 40); g.lineTo(26, 53); g.moveTo(18, 24); g.lineTo(34, 20); g.stroke();
  g.fillStyle = 'rgba(43,45,39,0.35)'; g.fillRect(3, 40, 34, 13);
});
const postersTex = (text) => posterTex(40, 56, (g) => {
  g.fillStyle = '#94543c'; g.fillRect(3, 3, 34, 20);
  g.fillStyle = '#26221b'; g.font = 'bold 6px monospace'; g.fillText(text, 5, 33);
  for (let i = 0; i < 6; i++) g.fillRect(5, 38 + i * 3, 20 + (i * 11) % 12, 1);
});

// Every walkable gap in here is 1.2 m or more (the player is 0.7 m wide), so furniture either stands flush
// against a wall, or against another piece (chairs overlap their desks), or leaves a full 1.2 m aisle.
export function buildGroundRooms(ctx) {
  const y = F1;
  for (const z of DOORS.ground.map((d) => d.z)) ajarDoor(ctx, z, F1, 1.4);

  // ---- entrance hall (x -4.2..4.2, z 3.1..6.7): the stairs run along its north wall (see the shell) ----
  // a coat hanger board with coats on the west wall, a bench in the south-east corner, the notice board, an extinguisher, a mat
  slab(ctx.group, COL.plank, -4.2, -4.14, y + 1.55, y + 1.7, 3.6, 5.5);
  for (const [z, c, h] of [[3.95, COL.steel, 0.9], [4.4, COL.cloth, 1.0], [4.85, COL.plankDark, 0.8], [5.3, COL.guardGreen, 0.95]]) {
    put(ctx.group, COL.steel, 0.12, 0.03, 0.03, -4.08, y + 1.6, z);
    put(ctx.group, c, 0.14, h, 0.4, -4.02, y + 1.55 - h / 2, z);
  }
  ctx.solid(-4.2, -3.85, y + 0.4, y + 1.8, 3.6, 5.5);
  slab(ctx.group, COL.plank, 2.8, 4.2, y + 0.4, y + 0.45, 6.3, 6.7);            // the bench, in the south-east corner under the window
  for (const x of [2.85, 4.07]) slab(ctx.group, COL.plankDark, x, x + 0.08, y, y + 0.4, 6.3, 6.7);
  ctx.solid(2.8, 4.2, y, y + 0.46, 6.3, 6.7);
  decal(ctx, noticeTex(), 1.5, 1.1, -0.9, y + 1.65, 3.135, 0, 1);               // on the stairs' wall: above the steps' bottom end
  decal(ctx, postersTex('КУРИТЬ ЗАПРЕЩЕНО'), 0.42, 0.58, -1.85, y + 1.55, 3.135, 0, 1);
  cylinder(ctx.group, COL.brickRed, 0.08, 0.08, 0.45, 3.5, y + 0.95, 3.25, 8);   // fire extinguisher, east of the stairs' top
  put(ctx.group, COL.steel, 0.12, 0.04, 0.12, 3.5, y + 1.2, 3.17);
  slab(ctx.group, COL.steel, -0.7, 0.7, y, y + 0.015, 6.05, 6.65);              // the door mat
  for (const [x, z] of [[-2.0, 4.6], [0.2, 5.6], [2.6, 5.6]]) ceilingLamp(ctx, x, z, C1);

  // ---- corridor (x -4.2..-2.16, 2 m wide) ----
  slab(ctx.group, COL.plank, -4.2, -3.8, y + 0.4, y + 0.45, -1.4, 0.2);          // a long bench along the west wall
  for (const z of [-1.35, 0.1]) slab(ctx.group, COL.plankDark, -4.15, -3.85, y, y + 0.4, z, z + 0.08);
  ctx.solid(-4.2, -3.8, y, y + 0.46, -1.4, 0.2);
  cylinder(ctx.group, COL.rust, 0.14, 0.11, 0.3, -3.95, y + 0.15, -6.45, 8);      // a mop bucket and the mop, in the dead-end corner
  cylinder(ctx.group, COL.plank, 0.015, 0.015, 1.3, -4.1, y + 0.65, -6.55, 4).rotation.z = 0.12;
  ctx.solid(-4.2, -3.7, y, y + 0.5, -6.7, -6.2);
  for (const z of [1.0, -2.5, -5.5]) ceilingLamp(ctx, -3.18, z, C1);
  decal(ctx, postersTex('ТЕХНИКА БЕЗОПАСНОСТИ'), 0.42, 0.58, -4.165, y + 1.6, -3.4, 1, 0);

  // ---- accounts office (x -2.04..4.2, z 0.06..2.98) ----
  desk(ctx, 0.6, 2.68, y, 1.5, 0.6);                                              // along the hall wall
  chair(ctx, 0.6, 2.18, y, 0);                                                    // pulled up to it (touching: no gap to get wedged in)
  desk(ctx, 3.85, 2.23, y, 0.7, 1.5);                                             // in the south-east corner
  chair(ctx, 3.3, 2.23, y, Math.PI / 2);
  thing(ctx, 0.5, y + 0.76, 2.65, 0.32, 0.12, 0.3, COL.steel);                    // a typewriter
  thing(ctx, 3.85, y + 0.76, 2.7, 0.3, 0.1, 0.25, COL.steel);                     // a telephone
  cabinet(ctx, 0.4, 0.26, y, 0.8, 0.4, 1.7, [0, 1]);                              // against the canteen wall, in a row
  cabinet(ctx, 1.2, 0.26, y, 0.8, 0.4, 1.7, [0, 1], { drawers: 3 });
  safe(ctx, 1.9, 0.36, y, [0, 1]);
  ceilingLamp(ctx, 1.0, 1.5, C1);
  ctx.loot.push([0.55, y + 0.76, 2.65, 0.4], [0.4, y + 1.7, 0.26, 1.2]);

  // ---- canteen / social room (z -3.36..-0.06) ----
  table(ctx, 1.4, -3.01, y, 1.7, 0.7, { top: COL.plankMid });                     // along the toilet wall
  for (const [x, z] of [[0.9, -2.48], [1.9, -2.48], [0.37, -3.01], [2.43, -3.01]]) stool(ctx, x, z, y);   // touching the table
  cylinder(ctx.group, COL.alu, 0.15, 0.15, 0.4, 1.2, y + 0.95, -3.01, 10);        // samovar on the table: body, neck, tap
  cylinder(ctx.group, COL.alu, 0.08, 0.14, 0.12, 1.2, y + 1.21, -3.01, 10);
  put(ctx.group, COL.yellow, 0.12, 0.04, 0.04, 1.34, y + 0.88, -3.01);
  thing(ctx, 1.75, y + 0.75, -3.15, 0.12, 0.1, 0.12, COL.cream);                  // two glasses
  thing(ctx, 1.62, y + 0.75, -2.9, 0.1, 0.1, 0.1, COL.cream);
  cabinet(ctx, -0.9, -0.285, y, 1.2, 0.45, 1.8, [0, -1], { color: COL.plank, drawers: 2 });   // the crockery cabinet, on the office wall
  slab(ctx.group, COL.plankMid, 1.2, 2.7, y + 0.85, y + 0.9, -0.49, -0.06);          // a counter with a hot plate and the electric kettle
  slab(ctx.group, COL.plankDark, 1.2, 2.7, y, y + 0.85, -0.47, -0.08);
  ctx.solid(1.2, 2.7, y, y + 0.9, -0.49, -0.06);
  cylinder(ctx.group, COL.steel, 0.12, 0.12, 0.03, 1.6, y + 0.92, -0.27, 10);
  cylinder(ctx.group, COL.alu, 0.09, 0.11, 0.22, 2.2, y + 1.01, -0.27, 8);
  put(ctx.group, COL.steel, 0.18, 0.03, 0.03, 2.32, y + 1.08, -0.27);
  decal(ctx, calendarTex(), 0.3, 0.4, 0.6, y + 1.55, -3.325, 0, 1);
  ceilingLamp(ctx, 1.4, -1.7, C1);
  ctx.loot.push([2.0, y + 0.9, -0.27, 0.9], [-0.9, y + 1.8, -0.285, 0.3]);

  // ---- toilet (z -6.7..-3.48): two cubicles along the back wall, a sink and a cracked mirror ----
  const wall = mat(COL.guardGreen);
  for (const x of [1.2, 2.7]) slab(ctx.group, wall, x - 0.02, x + 0.02, y + 0.2, y + 1.8, -6.7, -5.1);
  for (const x of [1.2, 2.7]) ctx.solid(x - 0.03, x + 0.03, y + 0.2, y + 1.8, -6.7, -5.1);
  slab(ctx.group, wall, 2.7, 4.2, y + 0.2, y + 1.8, -5.12, -5.08);                 // the second cubicle's door, shut
  ctx.solid(2.7, 4.2, y + 0.2, y + 1.8, -5.13, -5.07);
  const leaf = new THREE.Group();                                                    // the first one hangs ajar, hinged on its west post
  leaf.position.set(1.24, y, -5.1);
  leaf.rotation.y = 1.45;
  slab(leaf, wall, 0, 1.3, 0.2, 1.8, -0.02, 0.02);
  ctx.group.add(leaf);
  for (const x of [1.95, 3.45]) {
    put(ctx.group, COL.cream, 0.4, 0.38, 0.4, x, y + 0.19, -6.5);                    // the bowl, tight to the back wall
    put(ctx.group, COL.cream, 0.36, 0.3, 0.16, x, y + 1.5, -6.62);                   // the cistern, high on the wall
    put(ctx.group, COL.steel, 0.02, 1.0, 0.02, x, y + 1.0, -6.6);
    ctx.solid(x - 0.2, x + 0.2, y, y + 0.42, -6.7, -6.3);
  }
  put(ctx.group, COL.cream, 0.5, 0.14, 0.38, 0.93, y + 0.85, -6.5);                // the sink, on the back wall against the first cubicle
  put(ctx.group, COL.cream, 0.1, 0.8, 0.1, 0.93, y + 0.4, -6.55);
  cylinder(ctx.group, COL.alu, 0.015, 0.015, 0.14, 0.93, y + 1.0, -6.6, 5);
  ctx.solid(0.68, 1.18, y, y + 0.95, -6.7, -6.3);
  decal(ctx, mirrorTex(), 0.5, 0.7, 0.93, y + 1.55, -6.665, 0, 1);
  ceilingLamp(ctx, 0.0, -4.3, C1);
}

export function buildUpperRooms(ctx) {
  const y = F2;
  for (const z of DOORS.upper.map((d) => d.z)) ajarDoor(ctx, z, F2, 1.35);

  // ---- waiting hall (x -4.2..4.2, z 3.1..6.7, round the stairwell): a sofa, a little archive, a clock ----
  sofa(ctx, -3.775, 5.75, y, 1.9, [1, 0]);                                         // on the west wall in the corner, clear of the corridor's mouth
  shelves(ctx, 0.0, 6.5, y, 1.2, 0.4, 1.9, [0, -1], 2);                           // the archive, under the boarded window
  cylinder(ctx.group, COL.rust, 0.2, 0.15, 0.35, 3.9, y + 0.175, 6.4, 8);        // a pot with a half-dead plant, in the south-east corner
  for (const [dx, dz, h] of [[0, 0, 0.9], [0.1, 0.05, 0.6], [-0.08, -0.06, 0.7]]) put(ctx.group, 0x3d5a3a, 0.05, h, 0.05, 3.9 + dx, y + 0.35 + h / 2, 6.4 + dz);
  ctx.solid(3.6, 4.2, y, y + 0.4, 6.1, 6.7);
  thing(ctx, -3.75, y + 0.8, 5.0, 0.22, 0.04, 0.3, COL.paper);                    // a newspaper on the sofa arm
  const clock = cylinder(ctx.group, COL.cream, 0.2, 0.2, 0.04, -0.9, y + 2.1, 3.145, 12);
  clock.rotation.x = Math.PI / 2;
  put(ctx.group, COL.steel, 0.015, 0.14, 0.01, -0.9, y + 2.14, 3.17); put(ctx.group, COL.steel, 0.1, 0.015, 0.01, -0.85, y + 2.1, 3.17);
  for (const [x, z] of [[-1.8, 5.0], [1.8, 5.8]]) ceilingLamp(ctx, x, z, C2);
  ctx.loot.push([-3.75, y + 0.5, 5.6, 0.5]);

  // ---- corridor ----
  for (const z of [1.0, -2.5, -5.5]) ceilingLamp(ctx, -3.18, z, C2);
  slab(ctx.group, COL.plankDark, -4.2, -4.14, y + 1.0, y + 1.9, -3.2, -2.2);        // a board with a fire plan
  decal(ctx, postersTex('ПЛАН ЭВАКУАЦИИ'), 0.5, 0.65, -4.115, y + 1.45, -2.7, 1, 0);

  // ---- manager's office (x -2.04..4.2, z -1.04..2.98) ----
  slab(ctx.group, 0x4a2f27, 0.2, 2.2, y, y + 0.012, 0.1, 1.7);                     // a faded rug
  desk(ctx, 3.725, 2.08, y, 0.95, 1.8, { color: COL.plankDark, top: COL.plankMid }); // in the south-east corner (against both walls)
  put(ctx.group, COL.guardGreen, 0.5, 0.3, 0.04, 3.7, y + 0.9, 1.5);              // a desk blotter and a lamp
  thing(ctx, 3.75, y + 0.77, 2.6, 0.25, 0.1, 0.3, COL.steel);                      // telephone
  thing(ctx, 3.6, y + 0.77, 1.6, 0.35, 0.03, 0.5, COL.paper);                      // papers
  chair(ctx, 3.05, 2.08, y, Math.PI / 2, COL.sofa);                                // the manager's chair, pulled up to the desk
  chair(ctx, 1.2, 2.08, y, -Math.PI / 2);                                          // a visitor's chair, a full aisle away
  cabinet(ctx, -1.29, -0.84, y, 1.5, 0.4, 1.9, [0, 1], { color: COL.plank, drawers: 3 });   // a bookcase on the meeting-room wall, flush with the corner
  cabinet(ctx, -0.14, -0.84, y, 0.8, 0.4, 1.9, [0, 1]);
  decal(ctx, mapTex(), 1.5, 0.9, 0.8, y + 1.7, 2.945, 0, -1);                          // a map of the railway
  slab(ctx.group, COL.cream, -1.3, -0.75, y + 1.3, y + 2.05, 2.948, 2.953);          // the pale rectangle where a picture used to hang
  ceilingLamp(ctx, 1.2, 0.9, C2);
  ctx.loot.push([3.7, y + 0.77, 2.6, 0.8], [3.6, y + 0.77, 1.6, 0.2], [-0.14, y + 1.9, -0.84, 1.5]);

  // ---- meeting room (x -2.04..4.2, z -6.7..-1.16) ----
  table(ctx, 1.08, -3.93, y, 3.2, 1.0, { top: COL.plankMid });
  for (const dx of [-1.2, -0.4, 0.4, 1.2]) { chair(ctx, 1.08 + dx, -3.23, y, Math.PI, COL.plankMid, false); chair(ctx, 1.08 + dx, -4.63, y, 0, COL.plankMid, false); }
  chair(ctx, -0.72, -3.93, y, Math.PI / 2, COL.plankMid, false);                   // (chairs tucked at the table don't block, so none can trap you)
  thing(ctx, 0.5, y + 0.75, -3.93, 0.2, 0.28, 0.2, COL.alu);                        // a carafe
  thing(ctx, 1.9, y + 0.75, -3.7, 0.4, 0.03, 0.3, COL.paper);
  decal(ctx, chalkTex(), 2.0, 1.0, 1.4, y + 1.55, -1.205, 0, -1);                   // the blackboard
  ceilingLamp(ctx, 1.08, -3.93, C2);
  ctx.loot.push([1.08, y + 0.75, -3.93, 0.2]);
}
