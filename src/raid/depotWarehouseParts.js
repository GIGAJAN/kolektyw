// Shared bits of the goods shed and its south annex (depotWarehouse.js, depotWarehouseAnnex.js):
// colours, tiny mesh helpers, the face frames and the windows.
import * as THREE from 'three';

export const COL = {
  frame: 0x1e1d1b, glass: 0x3a4448, plank: 0x4a3f2e, plankDark: 0x332c24,
  stone: 0x5f5d56, iron: 0x2b2d27, rust: 0x5a3a26, brick: 0x8a4a35, brickDark: 0x6e3a2a,
};
export const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
// Position a mesh and hand it back (Object3D.position can't be assigned, only set).
export const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
export const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);


// Which way each face looks, and how a point (u metres along it, seen from outside, left
// to right; y up) maps to the segment's local frame. DX, DZ are the half sizes.
export function makeFaces(DX, DZ) {
  return {
    west: { rot: -Math.PI / 2, at: (u, y, off) => new THREE.Vector3(-DX - off, y, -DZ + u), len: DZ * 2 },
    east: { rot: Math.PI / 2, at: (u, y, off) => new THREE.Vector3(DX + off, y, DZ - u), len: DZ * 2 },
    north: { rot: 0, at: (u, y, off) => new THREE.Vector3(-DX + u, y, DZ + off), len: DX * 2 },
    south: { rot: Math.PI, at: (u, y, off) => new THREE.Vector3(DX - u, y, -DZ - off), len: DX * 2 },
  };
}

// The loading platform along the track side (local frame of the old shed).
export const PL = { x0: -7.6, x1: -5, z0: -5, z1: 5, h: 1.1 };
export const FLOOR = 1.1;       // the shed's floor, level with the platform and the dock

// A window: dark iron frame, a grid of small panes, some of them gone, a shard or two
// still stuck in the corner; or boarded over with planks. Built facing +z, origin at the
// bottom centre of the opening.
export function buildWindow(w, h, rise, r, glassMat, { boarded = false } = {}) {
  const g = new THREE.Group();
  const frame = lambert(COL.frame);
  const cols = 3, rows = 4;
  g.add(at(box(w, 0.06, 0.06, frame), 0, 0.03, 0));
  g.add(at(box(w, 0.06, 0.06, frame), 0, h, 0));
  for (let i = 0; i <= cols; i++) {
    const x = -w / 2 + (w * i) / cols;
    g.add(at(box(0.045, h + rise * 0.8, 0.05, frame), x, (h + rise * 0.8) / 2, 0));
  }
  for (let j = 1; j < rows; j++) {
    g.add(at(box(w, 0.035, 0.04, frame), 0, (h * j) / rows, 0));
  }
  if (boarded) {
    for (let k = 0; k < 3; k++) {
      const p = box(w + 0.3, 0.18, 0.04, COL.plank);
      p.position.set(0, h * (0.25 + k * 0.28), 0.05);
      p.rotation.z = (r() - 0.5) * 0.25;
      g.add(p);
    }
    return g;
  }
  const pw = w / cols - 0.05, ph = h / rows - 0.04;
  const pane = new THREE.PlaneGeometry(pw, ph);
  const shard = new THREE.ShapeGeometry(new THREE.Shape([
    new THREE.Vector2(0, 0), new THREE.Vector2(pw * 0.7, 0), new THREE.Vector2(0, ph * 0.6),
  ]));
  for (let i = 0; i < cols; i++) {
    for (let j = 0; j < rows; j++) {
      const x = -w / 2 + (w * (i + 0.5)) / cols, y = (h * (j + 0.5)) / rows;
      const roll = r();
      if (roll < 0.3) {
        // gone; sometimes a jagged piece is left in the corner
        if (roll < 0.12) {
          const s = new THREE.Mesh(shard, glassMat);
          s.position.set(x - pw / 2, y - ph / 2, -0.01);
          g.add(s);
        }
        continue;
      }
      const m = new THREE.Mesh(pane, glassMat);
      m.position.set(x, y, -0.015);
      g.add(m);
    }
  }
  return g;
}

