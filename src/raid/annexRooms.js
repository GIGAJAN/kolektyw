// Two small side rooms next to the boiler house: an office/workshop and a
// storeroom. Soviet-style paint: green lower half, off-white upper half.
import * as THREE from 'three';

const T = 0.2;      // wall thickness
const H = 3;        // ceiling height
const PAINT_LINE = 1.4;
const AREA = { minX: 8, maxX: 15, minZ: -2, maxZ: 8, splitZ: 3 }; // splitZ = wall between the two rooms
const INNER_DOOR = { x: 11.5, width: 1.2, height: 2.2 };

export function createAnnex() {
  const group = new THREE.Group();
  const colliders = [];
  const mats = {
    green: new THREE.MeshStandardMaterial({ color: 0x4f6b55, roughness: 0.9 }),
    white: new THREE.MeshStandardMaterial({ color: 0xc9c6b6, roughness: 1 }),
    floor: new THREE.MeshStandardMaterial({ color: 0x6e6a60, roughness: 1 }),
    ceiling: new THREE.MeshStandardMaterial({ color: 0x8a877e, roughness: 1 }),
    wood: new THREE.MeshStandardMaterial({ color: 0x5c4630, roughness: 0.9 }),
    metal: new THREE.MeshStandardMaterial({ color: 0x3e443f, roughness: 0.6, metalness: 0.5 }),
  };

  // A box between two corners; solid ones also go into the collision list.
  const box = (x0, x1, y0, y1, z0, z1, mat, solid = true) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0), mat);
    mesh.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    group.add(mesh);
    if (solid) colliders.push(new THREE.Box3().setFromObject(mesh));
    return mesh;
  };
  // Wall painted green up to PAINT_LINE and off-white above it.
  const wall = (x0, x1, z0, z1, y0 = 0, y1 = H) => {
    if (y0 < PAINT_LINE) box(x0, x1, y0, Math.min(PAINT_LINE, y1), z0, z1, mats.green);
    if (y1 > PAINT_LINE) box(x0, x1, Math.max(PAINT_LINE, y0), y1, z0, z1, mats.white, y0 < 2);
  };

  const { minX, maxX, minZ, maxZ, splitZ } = AREA;
  box(minX, maxX, -0.2, 0, minZ, maxZ, mats.floor, false);
  box(minX, maxX, H, H + 0.15, minZ, maxZ, mats.ceiling, false);

  wall(maxX - T / 2, maxX + T / 2, minZ, maxZ);           // far wall
  wall(minX, maxX, maxZ - T / 2, maxZ + T / 2);           // front wall
  wall(minX, maxX, minZ - T / 2, minZ + T / 2);           // back wall
  const doorA = INNER_DOOR.x - INNER_DOOR.width / 2, doorB = INNER_DOOR.x + INNER_DOOR.width / 2;
  wall(minX, doorA, splitZ - T / 2, splitZ + T / 2);      // wall between the rooms...
  wall(doorB, maxX, splitZ - T / 2, splitZ + T / 2);
  wall(doorA, doorB, splitZ - T / 2, splitZ + T / 2, INNER_DOOR.height, H); // ...and above its door

  // Office: an old desk. Storeroom: a metal shelf.
  box(12.2, 13.8, 0, 0.8, 6, 7.2, mats.wood);
  for (const z of [-0.5, 2]) box(14.3, 14.8, 0, 2, z - 0.03, z + 0.03, mats.metal); // shelf sides
  for (const y of [0.1, 1.0, 1.9]) box(14.3, 14.8, y, y + 0.04, -0.5, 2, mats.metal); // shelf boards

  // A cold fluorescent tube in each room.
  for (const z of [(splitZ + maxZ) / 2, (minZ + splitZ) / 2]) {
    const tube = new THREE.Mesh(
      new THREE.BoxGeometry(1.2, 0.05, 0.08),
      new THREE.MeshBasicMaterial({ color: 0xe8f0ff })
    );
    tube.position.set(INNER_DOOR.x, H - 0.05, z);
    group.add(tube);
    const light = new THREE.PointLight(0xdfe8ff, 8, 9, 1.5);
    light.position.set(INNER_DOOR.x, H - 0.3, z);
    group.add(light);
  }

  return { group, colliders };
}
