// Scrubby groves round the tracks and the goods yard, the self-sown kind that takes over
// railway land nobody mows: birches (thin white trunks with black marks, a few yellowing
// leaves left), black locust / robinia (dark, furrowed, crooked, thorny, sparse dark
// leaves and hanging seed pods) and low shrubs. Late autumn: mostly bare.
//
// Every tree and shrub goes into ONE mesh with coloured vertices (one draw call for the
// whole lot). Trunks get small colliders; shrubs you can push through. Thick clumps block
// the guards' eyes.
import * as THREE from 'three';
import { rng } from './depotTextures.js';

const COL = {
  birch: 0xb5b1a0, birchMark: 0x1e1d1b, birchLeaf: 0x7a6c44, birchLeaf2: 0x8a9174,
  robinia: 0x332c24, robiniaLeaf: 0x4a4f3f, robiniaLeaf2: 0x3d4232, pod: 0x4a3f2e,
  shrub: [0x3d4232, 0x4a4f3f, 0x5b5443, 0x434934], twig: 0x332c24,
};

// Collects pieces (geometry + matrix + colour) and merges them into one mesh.
class Batch {
  constructor() { this.pos = []; this.nor = []; this.col = []; }
  add(geo, matrix, color, colorFn = null) {
    const g = geo.index ? geo.toNonIndexed() : geo.clone();
    g.applyMatrix4(matrix);
    g.computeVertexNormals();
    const p = g.attributes.position.array, n = g.attributes.normal.array;
    const c = new THREE.Color(color);
    for (let i = 0; i < p.length; i += 3) {
      this.pos.push(p[i], p[i + 1], p[i + 2]);
      this.nor.push(n[i], n[i + 1], n[i + 2]);
      const cc = colorFn ? colorFn(p[i], p[i + 1], p[i + 2], c) : c;
      this.col.push(cc.r, cc.g, cc.b);
    }
    g.dispose();
  }
  mesh() {
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(this.pos, 3));
    geo.setAttribute('normal', new THREE.Float32BufferAttribute(this.nor, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(this.col, 3));
    return new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true }));
  }
}

const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _e = new THREE.Euler(), _s = new THREE.Vector3(), _p = new THREE.Vector3();
const up = new THREE.Vector3(0, 1, 0);
// A cylinder from point a to point b (base radius r0, top r1).
function limb(batch, a, b, r0, r1, color, colorFn, seg = 6) {
  const dir = new THREE.Vector3().subVectors(b, a);
  const len = dir.length();
  const geo = new THREE.CylinderGeometry(r1, r0, len, seg, colorFn ? 5 : 1);
  _q.setFromUnitVectors(up, dir.normalize());
  _m.compose(_p.copy(a).lerp(b, 0.5), _q, _s.set(1, 1, 1));
  batch.add(geo, _m, color, colorFn);
  geo.dispose();
}
function clump(batch, at, size, color, squash = 0.6, r = Math.random) {
  const geo = new THREE.IcosahedronGeometry(size, 0);
  _e.set(r() * 3, r() * 3, r() * 3);
  _m.compose(at, _q.setFromEuler(_e), _s.set(1 + r() * 0.3, squash + r() * 0.2, 1 + r() * 0.3));
  batch.add(geo, _m, color);
  geo.dispose();
}

function birch(batch, x, z, r, s) {
  const h = (4.5 + r() * 3.5) * s;
  const lean = new THREE.Vector3((r() - 0.5) * 0.5, 1, (r() - 0.5) * 0.5).normalize();
  const base = new THREE.Vector3(x, 0, z), top = base.clone().addScaledVector(lean, h);
  // white bark with black horizontal marks, dark at the very foot
  const mark = new THREE.Color(COL.birchMark), white = new THREE.Color(COL.birch), out = new THREE.Color();
  const bark = (px, py) => {
    if (py < 0.5) return out.copy(white).lerp(mark, 0.7);
    return Math.sin(py * 7.1 + px * 3 + x) > 0.72 ? mark : out.copy(white).multiplyScalar(0.9 + ((py * 13.7) % 1) * 0.1);
  };
  limb(batch, base, top, 0.12 * s, 0.03 * s, COL.birch, bark);
  // a few thin branches from the upper half, and the odd clump of leaves left
  const n = 4 + Math.floor(r() * 4);
  for (let i = 0; i < n; i++) {
    const t = 0.45 + r() * 0.5;
    const from = base.clone().lerp(top, t);
    const a = r() * Math.PI * 2, out2 = (0.8 + r() * 1.4) * s;
    const to = from.clone().add(new THREE.Vector3(Math.cos(a) * out2, (0.3 + r() * 0.9) * s, Math.sin(a) * out2));
    limb(batch, from, to, 0.035 * s, 0.01, COL.birchMark, null, 4);
    if (r() < 0.6) clump(batch, to.clone().add(new THREE.Vector3(0, -0.15, 0)), (0.35 + r() * 0.35) * s, r() < 0.6 ? COL.birchLeaf : COL.birchLeaf2, 0.45, r);
  }
  if (r() < 0.7) clump(batch, top.clone(), 0.5 * s, COL.birchLeaf, 0.5, r);
  return { trunk: 0.12 * s };
}

