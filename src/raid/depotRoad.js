// A road of concrete slabs to the goods shed: the Soviet perforated "airfield" kind
// (rows of small square hollows), two slabs side by side, laid end to end along a
// polyline. Gaps between them full of weeds; some slabs sunk and tilted, a couple cracked
// in two, one missing with a black puddle in its place, oil stains.
import * as THREE from 'three';
import { rng, toTexture } from './depotTextures.js';

const SLAB_L = 6.0, SLAB_W = 2.0, SLAB_H = 0.14;
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });

function slabTexture(seed) {
  const W = 48, H = 128;            // 2 m x 6 m: across x, along y
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const r = rng(seed);
  g.fillStyle = '#8f8d84';
  g.fillRect(0, 0, W, H);
  for (let i = 0; i < 30; i++) {
    g.fillStyle = `rgba(${r() < 0.6 ? '43,45,39' : '160,158,148'},${0.06 + r() * 0.12})`;
    g.fillRect(r() * W, r() * H, 3 + r() * 14, 3 + r() * 20);
  }
  // the hollows: a grid of small dark squares with a lit lower lip
  for (let y = 6; y < H - 4; y += 8) {
    for (let x = 5; x < W - 4; x += 8) {
      g.fillStyle = 'rgba(30,29,27,0.32)';
      g.fillRect(x, y, 3, 3);
      g.fillStyle = 'rgba(190,188,178,0.25)';
      g.fillRect(x, y + 3, 3, 1);
      if (r() < 0.3) { g.fillStyle = 'rgba(74,79,63,0.5)'; g.fillRect(x, y, 3, 3); }   // moss in it
    }
  }
  // worn edges and a dark oil stain sometimes
  g.strokeStyle = 'rgba(30,29,27,0.5)';
  g.strokeRect(0.5, 0.5, W - 1, H - 1);
  if (r() < 0.4) {
    const x = r() * W, y = r() * H, rad = 6 + r() * 10;
    const grad = g.createRadialGradient(x, y, 1, x, y, rad);
    grad.addColorStop(0, 'rgba(20,22,15,0.7)');
    grad.addColorStop(1, 'rgba(20,22,15,0)');
    g.fillStyle = grad;
    g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
  }
  return toTexture(c);
}

/** points: THREE.Vector3 list on the ground. Returns a group. */
export function createSlabRoad(points, seed = 61) {
  const group = new THREE.Group();
  const r = rng(seed);
  const looks = [0, 1, 2, 3, 4].map((i) => new THREE.MeshLambertMaterial({ map: slabTexture(seed + i * 5), color: 0x9a9a9a }));  // toned down for the night
  const side = lambert(0x6a675e);
  const weedMat = lambert(0x4a4f3f);
  const puddleMat = lambert(0x14160f);
  const weedGeo = new THREE.ConeGeometry(0.1, 0.32, 4);
  const weeds = [];

  const place = (cx, cz, ang, mat, len = SLAB_L) => {
    const slab = new THREE.Mesh(new THREE.BoxGeometry(SLAB_W - 0.06, SLAB_H, len - 0.12), [side, side, mat, side, side, side]);
    slab.position.set(cx, SLAB_H / 2 - 0.02 - r() * 0.05, cz);
    slab.rotation.set((r() - 0.5) * 0.03, ang, (r() - 0.5) * 0.03);
    group.add(slab);
  };

  for (let i = 0; i < points.length - 1; i++) {
    const a = points[i], b = points[i + 1];
    const len = a.distanceTo(b);
    const ux = (b.x - a.x) / len, uz = (b.z - a.z) / len;
    const ang = Math.atan2(ux, uz);
    const n = Math.max(1, Math.round(len / SLAB_L));
    const l = len / n;
    for (let k = 0; k < n; k++) {
      const d = (k + 0.5) * l;
      for (const lane of [-0.5, 0.5]) {
        const ox = uz * lane * SLAB_W, oz = -ux * lane * SLAB_W;   // sideways
        const cx = a.x + ux * d + ox, cz = a.z + uz * d + oz;
        const roll = r();
        if (roll < 0.05) {
          // missing: a black puddle in a muddy hole, weeds round it
          const p = new THREE.Mesh(new THREE.BoxGeometry(SLAB_W - 0.4, 0.02, l - 1.0), puddleMat);
          p.position.set(cx, 0.012, cz);
          p.rotation.y = ang;
          group.add(p);
          for (let w = 0; w < 6; w++) weeds.push([cx + (r() - 0.5) * 2, cz + (r() - 0.5) * 4, 1 + r()]);
          continue;
        }
        const mat = looks[Math.floor(r() * looks.length)];
        if (roll < 0.16) {
          // cracked in two, the halves a little apart
          for (const s of [-1, 1]) place(cx + ux * s * l * 0.26, cz + uz * s * l * 0.26, ang + (r() - 0.5) * 0.04, mat, l * 0.48);
        } else {
          place(cx, cz, ang + (r() - 0.5) * 0.015, mat, l);
        }
        // weeds in the joints
        for (let w = 0; w < 3; w++) {
          const t = r() < 0.5 ? l / 2 : 0;
          weeds.push([a.x + ux * (d + (r() < 0.5 ? -t : t)) + ox + (r() - 0.5) * 1.8, a.z + uz * (d + (r() < 0.5 ? -t : t)) + oz + (r() - 0.5) * 1.8, 0.6 + r() * 0.7]);
        }
      }
      // weeds along both edges
      for (const e of [-1, 1]) weeds.push([a.x + ux * (d + (r() - 0.5) * l) + uz * e * (SLAB_W + 0.15), a.z + uz * (d + (r() - 0.5) * l) - ux * e * (SLAB_W + 0.15), 0.8 + r()]);
    }
  }
  const inst = new THREE.InstancedMesh(weedGeo, weedMat, weeds.length);
  const m = new THREE.Matrix4();
  weeds.forEach(([x, z, s], i) => {
    m.makeScale(s, s, s);
    m.setPosition(x, 0.13 * s, z);
    inst.setMatrixAt(i, m);
  });
  group.add(inst);
  return group;
}
