// Furniture bricks for the depot office (depotOfficeRooms.js): desks, chairs, cabinets, a sofa...
// Every piece is a few boxes in flat moodboard colours. Pieces you bump into add a box to
// ctx.solid (world y = floor + height). `y0` is always the floor the piece stands on.
import * as THREE from 'three';
import { COL, mat, slab, put, cylinder, canvasTex } from './depotOfficeParts.js';

const rect = (ctx, x, z, sx, sz, y0, y1) => ctx.solid(x - sx / 2, x + sx / 2, y0, y1, z - sz / 2, z + sz / 2);

/** A wall decal (poster, board, map): a textured plane on a wall, its front towards (nx, nz). */
export function decal(ctx, tex, w, h, x, y, z, nx, nz) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshLambertMaterial({ map: tex }));
  m.position.set(x, y, z);
  m.rotation.y = Math.atan2(nx, nz);
  ctx.group.add(m);
  return m;
}

/** A desk of two pedestals and a top. sx, sz: footprint (the long side has the pedestals). */
export function desk(ctx, x, z, y0, sx, sz, { color = COL.plankMid, top = COL.plankDark, h = 0.75 } = {}) {
  const alongX = sx >= sz;
  put(ctx.group, top, sx, 0.04, sz, x, y0 + h - 0.02, z);
  const ped = alongX ? [[-(sx / 2 - 0.2), 0], [sx / 2 - 0.2, 0]] : [[0, -(sz / 2 - 0.2)], [0, sz / 2 - 0.2]];
  for (const [dx, dz] of ped) {
    put(ctx.group, color, alongX ? 0.4 : sx - 0.06, h - 0.04, alongX ? sz - 0.06 : 0.4, x + dx, y0 + (h - 0.04) / 2, z + dz);
    put(ctx.group, COL.steel, alongX ? 0.3 : 0.02, 0.03, alongX ? 0.02 : 0.3, x + dx + (alongX ? 0 : 0), y0 + h * 0.7, z + dz);   // drawer pull
  }
  put(ctx.group, color, alongX ? sx - 0.8 : 0.03, 0.4, alongX ? 0.03 : sz - 0.8, x, y0 + h - 0.26, z);   // modesty panel
  rect(ctx, x, z, sx, sz, y0, y0 + h);
}

/** A wooden chair; facing = the way the sitter looks (radians, 0 = +z). */
export function chair(ctx, x, z, y0, facing = 0, color = COL.plankMid, solid = true) {
  const g = new THREE.Group();
  g.position.set(x, y0, z);
  g.rotation.y = facing;
  put(g, color, 0.42, 0.04, 0.42, 0, 0.45, 0);
  put(g, COL.plankDark, 0.4, 0.4, 0.04, 0, 0.67, -0.19);
  for (const dx of [-0.17, 0.17]) for (const dz of [-0.17, 0.17]) put(g, COL.steel, 0.03, 0.43, 0.03, dx, 0.215, dz);
  ctx.group.add(g);
  if (solid) rect(ctx, x, z, 0.4, 0.4, y0, y0 + 0.47);   // (chairs tucked under a table don't block)
}

/** A round stool (taburetka). */
export function stool(ctx, x, z, y0) {
  cylinder(ctx.group, COL.plank, 0.18, 0.18, 0.04, x, y0 + 0.45, z, 8);
  for (const a of [0, 2.1, 4.2]) cylinder(ctx.group, COL.steel, 0.015, 0.015, 0.43, x + Math.cos(a) * 0.12, y0 + 0.215, z + Math.sin(a) * 0.12, 4);
  rect(ctx, x, z, 0.36, 0.36, y0, y0 + 0.47);
}

/** A table on four legs. */
export function table(ctx, x, z, y0, sx, sz, { top = COL.plank, h = 0.75 } = {}) {
  put(ctx.group, top, sx, 0.05, sz, x, y0 + h - 0.025, z);
  for (const dx of [-1, 1]) for (const dz of [-1, 1]) put(ctx.group, COL.plankDark, 0.06, h - 0.05, 0.06, x + dx * (sx / 2 - 0.08), y0 + (h - 0.05) / 2, z + dz * (sz / 2 - 0.08));
  rect(ctx, x, z, sx, sz, y0, y0 + h);
}

/** A tall steel cabinet (guard-green) with drawer lines on its front. front = [nx, nz], a unit axis. */
export function cabinet(ctx, x, z, y0, w, d, h, front, { color = COL.guardGreen, drawers = 4, hide = false } = {}) {
  const alongX = front[1] !== 0;     // the front faces z, so the width runs along x
  put(ctx.group, color, alongX ? w : d, h, alongX ? d : w, x, y0 + h / 2, z);
  for (let i = 0; i < drawers; i++) {
    const y = y0 + h * (i + 0.5) / drawers;
    const fx = x + front[0] * (d / 2 + 0.005), fz = z + front[1] * (d / 2 + 0.005);
    put(ctx.group, COL.steel, alongX ? w * 0.9 : 0.01, 0.015, alongX ? 0.01 : w * 0.9, fx, y + h / drawers / 2 - 0.02, fz);
    put(ctx.group, COL.yellow, alongX ? 0.12 : 0.02, 0.025, alongX ? 0.02 : 0.12, fx + front[0] * 0.01, y, fz + front[1] * 0.01);
  }
  rect(ctx, x, z, alongX ? w : d, alongX ? d : w, y0, y0 + h);
  if (hide) {   // a wardrobe you can get into (hiding.js): the aim box is the front slab; the spot is turned into the world in place()
    const m = new THREE.Mesh(new THREE.BoxGeometry(alongX ? w * 0.9 : 0.2, h * 0.95, alongX ? 0.2 : w * 0.9), new THREE.MeshBasicMaterial({ visible: false }));
    m.position.set(x + front[0] * (d / 2 - 0.05), y0 + h / 2, z + front[1] * (d / 2 - 0.05));
    m.userData.noMerge = true;
    ctx.group.add(m);
    ctx.hides.push({ hit: m, front, inside: [x, y0 + 1.5, z], out: [x + front[0] * (d / 2 + 0.65), y0, z + front[1] * (d / 2 + 0.65)] });
  }
}

