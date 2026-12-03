// The depot's ground: dull autumn grass everywhere, grey gravel along the tracks and the
// road, and a drainage ditch beside the main line full of still, brown-green water with
// duckweed and rushes.
//
// One mesh: a grid (fine across the ditch, a metre elsewhere) whose vertices are coloured
// by what is near them, and pushed down where the ditch runs. Tufts of dry grass on top.
// Nothing here blocks anyone: you can wade through the ditch.
import * as THREE from 'three';
import { rng, toTexture } from './depotTextures.js';

const COL = {
  grass: [0x3d4232, 0x434934, 0x383d2e],   // dull, dark autumn grass (a few shades)
  dry: 0x5b5443,                           // bald, trodden or dry patches
  gravel: 0x5f5d56, ballast: 0x3a3d36,
  mud: 0x2b2520, water: 0x262b22, scum: 0x5a6b4e, reed: 0x6a6458, reedTop: 0x4a3f2e, tuft: 0x4a4f3f,
};

// distance from p to segment a-b, on the ground
function segDist(px, pz, ax, az, bx, bz) {
  const dx = bx - ax, dz = bz - az;
  const t = Math.max(0, Math.min(1, ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz || 1)));
  return Math.hypot(px - ax - dx * t, pz - az - dz * t);
}
export function polyDist(px, pz, pts) {
  let d = Infinity;
  for (let i = 0; i < pts.length - 1; i++) d = Math.min(d, segDist(px, pz, pts[i].x, pts[i].z, pts[i + 1].x, pts[i + 1].z));
  return d;
}

/**
 * bounds: { x0, x1, z0, z1 }; ditch: { x, half, depth } (along z, the whole length);
 * tracks: polylines (gravel near them, darker ballast right under them); roads: polylines;
 * skip(x, z): true where something else covers the ground (the goods yard's paving).
 */
