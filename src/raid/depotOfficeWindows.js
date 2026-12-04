// The office's windows: where they are (WINDOWS, used for the holes in the walls) and how one
// is built: a dirty cream wooden frame with a mullion and a transom, panes (some gone, some
// darker with dirt), a concrete sill and lintel, and a few boarded over with planks.
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { COL, mat, slab, put } from './depotOfficeParts.js';

const F1 = O.F1, F2 = O.F1 + O.STOREY + O.SLAB;
const HX = O.W / 2, HZ = O.D / 2;

// wall: N (entrance, +z) / S / E (+x, the ladder side) / W. a: centre along the wall (x on N/S, z on E/W).
// floor: 1 ground, 2 upper. sill: height above that floor. broken/boarded decided by seed unless given.
export const WINDOWS = [
  // ground floor
  { wall: 'N', a: -2.8, w: 1.2, h: 1.3, sill: 0.9, floor: 1 }, { wall: 'N', a: 2.8, w: 1.2, h: 1.3, sill: 0.9, floor: 1 },
  { wall: 'W', a: 4.9, w: 1.2, h: 1.3, sill: 0.9, floor: 1 }, { wall: 'W', a: 1.2, w: 1.2, h: 1.3, sill: 0.9, floor: 1, boarded: true },
  { wall: 'W', a: -1.6, w: 1.2, h: 1.3, sill: 0.9, floor: 1 }, { wall: 'W', a: -4.4, w: 1.2, h: 1.3, sill: 0.9, floor: 1 },
  { wall: 'E', a: 5.0, w: 1.2, h: 1.3, sill: 0.9, floor: 1 }, { wall: 'E', a: 1.5, w: 1.2, h: 1.3, sill: 0.9, floor: 1 },
  { wall: 'E', a: -1.7, w: 1.2, h: 1.3, sill: 0.9, floor: 1 }, { wall: 'E', a: -4.6, w: 0.5, h: 0.6, sill: 1.7, floor: 1 },   // toilet: small and high
  { wall: 'S', a: -3.1, w: 1.2, h: 1.3, sill: 0.9, floor: 1 }, { wall: 'S', a: 1.95, w: 0.7, h: 0.6, sill: 1.7, floor: 1 },
  // upper floor
  { wall: 'N', a: -2.8, w: 1.2, h: 1.3, sill: 0.9, floor: 2 }, { wall: 'N', a: 0, w: 1.2, h: 1.3, sill: 0.9, floor: 2, boarded: true },
  { wall: 'N', a: 2.8, w: 1.2, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'W', a: 4.9, w: 1.2, h: 1.3, sill: 0.9, floor: 2 }, { wall: 'W', a: 1.2, w: 1.2, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'W', a: -1.6, w: 1.2, h: 1.3, sill: 0.9, floor: 2 }, { wall: 'W', a: -4.4, w: 1.2, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'E', a: 5.0, w: 1.2, h: 1.3, sill: 0.9, floor: 2 }, { wall: 'E', a: 1.8, w: 1.2, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'E', a: -0.2, w: 1.2, h: 1.3, sill: 0.9, floor: 2 }, { wall: 'E', a: -2.7, w: 1.0, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'E', a: -5.4, w: 1.0, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'S', a: -3.1, w: 1.2, h: 1.3, sill: 0.9, floor: 2 }, { wall: 'S', a: 0.3, w: 1.2, h: 1.3, sill: 0.9, floor: 2 },
  { wall: 'S', a: 2.9, w: 1.2, h: 1.3, sill: 0.9, floor: 2 },
];

const floorY = (f) => (f === 1 ? F1 : F2);
/** The hole a window leaves in its wall: { a0, a1, y0, y1 } along the wall. */
export const holeOf = (win) => ({ a0: win.a - win.w / 2, a1: win.a + win.w / 2, y0: floorY(win.floor) + win.sill, y1: floorY(win.floor) + win.sill + win.h });
export const windowsOn = (wall) => WINDOWS.filter((w) => w.wall === wall);

// How each wall turns the window's local frame (x across, z out of the wall).
const PLACE = {
  N: (a) => ({ x: a, z: HZ, rot: 0 }), S: (a) => ({ x: a, z: -HZ, rot: Math.PI }),
  E: (a) => ({ x: HX, z: a, rot: Math.PI / 2 }), W: (a) => ({ x: -HX, z: a, rot: -Math.PI / 2 }),
};

