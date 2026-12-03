// A road of concrete slabs to the goods shed, the way such roads were laid on railway land
// and in the countryside: ONE row of heavy slabs laid crosswise, each 3 m across the road
// and 1.5 m along it, butted end to end and following a gentle curve. On the bends the
// slabs fan out (wedges of earth and weeds on the outside of the curve) and never ride
// up on each other. Years of lorries and frost: dirty, sunk and tilted, corners and edges
// broken off, cracks, oil stains, the square lifting pockets with their rusty rebar loops,
// one slab broken in two, one gone.
import * as THREE from 'three';
import { rng, toTexture } from './depotTextures.js';

const SLAB_W = 3.0, SLAB_L = 1.5, SLAB_H = 0.16;
export const SURFACE = 0.026;      // height of the road's top, shared with the plaza (depotYardFloor.js)
const PX = 40;                      // texture pixels per metre
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });

function slabTexture(seed) {
  const W = SLAB_W * PX, H = SLAB_L * PX;      // across the road: x; along it: y
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const r = rng(seed);
  // dirty grey concrete, never clean: blotches, tyre grime in two bands
  const base = 128 + Math.floor(r() * 16);
  g.fillStyle = `rgb(${base},${base - 2},${base - 9})`;
  g.fillRect(0, 0, W, H);
  for (let i = 0; i < 70; i++) {
    g.fillStyle = `rgba(${r() < 0.65 ? '43,45,39' : '170,168,158'},${0.05 + r() * 0.14})`;
    g.fillRect(r() * W, r() * H, 2 + r() * 14, 2 + r() * 10);
  }
  for (const u of [0.27, 0.73]) {
    const grad = g.createLinearGradient(W * (u - 0.1), 0, W * (u + 0.1), 0);
    grad.addColorStop(0, 'rgba(43,37,32,0)'); grad.addColorStop(0.5, 'rgba(43,37,32,0.35)'); grad.addColorStop(1, 'rgba(43,37,32,0)');
    g.fillStyle = grad; g.fillRect(W * (u - 0.1), 0, W * 0.2, H);
  }
  // aggregate showing where the surface wore off
  for (let i = 0; i < 260; i++) {
    g.fillStyle = `rgba(${r() < 0.5 ? '95,93,86' : '60,58,52'},0.7)`;
    g.fillRect(r() * W, r() * H, 1 + r() * 2, 1 + r() * 2);
  }
  // the two lifting pockets near the ends, with a rusty loop of rebar in each
  for (const u of [0.13, 0.87]) {
    const x = W * u - 7, y = H / 2 - 7;
    g.fillStyle = '#1e1d1b'; g.fillRect(x, y, 14, 14);
    g.fillStyle = 'rgba(95,93,86,0.6)'; g.fillRect(x, y + 12, 14, 2);
    g.strokeStyle = '#5a3a26'; g.lineWidth = 2;
    g.beginPath(); g.arc(x + 7, y + 7, 4, 0, Math.PI * 2); g.stroke();
    g.fillStyle = 'rgba(90,58,38,0.45)';                          // rust bleeding out of it
    g.fillRect(x + 2, y + 14, 10, 4 + r() * 10);
  }
  // cracks
  g.strokeStyle = 'rgba(30,29,27,0.7)'; g.lineWidth = 1;
  for (let k = 0; k < 1 + Math.floor(r() * 3); k++) {
    g.beginPath();
    let x = r() * W, y = r() < 0.5 ? 0 : H;
    g.moveTo(x, y);
    for (let i = 0; i < 6; i++) { x += (r() - 0.5) * 22; y += (y > H / 2 ? -1 : 1) * H / 8; g.lineTo(x, y); }
    g.stroke();
  }
  // oil: a dark stain or two, some soaked in, some fresh and glossy black
  for (let k = 0; k < (r() < 0.55 ? 1 + Math.floor(r() * 2) : 0); k++) {
    const x = W * (0.2 + r() * 0.6), y = H * (0.2 + r() * 0.6), rad = 6 + r() * 18;
    const grad = g.createRadialGradient(x, y, 1, x, y, rad);
    grad.addColorStop(0, `rgba(20,22,15,${0.6 + r() * 0.3})`);
    grad.addColorStop(0.6, 'rgba(20,22,15,0.35)');
    grad.addColorStop(1, 'rgba(20,22,15,0)');
    g.fillStyle = grad;
    g.save(); g.translate(x, y); g.scale(1.4, 0.7); g.translate(-x, -y);
    g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
    g.restore();
  }
  // moss and earth along the edges, where the weeds start
  for (let i = 0; i < 120; i++) {
    const edge = Math.floor(r() * 4);
    const x = edge < 2 ? r() * W : edge === 2 ? r() * 4 : W - r() * 4;
    const y = edge >= 2 ? r() * H : edge === 0 ? r() * 4 : H - r() * 4;
    g.fillStyle = `rgba(${r() < 0.5 ? '74,79,63' : '91,84,67'},${0.4 + r() * 0.5})`;
    g.fillRect(x, y, 1 + r() * 3, 1 + r() * 3);
  }
  const t = toTexture(c);
  // ExtrudeGeometry's caps take the shape's own coordinates (metres) as UVs.
  t.repeat.set(1 / SLAB_W, 1 / SLAB_L);
  t.offset.set(0.5, 0.5);
  return t;
}

