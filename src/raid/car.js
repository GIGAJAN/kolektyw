// Your car, parked in the yard: a boxy old Soviet-style sedan made of simple shapes.
// Look at it and press E to drive home (see main.js).
import * as THREE from 'three';

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.7, ...extra });

export function createCar() {
  const car = new THREE.Group();
  const paint = mat(0x8a3b2e, { roughness: 0.55 });  // faded red
  const glass = mat(0x1e2a30, { roughness: 0.2, metalness: 0.3 });
  const rubber = mat(0x141414, { roughness: 0.9 });
  const chrome = mat(0x9a9d9e, { roughness: 0.35, metalness: 0.7 });
  const rust = mat(0x5a3a26, { roughness: 0.9 });

  const add = (geo, material, x, y, z) => {
    const mesh = new THREE.Mesh(geo, material);
    mesh.position.set(x, y, z);
    car.add(mesh);
    return mesh;
  };

  // Body (long box) and cabin (smaller box on top), with dark windows on all sides.
  add(new THREE.BoxGeometry(4.1, 0.62, 1.66), paint, 0, 0.62, 0);
  add(new THREE.BoxGeometry(2.1, 0.58, 1.5), paint, -0.15, 1.22, 0);
  add(new THREE.BoxGeometry(1.7, 0.42, 1.52), glass, -0.15, 1.24, 0);   // side windows
  add(new THREE.BoxGeometry(2.12, 0.42, 1.3), glass, -0.15, 1.24, 0);   // front + back windows

  // Bumpers, lights and a rust patch on the door.
  add(new THREE.BoxGeometry(0.12, 0.16, 1.7), chrome, 2.08, 0.42, 0);
  add(new THREE.BoxGeometry(0.12, 0.16, 1.7), chrome, -2.08, 0.42, 0);
  for (const z of [-0.6, 0.6]) {
    add(new THREE.BoxGeometry(0.05, 0.16, 0.34), mat(0xf2ecd0, { emissive: 0x2a2618 }), 2.06, 0.7, z);
    add(new THREE.BoxGeometry(0.05, 0.14, 0.3), mat(0x7a1a14), -2.06, 0.72, z);
  }
  add(new THREE.BoxGeometry(0.5, 0.18, 0.02), rust, 0.2, 0.5, 0.835);

  // Wheels.
  for (const x of [-1.3, 1.3]) {
    for (const z of [-0.78, 0.78]) {
      const wheel = add(new THREE.CylinderGeometry(0.31, 0.31, 0.22, 16), rubber, x, 0.31, z);
      wheel.rotation.x = Math.PI / 2;
      const hub = add(new THREE.CylinderGeometry(0.14, 0.14, 0.24, 10), chrome, x, 0.31, z);
      hub.rotation.x = Math.PI / 2;
    }
  }
  return car;
}