function robinia(batch, x, z, r, s) {
  // a crooked trunk in three kinks, forking at the top
  let p = new THREE.Vector3(x, 0, z);
  const pts = [p.clone()];
  for (let i = 0; i < 3; i++) {
    p = p.clone().add(new THREE.Vector3((r() - 0.5) * 0.9 * s, (1.1 + r() * 0.8) * s, (r() - 0.5) * 0.9 * s));
    pts.push(p);
  }
  const dark = new THREE.Color(COL.robinia), out = new THREE.Color();
  const furrows = (px, py, pz) => out.copy(dark).multiplyScalar(0.8 + 0.35 * Math.abs(Math.sin(px * 40 + pz * 37)));
  for (let i = 0; i < pts.length - 1; i++) limb(batch, pts[i], pts[i + 1], (0.17 - i * 0.04) * s, (0.13 - i * 0.04) * s, COL.robinia, furrows, 6);
  const crown = pts[pts.length - 1];
  const n = 3 + Math.floor(r() * 3);
  for (let i = 0; i < n; i++) {
    const a = r() * Math.PI * 2, len = (1.3 + r() * 1.6) * s;
    const mid = crown.clone().add(new THREE.Vector3(Math.cos(a) * len * 0.5, (0.4 + r() * 0.6) * s, Math.sin(a) * len * 0.5));
    const end = mid.clone().add(new THREE.Vector3(Math.cos(a + (r() - 0.5)) * len * 0.6, (0.1 + r() * 0.5) * s, Math.sin(a + (r() - 0.5)) * len * 0.6));
    limb(batch, crown, mid, 0.07 * s, 0.05 * s, COL.robinia, null, 5);
    limb(batch, mid, end, 0.05 * s, 0.015, COL.robinia, null, 4);
    // thin, sparse foliage and a few hanging pods
    if (r() < 0.75) clump(batch, end.clone(), (0.45 + r() * 0.4) * s, r() < 0.5 ? COL.robiniaLeaf : COL.robiniaLeaf2, 0.35, r);
    for (let k = 0; k < 2; k++) {
      if (r() < 0.5) continue;
      const pod = end.clone().add(new THREE.Vector3((r() - 0.5) * 0.6, -0.3 - r() * 0.2, (r() - 0.5) * 0.6));
      limb(batch, pod, pod.clone().add(new THREE.Vector3(0.03, -0.3, 0)), 0.025, 0.02, COL.pod, null, 3);
    }
  }
  return { trunk: 0.17 * s };
}

function shrub(batch, x, z, r, s) {
  const n = 3 + Math.floor(r() * 4);
  for (let i = 0; i < n; i++) {
    const at = new THREE.Vector3(x + (r() - 0.5) * 1.4 * s, (0.35 + r() * 0.5) * s, z + (r() - 0.5) * 1.4 * s);
    clump(batch, at, (0.4 + r() * 0.35) * s, COL.shrub[Math.floor(r() * COL.shrub.length)], 0.7, r);
  }
  // bare twigs sticking out of it
  for (let i = 0; i < 4; i++) {
    const a = r() * Math.PI * 2;
    const from = new THREE.Vector3(x, 0, z);
    limb(batch, from, from.clone().add(new THREE.Vector3(Math.cos(a) * 0.9 * s, (1.0 + r() * 0.9) * s, Math.sin(a) * 0.9 * s)), 0.025, 0.008, COL.twig, null, 3);
  }
}

/**
 * groves: [{ x, z, rad, trees, shrubs, mix }] (mix: share of birches among the trees).
 * blocked(x, z, clearance): true where nothing may grow (tracks, roads, paths, fences...).
 * Returns { mesh, colliders (Box3 round trunks), sightBoxes (thick clumps) }.
 */
export function createGroves(groves, blocked, seed = 21) {
  const r = rng(seed);
  const batch = new Batch();
  const colliders = [], sightBoxes = [];
  const placeIn = (g, clearance) => {
    for (let tries = 0; tries < 30; tries++) {
      const a = r() * Math.PI * 2, d = Math.sqrt(r()) * g.rad;
      const x = g.x + Math.cos(a) * d, z = g.z + Math.sin(a) * d;
      if (!blocked(x, z, clearance)) return [x, z];
    }
    return null;
  };
  for (const g of groves) {
    let minX = Infinity, minZ = Infinity, maxX = -Infinity, maxZ = -Infinity, count = 0;
    for (let i = 0; i < g.trees; i++) {
      const at = placeIn(g, 1.2);
      if (!at) continue;
      const s = 0.7 + r() * 0.5;
      const { trunk } = r() < (g.mix ?? 0.5) ? birch(batch, at[0], at[1], r, s) : robinia(batch, at[0], at[1], r, s);
      const w = trunk + 0.05;
      colliders.push(new THREE.Box3(new THREE.Vector3(at[0] - w, 0, at[1] - w), new THREE.Vector3(at[0] + w, 3, at[1] + w)));
    }
    for (let i = 0; i < g.shrubs; i++) {
      const at = placeIn(g, 1.4);
      if (!at) continue;
      shrub(batch, at[0], at[1], r, 0.7 + r() * 0.7);
      minX = Math.min(minX, at[0]); maxX = Math.max(maxX, at[0]); minZ = Math.min(minZ, at[1]); maxZ = Math.max(maxZ, at[1]);
      count++;
    }
    // A thicket the guards can't see through: the middle of a grove with plenty of shrubs.
    if (count >= 6 && maxX - minX > 1 && maxZ - minZ > 1) {
      const cx = (minX + maxX) / 2, cz = (minZ + maxZ) / 2, hx = (maxX - minX) * 0.3, hz = (maxZ - minZ) * 0.3;
      sightBoxes.push({ x0: cx - hx, z0: cz - hz, x1: cx + hx, z1: cz + hz });
    }
  }
  return { mesh: batch.mesh(), colliders, sightBoxes };
}
