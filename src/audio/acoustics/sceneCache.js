// The list of things in a place that sound bounces off or is muffled by, kept ready for
// fast ray tests. Built a little at a time after you enter a place (so entering doesn't
// stutter), re-scanned now and then, and watched for things that move: a door that swings
// is updated, something that keeps moving (a guard, a dog, a train) is dropped.
import * as THREE from 'three';
import { ACOUSTICS } from '../../data/acoustics.js';
import { geometryBVH, bvhCost, rayBVH, slab, inv, hit } from './bvh.js';
import { resolveMaterial, sceneAcoustics, IGNORE, MAT_TL, MAT_ID, CONCRETE } from './materials.js';

const C = ACOUSTICS.scene;
const _m = new THREE.Matrix4(), _mi = new THREE.Matrix4(), _box = new THREE.Box3(), _size = new THREE.Vector3();

// Result of the last cast.
export const castHit = { t: 0, cos: 1, mat: 0 };
export const segment = { walls: 0, tl: 0 };

// Should this object be in the cache at all? (Cheap checks only; size comes later.)
function usable(o) {
  if (!o.isMesh || o.isSkinnedMesh) return false;
  if (Object.prototype.hasOwnProperty.call(o, 'raycast')) return false; // made un-hittable on purpose (your own body)
  if ((o.layers.mask & 1) === 0) return false;
  const mats = Array.isArray(o.material) ? o.material : [o.material];
  const m = mats[0];
  if (!m || m.visible === false) return false;
  if (m.blending === THREE.AdditiveBlending) return false; // light beams, glows
  if (m.side === THREE.BackSide && m.fog === false) return false; // sky domes
  if (m.transparent && (m.opacity < 0.5 || m.depthWrite === false)) return false; // smoke, cones, decals
  if (o.morphTargetInfluences?.length) return false;
  return true;
}

// Is it in this scene and visible all the way up?
function attached(o, scene) {
  for (let p = o; p; p = p.parent) {
    if (p.visible === false) return false;
    if (p === scene) return true;
  }
  return false;
}

function createCache(scene) {
  return {
    scene,
    place: sceneAcoustics(scene),
    entries: [],             // { obj, inst, bvh, mat, inv: Float32Array(16), snap: Float32Array(16), moved, dead }
    boxes: new Float32Array(0),
    active: new Uint8Array(0),
    candT: new Float32Array(0),
    candI: new Int32Array(0),
    watch: 0,
    ready: false,
  };
}

// World matrix of an entry into _m.
function worldMatrix(e) {
  if (e.inst < 0) return _m.copy(e.obj.matrixWorld);
  e.obj.getMatrixAt(e.inst, _mi);
  return _m.multiplyMatrices(e.obj.matrixWorld, _mi);
}

// Refresh an entry's inverse matrix and world box from _m. Returns false if too small.
function placeEntry(cache, e, i) {
  _mi.copy(_m).invert();
  e.inv.set(_mi.elements);
  e.snap.set(_m.elements);
  const g = e.obj.geometry;
  if (!g.boundingBox) g.computeBoundingBox();
  _box.copy(g.boundingBox).applyMatrix4(_m);
  const b = cache.boxes, k = i * 6;
  b[k] = _box.min.x; b[k + 1] = _box.min.y; b[k + 2] = _box.min.z;
  b[k + 3] = _box.max.x; b[k + 4] = _box.max.y; b[k + 5] = _box.max.z;
  _box.getSize(_size);
  return Math.max(_size.x, _size.y, _size.z) >= C.minSize && Number.isFinite(_size.x + _size.y + _size.z);
}

// A generator that builds a cache for the scene, yielding whenever the frame's budget is used up.
// Usage: const job = buildCache(scene); each frame job.next(deadline) until done.value is the cache.
export function* buildCache(scene) {
  const cache = createCache(scene);
  const found = [];
  scene.updateMatrixWorld();
  // Things that carry a 3D sound (a guard, a dog, a radio) are left out: they move or are small,
  // and the sound's own body must not muffle it.
  const carries = (o) => { for (const c of o.children) if (c.isPositionalAudio) return true; return false; };
  const visit = (o, carried) => {
    if (o.visible === false) return;
    carried = carried || (o !== scene && carries(o));
    if (!carried && usable(o)) found.push(o);
    for (const c of o.children) visit(c, carried);
  };
  visit(scene, false);
  let deadline = yield;

  const list = [];
  for (const o of found) {
    if (performance.now() > deadline) deadline = yield;
    const cost = bvhCost(o.geometry);
    if (cost === 0 || cost > C.maxTriangles) continue;
    const bvh = geometryBVH(o.geometry, C.maxTriangles);
    if (!bvh) continue;
    const n = o.isInstancedMesh ? Math.min(o.count, C.maxInstances) : 1;
    for (let k = 0; k < n; k++) list.push({ obj: o, inst: o.isInstancedMesh ? k : -1, bvh, mat: 0, inv: new Float32Array(16), snap: new Float32Array(16), moved: 0, dead: false });
  }

  cache.boxes = new Float32Array(list.length * 6);
  const kept = [];
  for (const e of list) {
    if (performance.now() > deadline) deadline = yield;
    const i = kept.length;
    worldMatrix(e);
    if (!placeEntry(cache, e, i)) continue;
    const b = cache.boxes, k = i * 6;
    const isGround = b[k + 4] - b[k + 1] < 0.4 && (b[k + 3] - b[k]) * (b[k + 5] - b[k + 2]) > 50 && b[k + 4] < 0.5;
    e.mat = resolveMaterial(e.obj, scene, cache.place, isGround);
    if (e.mat === IGNORE) continue;
    kept.push(e);
  }
  cache.entries = kept;
  cache.boxes = cache.boxes.slice(0, kept.length * 6);
  cache.active = new Uint8Array(kept.length).fill(1);
  cache.candT = new Float32Array(kept.length);
  cache.candI = new Int32Array(kept.length);
  cache.ready = true;
  return cache;
}

