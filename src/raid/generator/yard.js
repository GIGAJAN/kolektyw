// The yard of a generated building: packed dirt, a concrete panel fence all
// the way round, bare trees behind it, a tyre pile. Your car is parked in
// front of the entrance (the car itself is added by generatedLocation.js).
// Same look as src/raid/yard.js, but sized to fit the building.
import * as THREE from 'three';
import { GENERATOR } from '../../data/generator.js';

const FENCE_H = 2.2;

// bounds: { minX, maxX, northZ } of the fenced area (south edge is z = yardDepth).
export function buildYard({ group, colliders, rng, bounds, doorX }) {
  const { minX, maxX, northZ } = bounds;
  const southZ = GENERATOR.yardDepth;

  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(maxX - minX, southZ - northZ),
    new THREE.MeshStandardMaterial({ color: 0x5b5443, roughness: 1 })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.set((minX + maxX) / 2, 0, (northZ + southZ) / 2);
  group.add(ground);

  const grass = new THREE.MeshStandardMaterial({ color: 0x4f5e34, roughness: 1 });
  for (let i = 0; i < 6; i++) {
    const patch = new THREE.Mesh(new THREE.CircleGeometry(rng.range(0.8, 2), 10), grass);
    patch.rotation.x = -Math.PI / 2;
    patch.position.set(rng.range(minX + 1, maxX - 1), 0.005, rng.range(2, southZ - 1));
    group.add(patch);
  }

  const concrete = new THREE.MeshStandardMaterial({ color: 0x8f8d84, roughness: 1 });
  const seam = new THREE.MeshStandardMaterial({ color: 0x5f5d56, roughness: 1 });
  const fence = (x0, x1, z0, z1) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, FENCE_H, z1 - z0), concrete);
    mesh.position.set((x0 + x1) / 2, FENCE_H / 2, (z0 + z1) / 2);
    group.add(mesh);
    colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, FENCE_H, z1)));
    const alongX = x1 - x0 > z1 - z0;
    const length = alongX ? x1 - x0 : z1 - z0;
    for (let s = 0; s <= length + 0.01; s += 2.5) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(0.22, FENCE_H + 0.12, 0.22), seam);
      post.position.set(alongX ? x0 + s : (x0 + x1) / 2, (FENCE_H + 0.12) / 2, alongX ? (z0 + z1) / 2 : z0 + s);
      group.add(post);
    }
  };
  fence(minX - 0.1, maxX + 0.1, northZ - 0.1, northZ + 0.1);
  fence(minX - 0.1, maxX + 0.1, southZ - 0.1, southZ + 0.1);
  fence(minX - 0.1, minX + 0.1, northZ, southZ);
  fence(maxX - 0.1, maxX + 0.1, northZ, southZ);

  // Bare trees outside the fence, fading into the fog.
  const bark = new THREE.MeshStandardMaterial({ color: 0x3b3326, roughness: 1 });
  const crown = new THREE.MeshStandardMaterial({ color: 0x3e4a2c, roughness: 1 });
  for (let i = 0; i < 10; i++) {
    const h = rng.range(6, 9);
    const side = rng.int(0, 3);
    const x = side < 2 ? rng.range(minX - 4, maxX + 4) : (side === 2 ? minX - rng.range(2, 6) : maxX + rng.range(2, 6));
    const z = side === 0 ? northZ - rng.range(2, 6) : side === 1 ? southZ + rng.range(2, 6) : rng.range(northZ, southZ);
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.22, h, 6), bark);
    trunk.position.set(x, h / 2, z);
    const top = new THREE.Mesh(new THREE.ConeGeometry(1.6, h * 0.55, 7), crown);
    top.position.set(x, h * 0.8, z);
    group.add(trunk, top);
  }

  // Tyre pile in a back corner of the yard (far from the entrance path).
  const tyre = new THREE.MeshStandardMaterial({ color: 0x1a1a1a, roughness: 0.9 });
  const tx = doorX > (minX + maxX) / 2 ? minX + 1.5 : maxX - 1.5, tz = southZ - 1.5;
  for (let i = 0; i < 4; i++) {
    const t = new THREE.Mesh(new THREE.TorusGeometry(0.32, 0.12, 8, 16), tyre);
    t.rotation.x = Math.PI / 2;
    t.position.set(tx, 0.12 + i * 0.22, tz);
    group.add(t);
  }
  colliders.push(new THREE.Box3(new THREE.Vector3(tx - 0.5, 0, tz - 0.5), new THREE.Vector3(tx + 0.5, 1, tz + 0.5)));

  // Car: 6.5 m beside the entrance path, on whichever side has room.
  let side = rng.chance(0.5) ? 1 : -1;
  const fits = (s) => doorX + s * 6.5 + 2.4 < maxX && doorX + s * 6.5 - 2.4 > minX;
  if (!fits(side)) side = -side;
  const carX = fits(side) ? doorX + side * 6.5 : doorX;
  return {
    spawn: { x: doorX, z: 5, lookX: doorX, lookZ: -3 },
    car: { x: carX, z: 8, rot: rng.range(-0.2, 0.2) },
  };
}
