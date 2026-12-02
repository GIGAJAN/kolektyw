// Small things that make the cellar feel lived in: a shelf of preserve
// jars, a stack of firewood, a crate, a stool, heating pipes and a dead bulb.
import * as THREE from 'three';
import { seededRandom } from '../testRoom/textures.js';
import { rustySteel, surfaceMaterial } from './textures.js';
import { ROOM } from './room.js';

export function createProps() {
  const g = new THREE.Group();
  const rand = seededRandom(77);
  const wood = new THREE.MeshStandardMaterial({ color: 0x5a4632, roughness: 0.9 });
  const darkWood = new THREE.MeshStandardMaterial({ color: 0x3e3022, roughness: 0.95 });
  const box = (sx, sy, sz, x, y, z, mat, ry = 0) => {
    const m = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), mat);
    m.position.set(x, y, z);
    m.rotation.y = ry;
    m.castShadow = m.receiveShadow = true;
    g.add(m);
    return m;
  };

  // Shelf against the left wall with jars of pickles and jam.
  const sx = -ROOM.w / 2 + 0.22, sz = -1.5;
  for (const dz of [-0.85, 0.85]) box(0.04, 1.9, 0.04, sx - 0.15, 0.95, sz + dz, darkWood), box(0.04, 1.9, 0.04, sx + 0.15, 0.95, sz + dz, darkWood);
  const jarColors = [0xb04a20, 0x6a7a2a, 0x8a2030, 0xc8a040, 0x5a6a30];
  for (const y of [0.35, 0.85, 1.35, 1.8]) {
    box(0.36, 0.03, 1.8, sx, y, sz, wood);
    if (y > 1.7) continue;
    for (let z = sz - 0.8; z < sz + 0.8; z += 0.13 + rand() * 0.05) {
      if (rand() < 0.2) continue;
      const h = 0.12 + rand() * 0.08;
      const jar = new THREE.Mesh(
        new THREE.CylinderGeometry(0.045, 0.045, h, 14),
        new THREE.MeshPhysicalMaterial({ color: jarColors[Math.floor(rand() * jarColors.length)], roughness: 0.15, transmission: 0.3, thickness: 0.05 })
      );
      jar.position.set(sx + (rand() - 0.5) * 0.15, y + 0.015 + h / 2, z);
      jar.castShadow = true;
      g.add(jar);
      const lid = new THREE.Mesh(new THREE.CylinderGeometry(0.047, 0.047, 0.015, 14), new THREE.MeshStandardMaterial({ color: 0xb0a890, metalness: 0.8, roughness: 0.4 }));
      lid.position.set(jar.position.x, y + 0.015 + h + 0.007, z);
      g.add(lid);
    }
  }

  // Firewood stacked near the fireplace.
  const logMat = new THREE.MeshStandardMaterial({ color: 0x6b5238, roughness: 0.95 });
  const endMat = new THREE.MeshStandardMaterial({ color: 0xb89466, roughness: 0.9 });
  for (let row = 0; row < 4; row++) {
    for (let i = 0; i < 6 - row; i++) {
      const log = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.065, 0.55, 8), [logMat, endMat, endMat]);
      log.rotation.x = Math.PI / 2;
      log.position.set(-1.9 + (i + row * 0.5) * 0.13 + (rand() - 0.5) * 0.02, 0.065 + row * 0.11, -1.4 + (rand() - 0.5) * 0.06);
      log.castShadow = log.receiveShadow = true;
      g.add(log);
    }
  }

  // Wooden crate and a stool by the fire.
  box(0.6, 0.45, 0.45, 2.6, 0.225, -3.6, wood, 0.3);
  box(0.55, 0.35, 0.4, 2.65, 0.625, -3.55, darkWood, 0.15);
  const seat = box(0.36, 0.04, 0.36, 1.2, 0.45, 1.0, wood, 0.4);
  for (const [dx, dz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
    const leg = box(0.035, 0.43, 0.035, 0, 0.215, 0, darkWood);
    leg.position.set(1.2 + dx * 0.14, 0.215, 1.0 + dz * 0.14);
  }
  seat.rotation.y = 0.4;

  // Two insulated heating pipes along the ceiling near the left wall, and a rusty one.
  const insulation = new THREE.MeshStandardMaterial({ color: 0x8c877a, roughness: 1 });
  for (const x of [-3.5, -3.2]) {
    const p = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.08, ROOM.d, 12), insulation);
    p.rotation.x = Math.PI / 2;
    p.position.set(x, ROOM.h - 0.15, 0);
    p.castShadow = true;
    g.add(p);
  }
  const rusty = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, ROOM.w, 10), surfaceMaterial(rustySteel(), { metalness: 0.6 }));
  rusty.rotation.z = Math.PI / 2;
  rusty.position.set(0, ROOM.h - 0.1, 3.8);
  rusty.castShadow = true;
  g.add(rusty);

  // A bare bulb on a cord, switched off (the power's been cut).
  const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.005, 0.005, 0.35, 4), new THREE.MeshStandardMaterial({ color: 0x111111 }));
  cord.position.set(1.5, ROOM.h - 0.175, 3);
  g.add(cord);
  const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.04, 12, 8), new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0.1, transmission: 0.8, thickness: 0.01 }));
  bulb.position.set(1.5, ROOM.h - 0.39, 3);
  g.add(bulb);

  // Old sacks slumped in the corner.
  const sack = new THREE.MeshStandardMaterial({ color: 0x7d6c4e, roughness: 1 });
  for (const [x, z, s] of [[-3.5, 4.4, 1], [-3.0, 4.5, 0.8], [-3.3, 3.9, 0.9]]) {
    const m = new THREE.Mesh(new THREE.SphereGeometry(0.28 * s, 12, 8), sack);
    m.scale.set(1, 0.75, 0.85);
    m.position.set(x, 0.2 * s, z);
    m.castShadow = m.receiveShadow = true;
    g.add(m);
  }
  // Blocks for walking: you can't pass through the shelf, firewood, crate, stool or sacks.
  const area = (x0, z0, x1, z1) => new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 1, z1));
  g.userData.colliders = [
    area(sx - 0.2, sz - 0.9, sx + 0.2, sz + 0.9), // shelf
    area(-1.98, -1.7, -1.2, -1.1), // firewood
    area(2.25, -3.95, 2.95, -3.25), // crate
    area(1.0, 0.8, 1.4, 1.2), // stool
    area(-3.8, 3.6, -2.75, 4.75), // sacks
  ];
  return g;
}
