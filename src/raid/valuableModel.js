// A small valuable (medal, watch, coins, spoons) lying on the floor: a tiny
// tarnished brass box with a glint. Generic on purpose; one look for all of them.
import * as THREE from 'three';

export function createValuableModel(itemId) {
  const model = new THREE.Group();
  model.userData.itemId = itemId;
  const body = new THREE.Mesh(
    new THREE.BoxGeometry(0.16, 0.05, 0.1),
    new THREE.MeshStandardMaterial({ color: 0xe0b25a, metalness: 0.8, roughness: 0.35, emissive: 0x000000 })
  );
  body.position.y = 0.025;
  body.rotation.y = 0.5;
  model.add(body);
  // Bigger, invisible box so it is easy to aim at (the pickup system raycasts it).
  const hit = new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.2, 0.3), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.y = 0.1;
  model.add(hit);
  return model;
}
