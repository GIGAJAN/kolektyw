// Test room: an abandoned brick boiler house. Whitewashed brick walls,
// dark wooden ceiling beams, rubble on the floor and green daylight
// coming in through a doorway at the back.
import * as THREE from 'three';
import { makeBrickTexture, brickMaterial, seededRandom } from './textures.js';
import { createBoiler } from './boiler.js';

const ROOM = { width: 16, depth: 16, height: 5, wall: 0.3 };
const DOOR = { x: 3, width: 3, height: 3.2 }; // opening in the back wall
export const SIDE_DOOR = { z: 5.5, width: 1.6, height: 2.4 }; // opening in the right wall

export function createBoilerRoom() {
  const room = new THREE.Group();
  const { width: w, depth: d, height: h, wall: t } = ROOM;

  const whitewash = makeBrickTexture({
    colors: ['#cfcbb8', '#d8d4c2', '#c4c0aa', '#bdb9a2', '#d2cdb6', '#c9c09a'],
    mortar: '#aaa693', grime: 90, seed: 3,
  });
  const solids = []; // things the player can't walk through
  const addWall = (sx, sy, sz, x, y, z) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), brickMaterial(whitewash, Math.max(sx, sz), sy));
    mesh.position.set(x, y, z);
    room.add(mesh);
    solids.push(mesh);
  };

  // Floor and ceiling
  const floor = new THREE.Mesh(
    new THREE.BoxGeometry(w, 0.2, d),
    new THREE.MeshStandardMaterial({ color: 0x9a968a, roughness: 1 })
  );
  floor.position.y = -0.1;
  room.add(floor);
  const wood = new THREE.MeshStandardMaterial({ color: 0x3b3128, roughness: 1 });
  const ceiling = new THREE.Mesh(
    new THREE.BoxGeometry(w, 0.15, d),
    new THREE.MeshStandardMaterial({ color: 0x2a241e, roughness: 1 })
  );
  ceiling.position.y = h + 0.075;
  room.add(ceiling);
  for (const z of [-6, -2.5, 1, 4.5]) {
    const beam = new THREE.Mesh(new THREE.BoxGeometry(w, 0.4, 0.3), wood);
    beam.position.set(0, h - 0.2, z);
    room.add(beam);
  }
  const mainBeam = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.55, d), wood);
  mainBeam.position.set(DOOR.x, h - 0.35, 0);
  room.add(mainBeam);

  // Outer walls; the back wall is built in three pieces around the doorway.
  addWall(t, h, d, -w / 2, h / 2, 0);
  // Right wall has a doorway into the side rooms (built in src/raid/annexRooms.js).
  const sideA = SIDE_DOOR.z - SIDE_DOOR.width / 2, sideB = SIDE_DOOR.z + SIDE_DOOR.width / 2;
  addWall(t, h, sideA + d / 2, w / 2, h / 2, (-d / 2 + sideA) / 2);
  addWall(t, h, d / 2 - sideB, w / 2, h / 2, (sideB + d / 2) / 2);
  addWall(t, h - SIDE_DOOR.height, SIDE_DOOR.width, w / 2, (h + SIDE_DOOR.height) / 2, SIDE_DOOR.z);
  addWall(w, h, t, 0, h / 2, d / 2);
  const doorLeft = DOOR.x - DOOR.width / 2, doorRight = DOOR.x + DOOR.width / 2;
  addWall(doorLeft + w / 2, h, t, (-w / 2 + doorLeft) / 2, h / 2, -d / 2);
  addWall(w / 2 - doorRight, h, t, (doorRight + w / 2) / 2, h / 2, -d / 2);
  addWall(DOOR.width, h - DOOR.height, t, DOOR.x, (h + DOOR.height) / 2, -d / 2);

  // Low partition wall on the right, with pipes along it.
  addWall(0.3, 2.4, 8, 5.2, 1.2, -2);
  addPipes(room);

  addOutsideGlow(room, d);
  addWallPanels(room, w);
  addRubble(room, w, d);
  addDeadLamp(room, h);

  const boiler = createBoiler();
  boiler.position.set(-1.8, 0, -3.5);
  room.add(boiler);
  solids.push(boiler);

  // Collision boxes for walking. The doorway gets an invisible barrier just
  // outside it: you can step into the opening but not walk out into the "trees".
  room.updateMatrixWorld(true);
  room.userData.colliders = solids.map((obj) => new THREE.Box3().setFromObject(obj));
  room.userData.colliders.push(new THREE.Box3(
    new THREE.Vector3(doorLeft, 0, -d / 2 - 1.5),
    new THREE.Vector3(doorRight, DOOR.height, -d / 2 - 0.4)
  ));

  // Lighting: soft grey fill from everywhere, greenish daylight from the doorway.
  room.add(new THREE.HemisphereLight(0xc4cab8, 0x4a453b, 1.6));
  // Soft bounce light in front of the boiler so its bricks read as pale yellow, not brown.
  const bounce = new THREE.PointLight(0xf0ead8, 18, 12, 1.5);
  bounce.position.set(-1.8, 3, 2);
  room.add(bounce);
  const daylight = new THREE.PointLight(0xdff0c8, 40, 20, 1.4);
  daylight.position.set(DOOR.x, 2.5, -d / 2 + 0.8);
  room.add(daylight);
  const sun = new THREE.DirectionalLight(0xe6efd6, 0.5);
  sun.position.set(DOOR.x, 4, -12);
  room.add(sun);

  return room;
}

