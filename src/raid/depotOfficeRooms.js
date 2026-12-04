// What is in the office's rooms (local frame, see depotOfficeShell.js for the walls):
// ground floor: entrance hall, corridor, accounts office with a safe, canteen, toilet;
// upper floor: waiting hall with a sofa and a small archive, the manager's office, the meeting room.
// Doors in the partitions hang ajar (leaves with no collider). Loot spots go to ctx.loot.
import * as THREE from 'three';
import { COL, mat, slab, put, cylinder, canvasTex } from './depotOfficeParts.js';
import { LV, PL, DOORS } from './depotOfficeShell.js';
import { desk, chair, stool, table, cabinet, safe, shelves, sofa, thing, decal, posterTex, ceilingLamp } from './depotOfficeFurniture.js';

const { F1, C1, F2, C2 } = LV;

// A door leaf hanging ajar in a doorway of the wall along x = PL.cx: hinge on the north side, swung east.
function ajarDoor(ctx, z, floor, angle = 1.15) {
  const pivot = new THREE.Group();
  pivot.position.set(PL.cx, floor, z + 0.43);
  pivot.rotation.y = Math.PI / 2 - angle;           // from "towards -z" (closed), swung open into the room (+x)
  slab(pivot, COL.plank, 0.02, 0.86, 0.02, 2.05, -0.025, 0.025);
  slab(pivot, COL.plankDark, 0.02, 0.86, 0.02, 0.3, -0.03, 0.03);
  slab(pivot, COL.yellow, 0.75, 0.82, 0.95, 1.05, -0.04, 0.04);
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

export function buildGroundRooms(ctx) {
  const y = F1;
  for (const z of DOORS.ground.map((d) => d.z)) ajarDoor(ctx, z, F1, 1.15);

  // ---- entrance hall ----
  // a coat hanger board with coats on the west wall, a bench, the notice board, an extinguisher, a mat
  slab(ctx.group, COL.plank, -3.7, -3.64, y + 1.55, y + 1.7, 2.0, 3.9);
  for (const [z, c, h] of [[2.25, COL.steel, 0.9], [2.7, COL.cloth, 1.0], [3.15, COL.plankDark, 0.8], [3.6, COL.guardGreen, 0.95]]) {
    put(ctx.group, COL.steel, 0.12, 0.03, 0.03, -3.58, y + 1.6, z);
    put(ctx.group, c, 0.14, h, 0.4, -3.52, y + 1.55 - h / 2, z);
  }
  ctx.solid(-3.7, -3.35, y + 0.4, y + 1.8, 2.0, 3.9);
  slab(ctx.group, COL.plank, -3.55, -3.15, y + 0.4, y + 0.45, 4.5, 5.6);        // the bench
  for (const z of [4.55, 5.5]) slab(ctx.group, COL.plankDark, -3.55, -3.15, y, y + 0.4, z, z + 0.08);
  ctx.solid(-3.55, -3.15, y, y + 0.46, 4.5, 5.6);
  decal(ctx, noticeTex(), 1.5, 1.1, -0.5, y + 1.65, 1.595, 0, 1);
  decal(ctx, postersTex('КУРИТЬ ЗАПРЕЩЕНО'), 0.42, 0.58, 1.2, y + 1.55, 1.595, 0, 1);
  cylinder(ctx.group, COL.brickRed, 0.08, 0.08, 0.45, 1.5, y + 0.95, 1.7, 8);   // fire extinguisher
  put(ctx.group, COL.steel, 0.12, 0.04, 0.12, 1.5, y + 1.2, 1.64);
  slab(ctx.group, COL.steel, -0.7, 0.7, y, y + 0.015, 4.9, 5.55);               // the door mat
  for (const [x, z] of [[-1.5, 3.6], [0.5, 3.6], [-1.5, 5.0]]) ceilingLamp(ctx, x, z, C1);

  // ---- corridor ----
  slab(ctx.group, COL.plank, -3.65, -3.25, y + 0.4, y + 0.45, -1.7, -0.5);       // a long bench
  for (const z of [-1.65, -0.55]) slab(ctx.group, COL.plankDark, -3.6, -3.3, y, y + 0.4, z, z + 0.08);
  ctx.solid(-3.65, -3.25, y, y + 0.46, -1.7, -0.5);
  cylinder(ctx.group, COL.rust, 0.14, 0.11, 0.3, -3.3, y + 0.15, -5.2, 8);        // a mop bucket and the mop
  cylinder(ctx.group, COL.plank, 0.015, 0.015, 1.3, -3.2, y + 0.65, -5.4, 4).rotation.z = 0.12;
  ctx.solid(-3.5, -3.1, y, y + 0.3, -5.4, -5.0);
  for (const z of [-1.5, -4.0]) ceilingLamp(ctx, -2.8, z, C1);
  decal(ctx, postersTex('ТЕХНИКА БЕЗОПАСНОСТИ'), 0.42, 0.58, -3.66, y + 1.6, -3.4, 1, 0);

  // ---- accounts office (x -1.84..3.7, z -0.84..1.44) ----
  desk(ctx, 3.25, 0.55, y, 0.7, 1.5);
  chair(ctx, 2.6, 0.55, y, Math.PI / 2);
  desk(ctx, 0.6, 1.12, y, 1.5, 0.6);
  chair(ctx, 0.6, 0.68, y, 0);
  thing(ctx, 0.5, y + 0.76, 1.1, 0.32, 0.12, 0.3, COL.steel);                    // a typewriter
  thing(ctx, 3.25, y + 0.76, 0.2, 0.3, 0.1, 0.25, COL.steel);                     // a telephone
  cabinet(ctx, 0.8, -0.62, y, 0.8, 0.4, 1.7, [0, 1]);
  cabinet(ctx, 1.65, -0.62, y, 0.8, 0.4, 1.7, [0, 1], { drawers: 3 });
  safe(ctx, 3.3, -0.54, y, [0, 1]);
  ceilingLamp(ctx, 0.9, 0.3, C1);
  ctx.loot.push([0.55, y + 0.76, 1.1, 0.4], [0.8, y + 1.7, -0.62, 1.2]);

  // ---- canteen / social room (z -3.44..-0.96) ----
  table(ctx, 1.4, -2.55, y, 1.7, 0.7, { top: COL.plankMid });
  for (const [x, z] of [[0.9, -3.15], [1.9, -3.15], [0.2, -2.55], [2.6, -2.55]]) stool(ctx, x, z, y);
  cylinder(ctx.group, COL.alu, 0.15, 0.15, 0.4, 1.2, y + 0.95, -2.55, 10);        // samovar on the table: body, neck, tap
  cylinder(ctx.group, COL.alu, 0.08, 0.14, 0.12, 1.2, y + 1.21, -2.55, 10);
  put(ctx.group, COL.yellow, 0.12, 0.04, 0.04, 1.34, y + 0.88, -2.55);
  thing(ctx, 1.75, y + 0.75, -2.7, 0.12, 0.1, 0.12, COL.cream);                  // two glasses
  thing(ctx, 1.62, y + 0.75, -2.45, 0.1, 0.1, 0.1, COL.cream);
  cabinet(ctx, -0.9, -1.2, y, 1.2, 0.45, 1.8, [0, -1], { color: COL.plank, drawers: 2 });   // the crockery cabinet
  slab(ctx.group, COL.plankMid, 1.5, 3.0, y + 0.85, y + 0.9, -1.42, -0.99);          // a counter with a hot plate and the electric kettle
  slab(ctx.group, COL.plankDark, 1.5, 3.0, y, y + 0.85, -1.4, -1.01);
  ctx.solid(1.5, 3.0, y, y + 0.9, -1.42, -0.99);
  cylinder(ctx.group, COL.steel, 0.12, 0.12, 0.03, 1.9, y + 0.92, -1.2, 10);
  cylinder(ctx.group, COL.alu, 0.09, 0.11, 0.22, 2.5, y + 1.01, -1.2, 8);
  put(ctx.group, COL.steel, 0.18, 0.03, 0.03, 2.62, y + 1.08, -1.2);
  decal(ctx, calendarTex(), 0.3, 0.4, 0.6, y + 1.55, -3.405, 0, 1);
    ceilingLamp(ctx, 1.4, -2.55, C1);
  ctx.loot.push([2.3, y + 0.9, -1.2, 0.9], [-0.9, y + 1.8, -1.2, 0.3]);

  // ---- toilet (z -5.7..-3.56): two cubicles by the south wall, a sink and a cracked mirror ----
  const wall = mat(COL.guardGreen);
  for (const x of [1.0, 2.35]) slab(ctx.group, wall, x - 0.02, x + 0.02, y + 0.2, y + 1.8, -5.7, -4.35);
  for (const x of [1.0, 2.35]) ctx.solid(x - 0.03, x + 0.03, y + 0.2, y + 1.8, -5.7, -4.35);
  slab(ctx.group, wall, 2.35, 3.7, y + 0.2, y + 1.8, -4.37, -4.33);                 // the second cubicle's door, shut
  ctx.solid(2.35, 3.7, y + 0.2, y + 1.8, -4.38, -4.32);
  const leaf = new THREE.Group();                                                    // the first one hangs ajar
  leaf.position.set(1.04, y, -4.35);
  leaf.rotation.y = 1.0;
  slab(leaf, wall, 0, 1.28, 0.2, 1.8, -0.02, 0.02);
  ctx.group.add(leaf);
  for (const x of [1.7, 3.0]) {
    put(ctx.group, COL.cream, 0.4, 0.38, 0.5, x, y + 0.19, -5.4);                    // the bowl
    put(ctx.group, COL.cream, 0.36, 0.3, 0.16, x, y + 1.5, -5.62);                   // the cistern, high on the wall
    put(ctx.group, COL.steel, 0.02, 1.0, 0.02, x, y + 1.0, -5.6);
    ctx.solid(x - 0.22, x + 0.22, y, y + 0.4, -5.65, -5.15);
  }
  put(ctx.group, COL.cream, 0.5, 0.14, 0.38, -0.6, y + 0.85, -3.77);                // the sink
  put(ctx.group, COL.cream, 0.1, 0.8, 0.1, -0.6, y + 0.4, -3.7);
  cylinder(ctx.group, COL.alu, 0.015, 0.015, 0.14, -0.6, y + 1.0, -3.65, 5);
  ctx.solid(-0.9, -0.3, y, y + 0.95, -3.95, -3.56);
  decal(ctx, mirrorTex(), 0.5, 0.7, -0.6, y + 1.55, -3.595, 0, -1);
  ceilingLamp(ctx, 0.9, -4.6, C1);
}

export function buildUpperRooms(ctx) {
  const y = F2;
  for (const z of DOORS.upper.map((d) => d.z)) ajarDoor(ctx, z, F2, 1.0);

  // ---- waiting hall: a sofa and a low table, a little archive, a clock ----
  sofa(ctx, -3.25, 3.6, y, 1.9, [1, 0]);
  put(ctx.group, COL.plankDark, 0.9, 0.04, 0.5, -1.9, y + 0.4, 3.6);              // the low table
  for (const dx of [-1, 1]) for (const dz of [-1, 1]) put(ctx.group, COL.plankDark, 0.05, 0.38, 0.05, -1.9 + dx * 0.4, y + 0.19, 3.6 + dz * 0.2);
  ctx.solid(-2.35, -1.45, y, y + 0.42, 3.35, 3.85);
  thing(ctx, -1.9, y + 0.42, 3.6, 0.22, 0.04, 0.3, COL.paper);                    // a newspaper
  thing(ctx, -1.7, y + 0.42, 3.75, 0.12, 0.05, 0.12, COL.concreteDark);             // an ashtray
  shelves(ctx, 1.3, 5.45, y, 1.2, 0.4, 1.9, [0, -1], 2);                           // the archive
  cylinder(ctx.group, COL.rust, 0.2, 0.15, 0.35, -0.6, y + 0.175, 5.2, 8);        // a pot with a half-dead plant
  for (const [dx, dz, h] of [[0, 0, 0.9], [0.1, 0.05, 0.6], [-0.08, -0.06, 0.7]]) put(ctx.group, 0x3d5a3a, 0.05, h, 0.05, -0.6 + dx, y + 0.35 + h / 2, 5.2 + dz);
  ctx.solid(-0.85, -0.35, y, y + 0.4, 4.95, 5.45);
  const clock = cylinder(ctx.group, COL.cream, 0.2, 0.2, 0.04, -0.5, y + 2.1, 1.605, 12);
  clock.rotation.x = Math.PI / 2;
  put(ctx.group, COL.steel, 0.015, 0.14, 0.01, -0.5, y + 2.14, 1.63); put(ctx.group, COL.steel, 0.1, 0.015, 0.01, -0.45, y + 2.1, 1.63);
  for (const [x, z] of [[-1.5, 3.6], [-1.5, 5.0]]) ceilingLamp(ctx, x, z, C2);
  ctx.loot.push([-1.9, y + 0.44, 3.6, 0.5]);

  // ---- corridor ----
  for (const z of [-1.5, -4.0]) ceilingLamp(ctx, -2.8, z, C2);
  slab(ctx.group, COL.plankDark, -3.7, -3.64, y + 1.0, y + 1.9, -3.2, -2.2);        // a board with a fire plan
  decal(ctx, postersTex('ПЛАН ЭВАКУАЦИИ'), 0.5, 0.65, -3.61, y + 1.45, -2.7, 1, 0);

  // ---- manager's office (z -2.16..1.44) ----
  slab(ctx.group, 0x4a2f27, 0.4, 1.8, y, y + 0.012, -1.0, 0.3);                    // a faded rug
  desk(ctx, 2.45, -0.5, y, 0.95, 1.8, { color: COL.plankDark, top: COL.plankMid });
  put(ctx.group, COL.guardGreen, 0.04, 0.3, 0.5, 2.1, y + 0.9, -0.5);              // a desk blotter and a lamp
  thing(ctx, 2.7, y + 0.77, 0.2, 0.3, 0.1, 0.25, COL.steel);                       // telephone
  thing(ctx, 2.6, y + 0.77, -1.0, 0.5, 0.03, 0.35, COL.paper);                     // papers
  chair(ctx, 3.3, -0.5, y, -Math.PI / 2, COL.sofa);                                // the manager's chair
  chair(ctx, 1.5, 0.0, y, Math.PI / 2);
  chair(ctx, 1.5, -0.95, y, Math.PI / 2);
  cabinet(ctx, -0.4, -1.92, y, 1.5, 0.4, 1.9, [0, 1], { color: COL.plank, drawers: 3 });   // a bookcase
  cabinet(ctx, 1.1, -1.92, y, 0.8, 0.4, 1.9, [0, 1]);
  decal(ctx, mapTex(), 1.5, 0.9, 1.2, y + 1.7, 1.405, 0, -1);                         // a map of the railway
  slab(ctx.group, COL.cream, -0.85, -0.3, y + 1.3, y + 2.05, 1.408, 1.413);          // the pale rectangle where a picture used to hang
  ceilingLamp(ctx, 1.2, -0.4, C2);
  ctx.loot.push([2.45, y + 0.77, 0.0, 0.8], [2.6, y + 0.77, -1.0, 0.2], [1.1, y + 1.9, -1.92, 1.5]);

  // ---- meeting room (z -5.7..-2.28) ----
  table(ctx, 1.9, -4.0, y, 3.2, 1.0, { top: COL.plankMid });
  for (const x of [0.6, 1.5, 2.4, 3.2]) { chair(ctx, x, -3.3, y, Math.PI, COL.plankMid, false); chair(ctx, x, -4.7, y, 0, COL.plankMid, false); }
  chair(ctx, 0.0, -4.0, y, Math.PI / 2, COL.plankMid, false);
  thing(ctx, 1.4, y + 0.75, -4.0, 0.2, 0.28, 0.2, COL.alu);                          // a carafe
  thing(ctx, 2.6, y + 0.75, -3.8, 0.4, 0.03, 0.3, COL.paper);
  decal(ctx, chalkTex(), 2.0, 1.0, 1.4, y + 1.55, -2.325, 0, -1);                    // the blackboard
  ceilingLamp(ctx, 1.9, -4.0, C2);
  ctx.loot.push([1.9, y + 0.75, -4.0, 0.2]);
}

