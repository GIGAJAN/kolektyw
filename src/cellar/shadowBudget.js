// Shadow budget for the cellar (#362): tiny parts (rivets, handles, bolts, coils)
// don't cast shadows, because nobody sees a 10 cm shadow but the shadow pass pays for every mesh.
// They still RECEIVE shadows, so the look stays the same.
import * as THREE from 'three';

export const SMALL_SHADOW_SIZE = 0.15; // metres: largest side of the world bounding box
const box = new THREE.Box3();
const size = new THREE.Vector3();

export function dropSmallShadows(object) {
  object.updateWorldMatrix(true, true); // bounding boxes need up-to-date world matrices
  object.traverse((m) => {
    if (!m.isMesh || !m.castShadow) return;
    box.setFromObject(m).getSize(size);
    if (Math.max(size.x, size.y, size.z) < SMALL_SHADOW_SIZE) m.castShadow = false;
  });
}
