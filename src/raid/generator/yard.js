// The yard of a generated building: packed dirt, a concrete panel fence all
// the way round, bare trees behind it, a tyre pile. Your car is parked in
// front of the entrance (the car itself is added by generatedLocation.js).
// Same look as src/raid/yard.js, but sized to fit the building.
import * as THREE from 'three';
import { GENERATOR } from '../../data/generator.js';

const FENCE_H = 2.2;

// bounds: { minX, maxX, northZ } of the fenced area (south edge is z = yardDepth).
export function buildYard({ group, colliders, rng, bounds, doorX, vaults = [] }) {
  const { minX, maxX, northZ } = bounds;
  const southZ = GENERATOR.yardDepth;

  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(maxX - minX, southZ - northZ),
    new THREE.MeshStandardMaterial({ color: 0x5b5443, roughness: 1 })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.set((minX + maxX) / 2, 0, (northZ + southZ) / 2);
  ground.userData.acoustic = 'soil'; // acoustics (#184)
  group.add(ground);

  const grass = new THREE.MeshStandardMaterial({ color: 0x4f5e34, roughness: 1 });
  for (let i = 0; i < 6; i++) {
    const patch = new THREE.Mesh(new THREE.CircleGeometry(rng.range(0.8, 2), 10), grass);
    patch.rotation.x = -Math.PI / 2;
    patch.position.set(rng.range(minX + 1, maxX - 1), 0.005, rng.range(2, southZ - 1));
    patch.userData.acoustic = 'grass'; // acoustics (#184)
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
  // The bike leans a few steps from the door on the car's side, the van takes the car's spot with a bit more room (#304).
  const bikeX = Math.min(maxX - 1.5, Math.max(minX + 1.5, doorX + side * 3.4));

  // A low plank fence somewhere in the yard (#150): walk round it, hide behind it crouched, or climb over (F).
  const LF = GENERATOR.lowFence;
  const plank = new THREE.MeshStandardMaterial({ color: 0x5a4632, roughness: 1 });
  for (let tries = 0; tries < 12; tries++) {
    const len = rng.range(LF.length[0], LF.length[1]);
    const x0 = rng.range(minX + 1, maxX - 1 - len), x1 = x0 + len, z = rng.range(2.5, southZ - 2.5);
    const near = (cx, cz, rx, rz) => x1 > cx - rx && x0 < cx + rx && Math.abs(z - cz) < rz;
    if (near(doorX, 4, 2.5, 3.5) || near(carX, 8, 3.2, 3) || near(bikeX, 6.5, 1.4, 2)) continue; // keep the door path and the exit spots free
    const box = new THREE.Box3(new THREE.Vector3(x0, 0, z - 0.08), new THREE.Vector3(x1, LF.height, z + 0.08));
    for (let x = x0 + 0.06; x < x1; x += 0.22) { // upright boards with gaps, a bit uneven
      const h = LF.height - rng.range(0, 0.12);
      const board = new THREE.Mesh(new THREE.BoxGeometry(0.14, h, 0.03), plank);
      board.position.set(x, h / 2, z);
      board.rotation.z = rng.range(-0.04, 0.04);
      group.add(board);
    }
    for (const y of [0.25, LF.height - 0.2]) { // two cross rails
      const rail = new THREE.Mesh(new THREE.BoxGeometry(len, 0.08, 0.05), plank);
      rail.position.set((x0 + x1) / 2, y, z - 0.04);
      group.add(rail);
    }
    const hit = new THREE.Mesh(new THREE.BoxGeometry(len, LF.height + 0.2, 0.5), new THREE.MeshBasicMaterial({ visible: false }));
    hit.position.set((x0 + x1) / 2, (LF.height + 0.2) / 2, z);
    group.add(hit);
    colliders.push(box);
    vaults.push({ hit, box, text: 'Przejdź przez płot' });
    break;
  }
  const rot = rng.range(-0.2, 0.2);
  const toward = { x: doorX, z: -3 };
  return {
    exits: {
      bicycle: { x: bikeX, z: 6.5, rot: rot * 3, toward },
      lada: { x: carX, z: 8, rot, toward },
      uaz: { x: carX, z: 8.8, rot, toward },
    },
  };
}