/** A safe: dark steel box, a brass dial, a handle. */
export function safe(ctx, x, z, y0, front) {
  put(ctx.group, COL.steel, 0.6, 0.85, 0.6, x, y0 + 0.425, z);
  put(ctx.group, COL.relay, front[0] ? 0.02 : 0.5, 0.75, front[1] ? 0.02 : 0.5, x + front[0] * 0.305, y0 + 0.45, z + front[1] * 0.305);   // the door
  const dial = cylinder(ctx.group, COL.yellow, 0.07, 0.07, 0.03, x + front[0] * 0.31, y0 + 0.55, z + front[1] * 0.31, 8);
  dial.rotation.x = front[1] ? Math.PI / 2 : 0; dial.rotation.z = front[0] ? Math.PI / 2 : 0;
  put(ctx.group, COL.yellow, front[0] ? 0.05 : 0.18, 0.04, front[1] ? 0.05 : 0.18, x + front[0] * 0.32, y0 + 0.3, z + front[1] * 0.32);
  rect(ctx, x, z, 0.6, 0.6, y0, y0 + 0.85);
}

/** Open steel shelves with box files and old binders. front = unit axis the shelves open towards. */
export function shelves(ctx, x, z, y0, w, d, h, front, seed = 1) {
  const alongX = front[1] !== 0;
  const sx = alongX ? w : d, sz = alongX ? d : w;
  for (const [dx, dz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) put(ctx.group, COL.steel, 0.04, h, 0.04, x + dx * (sx / 2 - 0.02), y0 + h / 2, z + dz * (sz / 2 - 0.02));
  const files = [COL.cream, COL.guardGreen, COL.paper, COL.plankDark, COL.relay];
  const n = 5;
  for (let i = 0; i <= n; i++) {
    const y = y0 + 0.08 + (i * (h - 0.1)) / n;
    put(ctx.group, COL.steel, sx, 0.03, sz, x, y, z);
    if (i === n) break;
    let k = seed * 7 + i * 3;
    const len = alongX ? sx : sz;
    for (let u = -len / 2 + 0.12; u < len / 2 - 0.12; u += 0.14 + ((k++ * 37) % 5) * 0.03) {
      const fh = 0.22 + ((k * 13) % 4) * 0.02;
      put(ctx.group, files[(k * 5) % files.length], alongX ? 0.1 : d * 0.8, fh, alongX ? d * 0.8 : 0.1, alongX ? x + u : x, y + 0.015 + fh / 2, alongX ? z : z + u);
    }
  }
  rect(ctx, x, z, sx, sz, y0, y0 + h);
}

/** A worn sofa (kanapa) along a wall, front = unit axis it faces. */
export function sofa(ctx, x, z, y0, len, front) {
  const g = new THREE.Group();
  g.position.set(x, y0, z);
  g.rotation.y = Math.atan2(front[0], front[1]);
  put(g, COL.sofa, len, 0.42, 0.85, 0, 0.21 + 0.07, 0);               // the seat block
  put(g, COL.sofaWorn, len - 0.5, 0.06, 0.55, 0, 0.5, 0.12);          // sat-flat cushions
  put(g, COL.sofa, len, 0.5, 0.2, 0, 0.7, -0.33);                      // back
  for (const s of [-1, 1]) put(g, COL.sofa, 0.2, 0.3, 0.85, s * (len / 2 - 0.1), 0.58, 0);   // arms
  put(g, COL.plankDark, len - 0.1, 0.07, 0.75, 0, 0.035, 0);           // plinth
  ctx.group.add(g);
  const alongZ = front[0] !== 0;
  rect(ctx, x, z, alongZ ? 0.85 : len, alongZ ? len : 0.85, y0, y0 + 0.8);
}

/** A little flat plate of something on a surface, so a desk does not look empty. */
export function thing(ctx, x, y, z, w, h, d, color) {
  return put(ctx.group, color, w, h, d, x, y + h / 2, z);
}

/** A faded poster canvas. */
export function posterTex(w, h, draw) {
  return canvasTex(w, h, (g, W, H) => { g.fillStyle = '#a8a497'; g.fillRect(0, 0, W, H); draw(g, W, H); });
}

/** A dead ceiling lamp: a cream shade on a cord (the office has no power). */
export function ceilingLamp(ctx, x, z, ceilY) {
  put(ctx.group, COL.steel, 0.02, 0.2, 0.02, x, ceilY - 0.1, z);
  cylinder(ctx.group, COL.cream, 0.2, 0.28, 0.16, x, ceilY - 0.28, z, 8);
}

export { mat, slab };