// A slab's outline (across: x, along: y, centred), with bits broken off the corners and
// the odd bite out of a long edge. Anticlockwise. Returns a THREE.Shape.
function slabShape(r, x0 = -SLAB_W / 2, x1 = SLAB_W / 2, y0 = -SLAB_L / 2, y1 = SLAB_L / 2) {
  const chip = () => (r() < 0.45 ? [0.06 + r() * 0.3, 0.05 + r() * 0.2] : null);
  const pts = [];
  // each corner: [corner x, y, direction to the previous corner, direction to the next]
  const corners = [[x0, y0, [0, 1], [1, 0]], [x1, y0, [-1, 0], [0, 1]], [x1, y1, [0, -1], [-1, 0]], [x0, y1, [1, 0], [0, -1]]];
  corners.forEach(([x, y, prev, next], i) => {
    const c = chip();
    // the along-x side of a chip is the longer one: the corners break off across the slab
    const la = (dir) => (dir[0] ? c[0] : c[1]);
    if (c) { pts.push([x + prev[0] * la(prev), y + prev[1] * la(prev)]); pts.push([x + next[0] * la(next), y + next[1] * la(next)]); }
    else pts.push([x, y]);
    // a bite out of the bottom (i = 0 -> 1) or the top (i = 2 -> 3) edge
    if ((i === 0 || i === 2) && r() < 0.25) {
      const u = 0.5 + r() * (x1 - x0 - 1.4), d = 0.08 + r() * 0.12;
      if (i === 0) pts.push([x0 + u, y0], [x0 + u + 0.18, y0 + d], [x0 + u + 0.4, y0]);
      else pts.push([x1 - u, y1], [x1 - u - 0.18, y1 - d], [x1 - u - 0.4, y1]);
    }
  });
  return new THREE.Shape(pts.map(([x, y]) => new THREE.Vector2(x, y)));
}

// A slab's footprint on the ground (4 corners, grown by `grow`), and whether two overlap
// (separating-axis test on the two rectangles).
function footprint(pos, yaw, grow = 0) {
  const c = Math.cos(yaw), s = Math.sin(yaw);
  const across = [c, -s], along = [s, c];
  const hw = SLAB_W / 2 + grow, hl = SLAB_L / 2 + grow;
  return [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([a, b]) => [pos.x + across[0] * hw * a + along[0] * hl * b, pos.z + across[1] * hw * a + along[1] * hl * b]);
}
function overlaps(A, B) {
  for (const q of [A, B]) {
    for (let i = 0; i < 2; i++) {
      const ax = -(q[i + 1][1] - q[i][1]), az = q[i + 1][0] - q[i][0];
      const pa = A.map(([x, z]) => x * ax + z * az), pb = B.map(([x, z]) => x * ax + z * az);
      if (Math.max(...pa) <= Math.min(...pb) || Math.max(...pb) <= Math.min(...pa)) return false;
    }
  }
  return true;
}

function slabMesh(shape, mat) {
  const geo = new THREE.ExtrudeGeometry(shape, { depth: SLAB_H, bevelEnabled: false });
  geo.rotateX(-Math.PI / 2);                     // lie flat: shape y -> -z, the top at y = SLAB_H
  return new THREE.Mesh(geo, mat);
}

/**
 * points: the road's centre line (THREE.Vector3, y ignored), smoothed through a curve.
 * Returns { group, line } (line: the smooth centre line as points, for the ground colours).
 */