export function createGround({ bounds, ditch, tracks = [], roads = [], skip = () => false, seed = 4 }) {
  const r = rng(seed);
  const group = new THREE.Group();
  const { x0, x1, z0, z1 } = bounds;

  // Columns: 1 m apart, 0.2 m across the ditch and its banks.
  const xs = [];
  for (let x = x0; x <= x1 + 1e-6; x += 1) {
    if (x > ditch.x - ditch.half - 1.2 && x < ditch.x + ditch.half + 1.2) continue;
    xs.push(x);
  }
  for (let x = ditch.x - ditch.half - 1.2; x <= ditch.x + ditch.half + 1.2 + 1e-6; x += 0.2) xs.push(x);
  xs.sort((a, b) => a - b);
  const zs = [];
  for (let z = z0; z <= z1 + 1e-6; z += 1) zs.push(z);

  const depthAt = (x, z) => {
    const u = Math.abs(x - ditch.x) / ditch.half;
    if (u >= 1) return 0;
    const wobble = 1 + Math.sin(z * 0.37) * 0.12;      // not a perfect channel
    return -ditch.depth * wobble * (1 - u * u);
  };
  // A little low-frequency noise for patches of colour.
  const noise = (x, z) => Math.sin(x * 0.31 + z * 0.17) * 0.5 + Math.sin(x * 0.07 - z * 0.23 + 1.7) * 0.5;

  const c = new THREE.Color(), grass = COL.grass.map((h) => new THREE.Color(h));
  const dry = new THREE.Color(COL.dry), gravel = new THREE.Color(COL.gravel), ballast = new THREE.Color(COL.ballast), mud = new THREE.Color(COL.mud);
  const colourAt = (x, z) => {
    const n = noise(x, z);
    c.copy(grass[Math.floor(r() * grass.length)]);
    if (n > 0.55) c.lerp(dry, (n - 0.55) * 1.6);                  // bald patches
    // ditch banks: mud
    const du = Math.abs(x - ditch.x) - ditch.half;
    if (du < 0.6) c.lerp(mud, Math.min(1, (0.6 - du) / 0.6));
    // gravel shoulders along tracks and roads
    let dt = Infinity, dr = Infinity;
    for (const t of tracks) dt = Math.min(dt, polyDist(x, z, t));
    for (const rd of roads) dr = Math.min(dr, polyDist(x, z, rd));
    if (dt < 1.9) c.copy(ballast);
    else if (dt < 4.2) c.lerp(gravel, Math.min(1, (4.2 - dt) / 1.4) * (0.85 + r() * 0.15));
    if (dr < 4.8) c.lerp(gravel, Math.min(1, (4.8 - dr) / 1.6) * (0.75 + r() * 0.25));
    return c;
  };

  const nx = xs.length, nz = zs.length;
  const pos = new Float32Array(nx * nz * 3), col = new Float32Array(nx * nz * 3);
  for (let j = 0; j < nz; j++) {
    for (let i = 0; i < nx; i++) {
      const k = (j * nx + i) * 3, x = xs[i], z = zs[j];
      pos[k] = x; pos[k + 1] = depthAt(x, z); pos[k + 2] = z;
      const cc = colourAt(x, z);
      col[k] = cc.r; col[k + 1] = cc.g; col[k + 2] = cc.b;
    }
  }
  const idx = [];
  for (let j = 0; j < nz - 1; j++) {
    for (let i = 0; i < nx - 1; i++) {
      const a = j * nx + i, b = a + 1, d = a + nx, e = d + 1;
      idx.push(a, d, b, b, d, e);
    }
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  geo.setIndex(idx);
  geo.computeVertexNormals();
  group.add(new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ vertexColors: true })));

  // ---- the ditch's water: dark, still, with a sheen in the torchlight ----
  const waterTex = waterTexture(seed + 1);
  waterTex.wrapS = waterTex.wrapT = THREE.RepeatWrapping;
  const len = z1 - z0;
  waterTex.repeat.set(1, len / 6);
  const water = new THREE.Mesh(
    new THREE.PlaneGeometry(ditch.half * 1.5, len),
    new THREE.MeshPhongMaterial({ color: 0x8a8a7a, map: waterTex, shininess: 70, specular: 0x3a3a30 }),
  );
  water.rotation.x = -Math.PI / 2;
  water.position.set(ditch.x, -ditch.depth * 0.42, (z0 + z1) / 2);
  group.add(water);

  // rushes along both banks, and dry grass tufts over the open ground
  const reeds = [], tufts = [];
  for (let z = z0 + 0.5; z < z1; z += 0.6 + r() * 0.9) {
    if (r() < 0.35) continue;
    const side = r() < 0.5 ? -1 : 1;
    const n = 2 + Math.floor(r() * 5);
    for (let k = 0; k < n; k++) reeds.push([ditch.x + side * (ditch.half * (0.55 + r() * 0.4)), z + (r() - 0.5) * 0.5, 0.8 + r() * 0.8, r() * 0.3 - 0.15]);
  }
  for (let i = 0; i < 2600; i++) {
    const x = x0 + r() * (x1 - x0), z = z0 + r() * (z1 - z0);
    if (skip(x, z) || Math.abs(x - ditch.x) < ditch.half + 0.3) continue;
    let dt = Infinity;
    for (const t of tracks) dt = Math.min(dt, polyDist(x, z, t));
    if (dt < 3.2) continue;
    let dr = Infinity;
    for (const rd of roads) dr = Math.min(dr, polyDist(x, z, rd));
    if (dr < 2.6) continue;
    tufts.push([x, z, 0.5 + r() * 0.9]);
  }
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
  const reedMesh = new THREE.InstancedMesh(new THREE.BoxGeometry(0.03, 1, 0.03), new THREE.MeshLambertMaterial({ color: COL.reed, flatShading: true }), reeds.length);
  reeds.forEach(([x, z, h, lean], i) => {
    e.set(lean, r() * 3, lean * 0.5);
    m.compose(new THREE.Vector3(x, depthAt(x, z) + h / 2 - 0.05, z), q.setFromEuler(e), new THREE.Vector3(1, h, 1));
    reedMesh.setMatrixAt(i, m);
  });
  group.add(reedMesh);
  // the brown seed heads on a few of them
  const heads = reeds.filter(() => r() < 0.3);
  const headMesh = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.035, 0.035, 0.18, 5), new THREE.MeshLambertMaterial({ color: COL.reedTop, flatShading: true }), heads.length);
  heads.forEach(([x, z, h, lean], i) => {
    m.compose(new THREE.Vector3(x + Math.sin(lean) * h * 0.5, depthAt(x, z) + h - 0.08, z), q.identity(), new THREE.Vector3(1, 1, 1));
    headMesh.setMatrixAt(i, m);
  });
  group.add(headMesh);
  const tuftMesh = new THREE.InstancedMesh(new THREE.ConeGeometry(0.16, 0.34, 4), new THREE.MeshLambertMaterial({ color: COL.tuft, flatShading: true }), tufts.length);
  tufts.forEach(([x, z, s], i) => {
    m.compose(new THREE.Vector3(x, 0.15 * s, z), q.setFromEuler(e.set(0, r() * 3, 0)), new THREE.Vector3(s, s * (0.7 + r() * 0.6), s));
    tuftMesh.setMatrixAt(i, m);
  });
  group.add(tuftMesh);

  let t = 0;
  return {
    group,
    heightAt: depthAt,
    // The scum drifts very slowly, so the water doesn't look painted on.
    update(dt) {
      t += dt;
      waterTex.offset.set(Math.sin(t * 0.05) * 0.02, t * 0.004);
    },
  };
}

function waterTexture(seed) {
  const W = 32, H = 96;
  const cv = document.createElement('canvas');
  cv.width = W; cv.height = H;
  const g = cv.getContext('2d');
  const r = rng(seed);
  g.fillStyle = '#262b22';
  g.fillRect(0, 0, W, H);
  // murky swirls
  for (let i = 0; i < 40; i++) {
    g.fillStyle = `rgba(${r() < 0.5 ? '43,37,32' : '20,22,15'},${0.2 + r() * 0.3})`;
    g.fillRect(r() * W, r() * H, 2 + r() * 10, 2 + r() * 14);
  }
  // duckweed and green scum, thicker towards the banks
  for (let i = 0; i < 160; i++) {
    const edge = r() < 0.6;
    const x = edge ? (r() < 0.5 ? r() * 7 : W - r() * 7) : r() * W;
    g.fillStyle = `rgba(90,107,78,${0.4 + r() * 0.5})`;
    g.fillRect(Math.round(x), Math.round(r() * H), 1 + Math.floor(r() * 3), 1 + Math.floor(r() * 2));
  }
  // an oily rainbow-less sheen streak or two, and a floating bit of rubbish
  g.fillStyle = 'rgba(120,118,100,0.18)';
  g.fillRect(8 + r() * 10, r() * H, 3, 14);
  g.fillStyle = 'rgba(90,58,38,0.9)';
  g.fillRect(12 + r() * 8, r() * H, 3, 2);
  return toTexture(cv);
}