// Check a few entries per frame: moved (a door) -> update; keeps moving (a guard) -> drop;
// hidden or removed -> skip for now.
export function watchCache(cache) {
  const n = cache.entries.length;
  if (!n) return;
  const steps = Math.min(n, C.watchPerFrame);
  for (let s = 0; s < steps; s++) {
    const i = cache.watch = (cache.watch + 1) % n;
    const e = cache.entries[i];
    if (e.dead) continue;
    const on = attached(e.obj, cache.scene);
    cache.active[i] = on ? 1 : 0;
    if (!on) continue;
    const m = worldMatrix(e).elements, snap = e.snap;
    let same = true;
    for (let k = 0; k < 16; k++) if (Math.abs(m[k] - snap[k]) > 1e-4) { same = false; break; }
    if (same) continue;
    if (++e.moved >= C.moverAfter) { e.dead = true; cache.active[i] = 0; continue; }
    placeEntry(cache, e, i);
  }
}

// Ray (unit direction) to the nearest surface within tMax. Returns t or -1; castHit has the details.
// Also hits an invisible ground plane at y = 0 (places without a floor mesh still get a ground).
export function castClosest(cache, ox, oy, oz, dx, dy, dz, tMax) {
  const { entries, boxes, active, candT, candI } = cache;
  const ix = inv(dx), iy = inv(dy), iz = inv(dz);
  let nc = 0;
  for (let i = 0; i < entries.length; i++) {
    if (!active[i]) continue;
    const t = slab(boxes, i * 6, ox, oy, oz, ix, iy, iz, tMax);
    if (t >= 0) { candT[nc] = t; candI[nc] = i; nc++; }
  }
  let best = tMax, mat = -1, cos = 1;
  if (dy < -1e-4 && oy > 0) { // the ground plane
    const tg = -oy / dy;
    if (tg < best) { best = tg; cos = -dy; mat = cache.place.ground ?? cache.place.def ?? (cache.place.outdoor ? MAT_ID.soil : CONCRETE); }
  }
  // Nearest boxes first; stop once the next box starts beyond the best hit.
  for (;;) {
    let pick = -1, pt = best;
    for (let c = 0; c < nc; c++) if (candT[c] < pt) { pt = candT[c]; pick = c; }
    if (pick < 0) break;
    candT[pick] = Infinity;
    const e = entries[candI[pick]], m = e.inv;
    const lx = m[0] * ox + m[4] * oy + m[8] * oz + m[12];
    const ly = m[1] * ox + m[5] * oy + m[9] * oz + m[13];
    const lz = m[2] * ox + m[6] * oy + m[10] * oz + m[14];
    const ldx = m[0] * dx + m[4] * dy + m[8] * dz;
    const ldy = m[1] * dx + m[5] * dy + m[9] * dz;
    const ldz = m[2] * dx + m[6] * dy + m[10] * dz;
    if (rayBVH(e.bvh, lx, ly, lz, ldx, ldy, ldz, 1e-4, best, false) >= 0) { best = hit.t; cos = hit.cos; mat = e.mat; }
  }
  if (mat < 0) return -1;
  castHit.t = best; castHit.cos = cos; castHit.mat = mat;
  return best;
}

// Walls crossed by the segment from (o + tMin·d) to (o + tMax·d). Fills `segment`
// (walls, summed transmission loss in dB), stopping at maxWalls.
export function castSegment(cache, ox, oy, oz, dx, dy, dz, tMin, tMax, maxWalls) {
  const { entries, boxes, active } = cache;
  const ix = inv(dx), iy = inv(dy), iz = inv(dz);
  let walls = 0, tl = 0;
  for (let i = 0; i < entries.length && walls < maxWalls; i++) {
    if (!active[i] || slab(boxes, i * 6, ox, oy, oz, ix, iy, iz, tMax) < 0) continue;
    const e = entries[i], m = e.inv;
    const lx = m[0] * ox + m[4] * oy + m[8] * oz + m[12];
    const ly = m[1] * ox + m[5] * oy + m[9] * oz + m[13];
    const lz = m[2] * ox + m[6] * oy + m[10] * oz + m[14];
    const ldx = m[0] * dx + m[4] * dy + m[8] * dz;
    const ldy = m[1] * dx + m[5] * dy + m[9] * dz;
    const ldz = m[2] * dx + m[6] * dy + m[10] * dz;
    const n = rayBVH(e.bvh, lx, ly, lz, ldx, ldy, ldz, tMin, tMax, true);
    if (!n) continue;
    // A solid wall is entered and left (2 hits); a single plane is 1. A merged mesh can hold several walls.
    const w = Math.min(Math.ceil(n / 2), maxWalls - walls);
    walls += w;
    tl += w * MAT_TL[e.mat];
  }
  segment.walls = walls; segment.tl = tl;
  return walls;
}