export function createSlabRoad(points, seed = 13) {
  const group = new THREE.Group();
  const r = rng(seed);
  const mats = [];
  for (let i = 0; i < 6; i++) mats.push(new THREE.MeshLambertMaterial({ map: slabTexture(seed * 7 + i), color: 0xa0a0a0 }));
  const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(p.x, 0, p.z)), false, 'centripetal');
  const total = curve.getLength();
  const tan = new THREE.Vector3(), tan2 = new THREE.Vector3(), pos = new THREE.Vector3();
  const heading = (s) => { curve.getTangentAt(Math.min(1, Math.max(0, s / total)), tan); return Math.atan2(tan.x, tan.z); };

  let s = 0.9;
  let n = 0;
  const missing = new THREE.Vector3();
  let prev = null;                                         // the last slab's footprint
  let yaw = 0;
  while (s < total - SLAB_L / 2) {
    // Butt each slab up to the last one with a small joint; on a bend, push it on until
    // its inner corner clears the last slab's (so they fan out and never ride up).
    let start = s + 0.03 + r() * 0.04, quad;
    for (let k = 0; k < 40; k++) {
      curve.getPointAt(Math.min(1, (start + SLAB_L / 2) / total), pos);
      yaw = heading(start + SLAB_L / 2);
      quad = footprint(pos, yaw, 0.02);
      if (!prev || !overlaps(prev, quad)) break;
      start += 0.02;
    }
    prev = quad;
    n++;
    s = start + SLAB_L;
    if (n === 9) { missing.copy(pos); continue; }          // one slab gone: earth and a puddle
    const holder = new THREE.Group();
    holder.position.set(pos.x, 0, pos.z);
    // the slab's along-road axis is its local -z (shape y), so turn it to the road's heading
    holder.rotation.y = yaw + Math.PI;
    // Flush with the yard's plaza: the top surface sits at SURFACE (a hair above the ground
    // and the plaza), only the slab's own lean differs by a few millimetres.
    holder.rotation.x = (r() - 0.5) * 0.008;
    holder.rotation.z = (r() - 0.5) * 0.01;
    holder.position.y = SURFACE - SLAB_H - r() * 0.004;
    const mat = mats[Math.floor(r() * mats.length)];
    if (n === 17) {
      // broken across in two, the halves sagging apart
      for (const [y0, y1, dz, tilt] of [[-SLAB_L / 2, -0.05, -0.04, 0.018], [0.02, SLAB_L / 2, 0.05, -0.022]]) {
        const half = slabMesh(slabShape(r, -SLAB_W / 2, SLAB_W / 2, y0, y1), mat);
        half.position.z = dz;
        half.rotation.x = tilt;
        holder.add(half);
      }
    } else {
      holder.add(slabMesh(slabShape(r), mat));
    }
    group.add(holder);
  }
  // the puddle where the slab is missing, and weeds along the road's edges
  {
    const puddle = new THREE.Mesh(new THREE.CircleGeometry(0.85, 10), lambert(0x14160f, { transparent: true, opacity: 0.85 }));
    puddle.rotation.x = -Math.PI / 2;
    puddle.scale.set(1.4, 0.8, 1);
    puddle.position.set(missing.x, 0.012, missing.z);
    group.add(puddle);
  }
  const tuftGeo = new THREE.ConeGeometry(0.14, 0.35, 4);
  const tuftCount = Math.floor(total * 3);
  const tufts = new THREE.InstancedMesh(tuftGeo, lambert(0x4a4f3f), tuftCount);
  const m = new THREE.Matrix4(), q = new THREE.Quaternion();
  for (let i = 0; i < tuftCount; i++) {
    const t = r();
    curve.getPointAt(t, pos);
    curve.getTangentAt(t, tan);
    tan2.set(tan.z, 0, -tan.x);                             // across the road
    const side = r() < 0.5 ? -1 : 1;
    pos.addScaledVector(tan2, side * (SLAB_W / 2 + 0.05 + r() * 0.35));
    const sc = 0.6 + r() * 0.9;
    m.compose(new THREE.Vector3(pos.x, 0.12 * sc, pos.z), q.setFromAxisAngle(new THREE.Vector3(0, 1, 0), r() * 3), new THREE.Vector3(sc, sc, sc));
    tufts.setMatrixAt(i, m);
  }
  group.add(tufts);
  const line = curve.getSpacedPoints(Math.max(4, Math.ceil(total / 2)));
  return { group, line };
}