/** The opening of one pane as a local Box3 through the whole wall thickness (for glass.js; the office's frame turns it into the world). */
export function paneBox(p) {
  const { win } = p, a = win.a, T = O.T;
  const y0 = floorY(win.floor) + win.sill + p.v0, y1 = floorY(win.floor) + win.sill + p.v1;
  // u runs along the window's local x: +x on N, -x on S, -z on E, +z on W (the same turns as PLACE)
  const along = (sign) => (sign > 0 ? [a + p.u0, a + p.u1] : [a - p.u1, a - p.u0]);
  let x0, x1, z0, z1;
  if (win.wall === 'N') { [x0, x1] = along(1); z0 = HZ - T; z1 = HZ; }
  else if (win.wall === 'S') { [x0, x1] = along(-1); z0 = -HZ; z1 = -HZ + T; }
  else if (win.wall === 'E') { [z0, z1] = along(-1); x0 = HX - T; x1 = HX; }
  else { [z0, z1] = along(1); x0 = -HX; x1 = -HX + T; }
  return new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1));
}

let glass = null, dirty = null;
export function buildWindow(ctx, win, r) {
  glass ??= new THREE.MeshLambertMaterial({ color: COL.glass, transparent: true, opacity: 0.55, side: THREE.DoubleSide });
  dirty ??= new THREE.MeshLambertMaterial({ color: 0x2a3236, transparent: true, opacity: 0.85, side: THREE.DoubleSide });
  const g = new THREE.Group();
  const { w, h } = win;
  const boarded = win.boarded ?? false;
  const frame = COL.cream, fw = 0.06;
  // frame: four sides, a mullion and a transom, sunk 0.12 into the opening
  slab(g, frame, -w / 2, w / 2, 0, fw, -0.12, -0.02);
  slab(g, frame, -w / 2, w / 2, h - fw, h, -0.12, -0.02);
  slab(g, frame, -w / 2, -w / 2 + fw, 0, h, -0.12, -0.02);
  slab(g, frame, w / 2 - fw, w / 2, 0, h, -0.12, -0.02);
  const small = h < 0.8;
  if (!small) {
    slab(g, frame, -0.025, 0.025, 0, h, -0.1, -0.04);
    slab(g, frame, -w / 2, w / 2, h * 0.68 - 0.02, h * 0.68 + 0.02, -0.1, -0.04);
  }
  // panes
  const cols = small ? 1 : 2, rows = small ? 1 : 2;
  for (let i = 0; i < cols; i++) {
    for (let j = 0; j < rows; j++) {
      const roll = r();
      const y0 = rows === 1 ? 0 : j === 0 ? 0 : h * 0.68, y1 = rows === 1 ? h : j === 0 ? h * 0.68 : h;
      const x0 = -w / 2 + (w * i) / cols, x1 = -w / 2 + (w * (i + 1)) / cols;
      const gone = !boarded && roll < 0.22;                        // a pane gone: a hole for light, sight and sound (glass.js)
      // where the opening is, in the window's own frame (u along the wall, v up): see depotOffice.js place()
      if (!boarded) ctx.panes?.push({ win, u0: x0 + 0.03, u1: x1 - 0.03, v0: y0 + 0.03, v1: y1 - 0.03, gone });
      if (gone) continue;
      const pane = new THREE.Mesh(new THREE.PlaneGeometry(x1 - x0 - 0.06, y1 - y0 - 0.06), roll < 0.5 ? dirty : glass);
      pane.position.set((x0 + x1) / 2, (y0 + y1) / 2, -0.07);
      g.add(pane);
    }
  }
  if (boarded) {
    for (let k = 0; k < 3; k++) {
      const p = put(g, k === 1 ? COL.plankDark : COL.plank, w + 0.3, 0.2, 0.04, 0, h * (0.2 + k * 0.3), 0.03);
      p.rotation.z = (r() - 0.5) * 0.3;
    }
  }
  // concrete sill and lintel
  slab(g, COL.concreteDark, -w / 2 - 0.1, w / 2 + 0.1, -0.07, 0, -0.1, 0.14);
  slab(g, COL.concreteDark, -w / 2 - 0.1, w / 2 + 0.1, h, h + 0.12, -0.02, 0.06);
  const at = PLACE[win.wall](win.a);
  g.position.set(at.x, floorY(win.floor) + win.sill, at.z);
  g.rotation.y = at.rot;
  ctx.group.add(g);
}
