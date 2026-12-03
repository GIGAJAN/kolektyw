// The goods yard's paving, the plaza the slab road runs into: big grey concrete slabs (3 x 6 m, the road's slabs laid as hard
// standing), worn and sunk, with weeds and moss in every joint, oil stains, slabs missing
// where bare, trodden earth shows through: along the paths people and lorries took, round
// the platform steps, by the gate. Painted once into one big texture, a few pixels a metre,
// so nothing repeats.
import * as THREE from 'three';
import { rng, toTexture } from './depotTextures.js';
import { SURFACE } from './depotRoad.js';

const PX = 8;            // pixels per metre
const SLAB_W = 3, SLAB_L = 6;      // the road's 3 m slab, laid in long rows

/**
 * x0..x1, z0..z1: the paved area. paths: polylines (THREE.Vector3[]) where the ground is
 * worn through to earth; spots: [x, z, radius] bare patches; strips: [x0, x1, zFrom, zTo]
 * bands of ballast gravel along a track (zFrom, zTo optional: the whole length).
 */
export function createYardFloor({ x0, x1, z0, z1, paths = [], spots = [], strips = [], seed = 31 }) {
  const W = Math.round((x1 - x0) * PX), H = Math.round((z1 - z0) * PX);
  const cv = document.createElement('canvas');
  cv.width = W; cv.height = H;
  const g = cv.getContext('2d');
  const r = rng(seed);
  // canvas y grows with z (the plane is laid so that the texture's top is z0)
  const X = (x) => (x - x0) * PX, Y = (z) => (z - z0) * PX;

  // earth underneath everything
  g.fillStyle = '#5b5443';
  g.fillRect(0, 0, W, H);
  for (let i = 0; i < 900; i++) {
    g.fillStyle = `rgba(${r() < 0.5 ? '43,37,32' : '74,79,63'},${0.15 + r() * 0.3})`;
    g.fillRect(r() * W, r() * H, 1 + r() * 4, 1 + r() * 4);
  }

  // which slabs are worn away: near a path or a spot
  const worn = (x, z) => {
    for (const [sx, sz, rad] of spots) if (Math.hypot(x - sx, z - sz) < rad) return true;
    for (const p of paths) {
      for (let i = 0; i < p.length - 1; i++) {
        const a = p[i], b = p[i + 1], dx = b.x - a.x, dz = b.z - a.z;
        const t = Math.max(0, Math.min(1, ((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz || 1)));
        if (Math.hypot(x - a.x - dx * t, z - a.z - dz * t) < 1.3) return true;
      }
    }
    return false;
  };

  // the slabs, in rows along z, each row offset like brickwork
  for (let row = 0, z = z0; z < z1; row++, z += SLAB_L) {
    const off = (row % 2) * SLAB_W / 2;
    for (let x = x0 - off; x < x1; x += SLAB_W) {
      const cx = x + SLAB_W / 2, cz = z + SLAB_L / 2;
      const gone = worn(cx, cz) ? r() < 0.8 : r() < 0.06;
      if (gone) continue;
      const shade = 120 + Math.floor(r() * 28);
      g.fillStyle = `rgb(${shade + 3},${shade + 2},${shade - 4})`;
      g.fillRect(X(x) + 1, Y(z) + 1, SLAB_W * PX - 2, SLAB_L * PX - 2);
      // tyre grime in two bands, like the road's slabs, and the four lifting pockets
      for (const u of [0.27, 0.73]) {
        const gr = g.createLinearGradient(X(x) + SLAB_W * PX * (u - 0.1), 0, X(x) + SLAB_W * PX * (u + 0.1), 0);
        gr.addColorStop(0, 'rgba(43,37,32,0)'); gr.addColorStop(0.5, 'rgba(43,37,32,0.28)'); gr.addColorStop(1, 'rgba(43,37,32,0)');
        g.fillStyle = gr; g.fillRect(X(x) + SLAB_W * PX * (u - 0.1), Y(z) + 1, SLAB_W * PX * 0.2, SLAB_L * PX - 2);
      }
      for (const [pu, pv] of [[0.13, 0.04], [0.87, 0.04], [0.13, 0.96], [0.87, 0.96]]) {
        g.fillStyle = '#1e1d1b'; g.fillRect(X(x) + SLAB_W * PX * pu - 1.5, Y(z) + SLAB_L * PX * pv - 1.5, 3, 3);
        g.fillStyle = 'rgba(90,58,38,0.6)'; g.fillRect(X(x) + SLAB_W * PX * pu - 1, Y(z) + SLAB_L * PX * pv + 1.5, 2, 3);
      }
      // blotches, a crack, a corner broken off
      for (let k = 0; k < 6; k++) {
        g.fillStyle = `rgba(${r() < 0.6 ? '43,45,39' : '170,168,158'},${0.08 + r() * 0.12})`;
        g.fillRect(X(x) + r() * SLAB_W * PX, Y(z) + r() * SLAB_L * PX, 2 + r() * 8, 2 + r() * 10);
      }
      if (r() < 0.35) {
        g.strokeStyle = 'rgba(30,29,27,0.6)';
        g.beginPath();
        let px = X(x) + r() * SLAB_W * PX, py = Y(z) + 1;
        g.moveTo(px, py);
        for (let k = 0; k < 6; k++) { px += (r() - 0.5) * 6; py += SLAB_L * PX / 6; g.lineTo(px, py); }
        g.stroke();
      }
      if (r() < 0.2) {
        g.fillStyle = '#5b5443';
        const cxp = r() < 0.5 ? X(x) + 1 : X(x) + SLAB_W * PX - 6, cyp = r() < 0.5 ? Y(z) + 1 : Y(z) + SLAB_L * PX - 7;
        g.beginPath(); g.moveTo(cxp, cyp); g.lineTo(cxp + 6, cyp); g.lineTo(cxp, cyp + 7); g.fill();
      }
      // oil
      if (r() < 0.1) {
        const ox = X(cx) + (r() - 0.5) * 8, oy = Y(cz) + (r() - 0.5) * 30, rad = 4 + r() * 8;
        const grad = g.createRadialGradient(ox, oy, 1, ox, oy, rad);
        grad.addColorStop(0, 'rgba(20,22,15,0.75)'); grad.addColorStop(1, 'rgba(20,22,15,0)');
        g.fillStyle = grad; g.fillRect(ox - rad, oy - rad, rad * 2, rad * 2);
      }
    }
  }
  // moss and weeds in the joints: dots along the slab edges
  for (let i = 0; i < 2400; i++) {
    const alongX = r() < 0.5;
    const x = alongX ? x0 + r() * (x1 - x0) : x0 + Math.round(r() * (x1 - x0) / SLAB_W) * SLAB_W;
    const z = alongX ? z0 + Math.round(r() * (z1 - z0) / SLAB_L) * SLAB_L : z0 + r() * (z1 - z0);
    g.fillStyle = `rgba(${r() < 0.5 ? '74,79,63' : '90,107,78'},${0.5 + r() * 0.5})`;
    g.fillRect(X(x) - 1, Y(z) - 1, 1 + r() * 2, 1 + r() * 2);
  }
  // trodden earth on the worn paths: darker ruts
  g.strokeStyle = 'rgba(43,37,32,0.45)';
  g.lineWidth = 3;
  for (const p of paths) {
    for (const off of [-0.7, 0.7]) {
      g.beginPath();
      p.forEach((pt, i) => (i ? g.lineTo(X(pt.x + off), Y(pt.z)) : g.moveTo(X(pt.x + off), Y(pt.z))));
      g.stroke();
    }
  }
  // ballast bands along the tracks (they end where the track does)
  for (const [sx0, sx1, zA = z1, zB = z0] of strips) {
    const yA = Math.max(0, Y(Math.min(zA, z1))), yB = Math.min(H, Y(Math.max(zB, z0)));
    const top = Math.min(yA, yB), len = Math.abs(yB - yA);
    g.fillStyle = '#3a3d36';
    g.fillRect(X(sx0), top, (sx1 - sx0) * PX, len);
    for (let i = 0; i < 400; i++) {
      g.fillStyle = `rgba(${r() < 0.5 ? '95,93,86' : '20,22,15'},0.5)`;
      g.fillRect(X(sx0) + r() * (sx1 - sx0) * PX, top + r() * len, 1, 1);
    }
  }

  const tex = toTexture(cv);
  // Laid flat, the plane's v = 1 edge ends up at -z; with the usual flipY the canvas's top
  // row is v = 1, so canvas y grows with z as drawn.
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(x1 - x0, z1 - z0), new THREE.MeshLambertMaterial({ map: tex, color: 0xa0a0a0 }));
  mesh.rotation.x = -Math.PI / 2;
  mesh.position.set((x0 + x1) / 2, SURFACE - 0.004, (z0 + z1) / 2);   // flush with the road's top
  return mesh;
}
