// Fewer, bigger meshes for scenery that never moves. Every lamp and torch with a shadow
// draws the scene again into its shadow map each frame, so two thousand little boxes (each
// window pane, fence post, sleeper...) cost thousands of draws. Here everything static that
// looks the same (same colour, texture, shading) is baked into one mesh, in world space.
// Moving or changing things are left alone: pass them in `keep`, or mark them
// userData.noMerge (the whole subtree is skipped).
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

// Meshes that look the same can share one material: this is what "the same" means.
function lookKey(m) {
  return [m.type, m.color?.getHexString(), m.map?.uuid ?? '', m.emissive?.getHexString() ?? '', m.emissiveIntensity ?? '',
    m.flatShading, m.side, m.alphaTest, m.vertexColors, m.shadowSide, m.transparent, m.opacity, m.depthWrite, m.blending].join('|');
}

// The nearest acoustic material tag (userData.acoustic, #184) on a mesh or its parents, or ''.
// Merging keeps it: only meshes with the same tag are baked together (see below).
function acousticOf(o) {
  for (let p = o; p; p = p.parent) if (p.userData.acoustic) return p.userData.acoustic;
  return '';
}

/**
 * root: the scene (its world matrices must be up to date). keep: objects whose whole
 * subtree stays as it is. Returns how many meshes went in and how many came out.
 * opts.cell: if set (metres), meshes are merged per square of that size instead of into one
 * huge mesh, so the camera and every light's shadow camera can skip the chunks they don't see
 * (one giant mesh is always "in view" and gets drawn in full in every shadow pass).
 * opts.noCastBelow: meshes smaller than this (their longest side, m) stop casting shadows.
 */
export function mergeStatic(root, keep = [], opts = {}) {
  const { cell = 0, noCastBelow = 0 } = opts;
  const _box = new THREE.Box3(), _c = new THREE.Vector3(), _s = new THREE.Vector3();
  const skip = new Set(keep);
  const buckets = new Map();
  const visit = (o, visible) => {
    if (skip.has(o) || o.userData.noMerge) return;
    visible = visible && o.visible;
    if (o.isMesh && !o.isInstancedMesh && !o.isSkinnedMesh && visible && !Array.isArray(o.material)) {
      const g = o.geometry;
      const attrs = Object.keys(g.attributes).sort().join(',');
      if (!g.morphAttributes || Object.keys(g.morphAttributes).length === 0) {
        let chunk = '';
        if (cell || noCastBelow) {
          if (!g.boundingBox) g.computeBoundingBox();
          _box.copy(g.boundingBox).applyMatrix4(o.matrixWorld);
          _box.getSize(_s);
          const longest = Math.max(_s.x, _s.y, _s.z);
          if (noCastBelow && longest < noCastBelow) o.castShadow = false;
          if (cell) {
            _box.getCenter(_c);
            chunk = longest > cell * 1.5 ? 'long' : `${Math.floor(_c.x / cell)},${Math.floor(_c.z / cell)}`;
          }
        }
        const key = `${lookKey(o.material)}#${attrs}#${o.castShadow}${o.receiveShadow}#${chunk}#${acousticOf(o)}`;
        if (!buckets.has(key)) buckets.set(key, []);
        buckets.get(key).push(o);
      }
    }
    for (const c of [...o.children]) visit(c, visible);
  };
  root.updateMatrixWorld(true);
  visit(root, true);

  let before = 0, after = 0;
  for (const meshes of buckets.values()) {
    if (meshes.length < 2) continue;
    const geos = meshes.map((m) => {
      const g = (m.geometry.index ? m.geometry.toNonIndexed() : m.geometry.clone());
      g.clearGroups();
      for (const name of Object.keys(g.attributes)) if (!['position', 'normal', 'uv', 'color'].includes(name)) g.deleteAttribute(name);
      g.applyMatrix4(m.matrixWorld);
      return g;
    });
    const merged = mergeGeometries(geos, false);
    geos.forEach((g) => g.dispose());
    if (!merged) continue;
    const first = meshes[0];
    const big = new THREE.Mesh(merged, first.material);
    big.castShadow = first.castShadow;
    big.receiveShadow = first.receiveShadow;
    const acoustic = acousticOf(first);       // the whole bucket shares one tag (it is in the key)
    if (acoustic) big.userData.acoustic = acoustic;
    big.matrixAutoUpdate = false;               // already in world space
    big.updateMatrix();
    for (const m of meshes) m.removeFromParent();
    root.add(big);
    before += meshes.length;
    after++;
  }
  return { before, after };
}
