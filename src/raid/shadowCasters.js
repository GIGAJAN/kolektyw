// Light doesn't go through walls, but only meshes with castShadow stop a shadow-casting light
// (your flashlight, lamps, guards' torches). The depot sets this up itself; the other raid places
// (generated buildings, annexes...) never did, so the beam lit the rooms behind every wall.
// Run once per place when you enter (a generated building is built anew then).
import * as THREE from 'three';
import { SHADOW_CASTER_MIN_SIZE } from '../data/flashlight.js';

const _box = new THREE.Box3(), _size = new THREE.Vector3();

export function markShadowCasters(root) {
  root.updateMatrixWorld(true);
  root.traverse((o) => {
    if (!o.isMesh || o.isInstancedMesh || o.isSkinnedMesh || !o.visible || o.userData.noShadow) return;
    const mats = Array.isArray(o.material) ? o.material : [o.material];
    // Unlit or see-through things (beams, glow, glass, stains) neither block light nor take shadows.
    if (mats.some((m) => !m || m.transparent || m.isMeshBasicMaterial)) return;
    o.receiveShadow = true;
    for (const m of mats) m.shadowSide = THREE.DoubleSide; // one-sided wall planes still block
    if (o.castShadow) return;
    const g = o.geometry;
    if (!g.boundingBox) g.computeBoundingBox();
    _box.copy(g.boundingBox).applyMatrix4(o.matrixWorld).getSize(_size);
    // Walls, floors, doors and big props: by the longest side, so a thin wall still counts.
    if (Math.max(_size.x, _size.y, _size.z) >= SHADOW_CASTER_MIN_SIZE) o.castShadow = true;
  });
}
