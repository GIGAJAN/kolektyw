// The yard behind the boiler house: you walk out of the back doorway,
// across the dirt, to your car. Closed in by a concrete panel fence,
// with bare trees behind it.
import * as THREE from 'three';

// Area of the yard (the building's back wall is at z = -8).
const YARD = { minX: -8, maxX: 15, minZ: -22, maxZ: -8, fenceHeight: 2.2 };
// Three exit spots (#304), one per vehicle: only the one for state.vehicle is shown (exits.js). The models point
// along +x. The bike leans by the left fence, the van parks wider on the right; all look at the back doorway.
const TOWARD = { x: -0.5, z: -8.5 };
export const EXITS = {
  bicycle: { x: -6.2, z: -12.4, rot: 0.6, toward: TOWARD },
  lada: { x: 3, z: -15, rot: 0.15, toward: TOWARD },
  uaz: { x: 9.2, z: -16.2, rot: -0.12, toward: TOWARD },
};

export function createYard() {
  const group = new THREE.Group();
  const colliders = [];
  const { minX, maxX, minZ, maxZ, fenceHeight: fh } = YARD;

  // Ground: packed dirt with a few patches of grass.
  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(maxX - minX, maxZ - minZ),
    new THREE.MeshStandardMaterial({ color: 0x5b5443, roughness: 1 })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.set((minX + maxX) / 2, 0.001, (minZ + maxZ) / 2);
  ground.userData.acoustic = 'soil'; // acoustics (#184)
  group.add(ground);
  // The strip behind the side rooms is part of the yard too.
  const strip = ground.clone();
  strip.geometry = new THREE.PlaneGeometry(maxX - 8, 6);
  strip.position.set((8 + maxX) / 2, 0.001, -5);
  group.add(strip);
  const grass = new THREE.MeshStandardMaterial({ color: 0x4f5e34, roughness: 1 });
  for (const [x, z, r] of [[-5, -12, 1.6], [11, -19, 2.2], [-2, -20, 1.2], [12, -6, 1.4], [7, -10.5, 0.9]]) {
    const patch = new THREE.Mesh(new THREE.CircleGeometry(r, 12), grass);
    patch.rotation.x = -Math.PI / 2;
    patch.position.set(x, 0.005, z);
    patch.userData.acoustic = 'grass'; // acoustics (#184)
    group.add(patch);
  }

  // Concrete panel fence on three sides (the fourth side is the building).
  const concrete = new THREE.MeshStandardMaterial({ color: 0x8f8d84, roughness: 1 });
  const seam = new THREE.MeshStandardMaterial({ color: 0x5f5d56, roughness: 1 });
  const fence = (x0, x1, z0, z1) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, fh, z1 - z0), concrete);
    mesh.position.set((x0 + x1) / 2, fh / 2, (z0 + z1) / 2);
    group.add(mesh);
    colliders.push(new THREE.Box3().setFromObject(mesh));
    // Vertical posts every 2.5 m make it read as separate panels.
    const alongX = x1 - x0 > z1 - z0;
    const length = alongX ? x1 - x0 : z1 - z0;
    for (let s = 0; s <= length + 0.01; s += 2.5) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(0.22, fh + 0.12, 0.22), seam);
      post.position.set(alongX ? x0 + s : (x0 + x1) / 2, (fh + 0.12) / 2, alongX ? (z0 + z1) / 2 : z0 + s);
      group.add(post);
    }
  };
  fence(minX, maxX, minZ - 0.1, minZ + 0.1);       // far end
  fence(minX - 0.1, minX + 0.1, minZ, maxZ);       // left side
  fence(maxX - 0.1, maxX + 0.1, minZ, -2);         // right side, up to the side rooms

  // Bare trees behind the fence, fading into the fog.
  const bark = new THREE.MeshStandardMaterial({ color: 0x3b3326, roughness: 1 });
  const crown = new THREE.MeshStandardMaterial({ color: 0x3e4a2c, roughness: 1 });
  for (const [x, z, h] of [[-6, -25, 7], [-1, -26, 8], [5, -24.5, 6.5], [10, -26, 9], [16, -23, 7], [19, -15, 8], [18, -9, 6]]) {
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.22, h, 6), bark);
    trunk.position.set(x, h / 2, z);
    const top = new THREE.Mesh(new THREE.ConeGeometry(1.6, h * 0.55, 7), crown);
    top.position.set(x, h * 0.8, z);
    top.userData.acoustic = 'foliage'; // acoustics (#184)
    group.add(trunk, top);
  }

  // A pile of old tyres by the fence.
  const tyre = new THREE.MeshStandardMaterial({ color: 0x1a1a1a, roughness: 0.9 });
  for (let i = 0; i < 4; i++) {
    const t = new THREE.Mesh(new THREE.TorusGeometry(0.32, 0.12, 8, 16), tyre);
    t.rotation.x = Math.PI / 2;
    t.position.set(-6.4, 0.12 + i * 0.22, -20.6);
    group.add(t);
  }
  colliders.push(new THREE.Box3(new THREE.Vector3(-6.9, 0, -21.1), new THREE.Vector3(-5.9, 1, -20.1)));

  const car = new THREE.Group(); // the vehicle goes in on every enter (testBuilding.js, exits.js)
  group.add(car);

  return { group, colliders, car };
}
