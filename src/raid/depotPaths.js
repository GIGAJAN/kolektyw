// Trodden bare-earth paths on the open ground (the one from the guards' hut to the tracks):
// a ragged ribbon of packed dirt laid flat on the grass, wider where it's been walked most,
// with the grass tufts and mud of a path that is never dry. Flush with the ground (a few
// millimetres up, with a polygon offset so nothing flickers), so nothing can be tripped on.
import * as THREE from 'three';
import { rng } from './depotTextures.js';

const EARTH = [0x5b5443, 0x4a3f2e, 0x5b5443, 0x4a3f2e];     // trodden earth, with darker, damper stretches
const EDGE = 0x434934;                                      // where it fades into the grass

/** paths: arrays of [x, z] points; width: m. Returns one mesh (userData.groundOnly: takes shadows only). */
export function createWornPaths(paths, { width = 1.1, seed = 8 } = {}) {
  const r = rng(seed);
  const pos = [], col = [], idx = [];
  const c = new THREE.Color();
  const push = (x, z, hex) => { pos.push(x, 0.006, z); c.set(hex); col.push(c.r, c.g, c.b); };
  for (const path of paths) {
    // resample every ~0.7 m so the edge can be ragged
    const pts = [];
    for (let i = 0; i < path.length - 1; i++) {
      const [ax, az] = path[i], [bx, bz] = path[i + 1];
      const n = Math.max(1, Math.ceil(Math.hypot(bx - ax, bz - az) / 0.7));
      for (let k = 0; k < n; k++) pts.push([ax + (bx - ax) * k / n, az + (bz - az) * k / n]);
    }
    pts.push(path[path.length - 1]);
    const base = pos.length / 3;
    pts.forEach(([x, z], i) => {
      const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)];
      const len = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
      const nx = -(b[1] - a[1]) / len, nz = (b[0] - a[0]) / len;       // across the path
      const taper = Math.min(1, i / 2, (pts.length - 1 - i) / 2);      // narrows to nothing at both ends
      const wob = 1 + (r() - 0.5) * 0.45;
      const hw = width * 0.5 * wob * (0.35 + 0.65 * taper);
      const mid = EARTH[Math.floor(r() * EARTH.length)];
      push(x - nx * hw * 1.25, z - nz * hw * 1.25, EDGE);
      push(x - nx * hw * 0.7, z - nz * hw * 0.7, mid);
      push(x + (r() - 0.5) * 0.1, z + (r() - 0.5) * 0.1, EARTH[Math.floor(r() * EARTH.length)]);
      push(x + nx * hw * 0.7, z + nz * hw * 0.7, mid);
      push(x + nx * hw * 1.25, z + nz * hw * 1.25, EDGE);
    });
    for (let i = 0; i < pts.length - 1; i++) {
      for (let k = 0; k < 4; k++) {
        const a = base + i * 5 + k, b = a + 1, d = a + 5, e = d + 1;
        idx.push(a, b, d, b, e, d);
      }
    }
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  geo.setIndex(idx);
  geo.computeVertexNormals();
  const mat = new THREE.MeshLambertMaterial({ vertexColors: true, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  const mesh = new THREE.Mesh(geo, mat);
  mesh.userData.groundOnly = true;
  return mesh;
}
