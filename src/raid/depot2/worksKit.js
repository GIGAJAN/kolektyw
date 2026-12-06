// Small building helpers for the repair works (#308): walls with door gaps, prism shapes (gables, sawtooth ends),
// glass strips, merged "parts" that are placed many times as instances, and hanging lamps with a fake glow.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { mat, unitBox } from './kit.js';
import { BUILD_COLORS as C } from '../../data/depot2.js';

export const WALL = 0.4; // wall thickness

/**
 * A wall as boxes around its door gaps. axis 'z': runs along z between a0..a1, thick across x (c0..c1);
 * axis 'x': runs along x, thick across z. openings: [{ a, b, top }] gaps from the floor to `top` (lintel above).
 * base: the wall stands on this height instead of the ground (h and tops are measured from it).
 */
export function wall(zone, axis, a0, a1, c0, c1, h, color, openings = [], solid = true, base = 0) {
  const put = (a, b, y0, y1) => {
    if (b - a < 0.01 || y1 - y0 < 0.01) return;
    if (axis === 'z') zone.box(c0, c1, base + y0, base + y1, a, b, color, solid);
    else zone.box(a, b, base + y0, base + y1, c0, c1, color, solid);
  };
  let from = a0;
  for (const o of [...openings].sort((p, q) => p.a - q.a)) {
    put(from, o.a, 0, h);
    put(o.a, o.b, o.top, h);
    from = o.b;
  }
  put(from, a1, 0, h);
}

/** A straight prism: polygon pts [[x, y], ...] in the x-y plane, pushed from z0 to z1 (gable ends, sawtooth ends). */
export function prism(zone, pts, z0, z1, color, cast = true) {
  const g = new THREE.ExtrudeGeometry(new THREE.Shape(pts.map(([x, y]) => new THREE.Vector2(x, y))), { depth: z1 - z0, bevelEnabled: false });
  g.translate(0, 0, z0);
  const m = new THREE.Mesh(g, mat(color));
  m.castShadow = cast;
  zone.group.add(m);
  return m;
}

/** A tilted roof slab from (xa, ya) to (xb, yb) across z0..z1 (xa < xb). */
export function slab(zone, xa, ya, xb, yb, z0, z1, color, thick = 0.25) {
  const m = zone.box(-0.5, 0.5, -0.5, 0.5, z0, z1, color, false);
  m.scale.set(Math.hypot(xb - xa, yb - ya), thick, z1 - z0);
  m.position.set((xa + xb) / 2, (ya + yb) / 2, (z0 + z1) / 2);
  m.rotation.z = Math.atan2(yb - ya, xb - xa);
  return m;
}

/** Window glass: flat dark panes sitting on a wall face. face = the wall face's coordinate on the axis across the wall. */
export function glassRow(zone, axis, face, a0, a1, y0, y1, pane, gap) {
  for (let a = a0; a + pane <= a1 + 1e-6; a += pane + gap) {
    if (axis === 'z') zone.box(face - 0.04, face + 0.04, y0, y1, a, a + pane, C.glass, false, false);
    else zone.box(a, a + pane, y0, y1, face - 0.04, face + 0.04, C.glass, false, false);
  }
}

// ---- merged parts, placed as instances (one draw for many copies) ----
const geoCache = [];
/** Box [cx, cy, cz, sx, sy, sz] list to one merged geometry. */
export function boxesGeo(list) {
  const gs = list.map(([cx, cy, cz, sx, sy, sz]) => { const g = new THREE.BoxGeometry(sx, sy, sz); g.translate(cx, cy, cz); return g; });
  const g = mergeGeometries(gs);
  geoCache.push(g);
  return g;
}
/** Cylinder along an axis ('x' | 'y' | 'z') at a centre. */
export function cylGeo(r, len, cx, cy, cz, axis = 'y', seg = 10) {
  const g = new THREE.CylinderGeometry(r, r, len, seg);
  if (axis === 'x') g.rotateZ(Math.PI / 2); else if (axis === 'z') g.rotateX(Math.PI / 2);
  g.translate(cx, cy, cz);
  return g;
}
export const merge = (gs) => mergeGeometries(gs);

/** parts: [{ geo, color }]; list: [{ x, y, z, ry }]. */
export function place(zone, parts, list, cast = false) {   // small things throw no shadow: fewer draws in every shadow pass
  for (const p of parts) zone.instances(p.geo, p.color, list, cast);
}

// ---- lamps hung from the ceiling: a glowing bowl, a cable and a soft pool of light on the floor (no real light) ----
const glowMat = new THREE.MeshBasicMaterial({ color: 0xffb86a });
const poolMat = new THREE.MeshBasicMaterial({ color: 0xffb86a, transparent: true, opacity: 0.14, depthWrite: false });
const poolGeo = new THREE.CircleGeometry(1, 16).rotateX(-Math.PI / 2);
/** list: [{ x, z, top, drop, pool }]: cable from `top` down `drop` metres. */
export function hangLamps(zone, list) {
  const heads = [], pools = [];
  for (const l of list) {
    const y = l.top - l.drop;
    zone.box(l.x - 0.02, l.x + 0.02, y, l.top, l.z - 0.02, l.z + 0.02, C.steel, false, false);
    zone.box(l.x - 0.3, l.x + 0.3, y - 0.05, y + 0.12, l.z - 0.3, l.z + 0.3, C.steel, false, false);   // cap
    heads.push({ x: l.x, y: y - 0.1, z: l.z, sx: 0.3, sy: 0.12, sz: 0.3 });
    pools.push({ x: l.x, y: (l.floor ?? 0) + 0.06, z: l.z, sx: l.pool ?? 3.4, sy: 1, sz: l.pool ?? 3.4 });
  }
  const mk = (geo, m, items) => {
    const im = new THREE.InstancedMesh(geo, m, items.length);
    const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), s = new THREE.Vector3();
    items.forEach((o, i) => im.setMatrixAt(i, m4.compose(p.set(o.x, o.y, o.z), q, s.set(o.sx, o.sy, o.sz))));
    im.computeBoundingSphere();
    im.userData.noMerge = true;
    zone.group.add(im);
  };
  if (heads.length) { mk(unitBox, glowMat, heads); mk(poolGeo, poolMat, pools); }
}