// Bright green "outside" behind the doorway: trees seen through the opening.
function addOutsideGlow(room, depth) {
  const outside = new THREE.Mesh(
    new THREE.PlaneGeometry(DOOR.width + 2, DOOR.height + 1.5),
    new THREE.MeshBasicMaterial({ color: 0x9cc46a, fog: false })
  );
  outside.position.set(DOOR.x, DOOR.height / 2, -depth / 2 - 1.2);
  room.add(outside);
  const trunk = new THREE.MeshBasicMaterial({ color: 0x4d5a33, fog: false });
  for (const [x, wide] of [[DOOR.x - 0.7, 0.18], [DOOR.x + 0.9, 0.12]]) {
    const tree = new THREE.Mesh(new THREE.PlaneGeometry(wide, DOOR.height + 1.5), trunk);
    tree.position.set(x, DOOR.height / 2, -depth / 2 - 1.1);
    room.add(tree);
  }
}

function addPipes(room) {
  const rust = new THREE.MeshStandardMaterial({ color: 0x4a3326, roughness: 0.7, metalness: 0.5 });
  for (const z of [-4.5, -1.2, 1.4]) {
    const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, 4.6, 10), rust);
    pipe.position.set(4.95, 2.3, z);
    room.add(pipe);
  }
  const along = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.08, 8, 10), rust);
  along.rotation.x = Math.PI / 2;
  along.position.set(5.2, 2.6, -2);
  room.add(along);
}

// Two dark metal boxes on the left wall (old switchboards).
function addWallPanels(room, width) {
  const metal = new THREE.MeshStandardMaterial({ color: 0x2f3631, roughness: 0.6, metalness: 0.5 });
  for (const z of [-5.5, -4]) {
    const panel = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.8, 1.0), metal);
    panel.position.set(-width / 2 + 0.2, 1.9, z);
    panel.rotation.x = z === -5.5 ? 0.1 : 0; // one hangs crooked
    room.add(panel);
  }
}

// Broken plaster and bricks scattered on the floor, the same every time.
function addRubble(room, width, depth) {
  const rand = seededRandom(42);
  const mats = [0xb5b1a3, 0xc9c5b5, 0x8d8a80, 0xb9865e, 0xd2cebf].map(
    (color) => new THREE.MeshStandardMaterial({ color, roughness: 1 })
  );
  const isInsideBoiler = (x, z) => x > -4.4 && x < 0.8 && z > -5.8 && z < -1.2;
  for (let i = 0; i < 260; i++) {
    // Pull pieces towards the boiler so it looks like it crumbled.
    const x = -1.8 + (rand() - 0.5) * (rand() < 0.6 ? 8 : width - 1);
    const z = -3 + (rand() - 0.5) * (rand() < 0.6 ? 8 : depth - 1);
    if (isInsideBoiler(x, z) || Math.abs(x) > width / 2 - 0.4 || Math.abs(z) > depth / 2 - 0.4) continue;
    const size = 0.05 + rand() * rand() * 0.35;
    const piece = new THREE.Mesh(
      new THREE.BoxGeometry(size * (1 + rand()), size * 0.4, size * (1 + rand())),
      mats[Math.floor(rand() * mats.length)]
    );
    piece.position.set(x, size * 0.2, z);
    piece.rotation.set((rand() - 0.5) * 0.4, rand() * Math.PI, (rand() - 0.5) * 0.4);
    room.add(piece);
  }
}

// A lamp shade hanging from the ceiling with no bulb left in it.
function addDeadLamp(room, height) {
  const metal = new THREE.MeshStandardMaterial({ color: 0x3d3f3a, roughness: 0.6, metalness: 0.5 });
  const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.01, 0.01, 0.8, 4), metal);
  cord.position.set(1.5, height - 0.4, 2.5);
  room.add(cord);
  const shade = new THREE.Mesh(new THREE.ConeGeometry(0.3, 0.2, 16, 1, true), metal);
  shade.material.side = THREE.DoubleSide;
  shade.position.set(1.5, height - 0.85, 2.5);
  room.add(shade);
}
