// The three vehicles you can arrive in (state.vehicle, src/data/vehicles.js), from simple shapes:
// a rusty bicycle, the Łada (car.js) and the UAZ van. All point along +X, wheels on the floor (y = 0).
// Colours are the moodboard's own: rust #5a3a26, dark steel #2b2d27, guard green #4a4f3f.
import * as THREE from 'three';
import { createCar } from './car.js';

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...extra });

function adder(group) {
  return (geo, material, x, y, z, rot) => {
    const mesh = new THREE.Mesh(geo, material);
    mesh.position.set(x, y, z);
    if (rot) mesh.rotation.set(...rot);
    group.add(mesh);
    return mesh;
  };
}

// A thin tube between two points (the frame).
function tube(group, material, a, b, r = 0.022) {
  const from = new THREE.Vector3(...a), to = new THREE.Vector3(...b);
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(r, r, from.distanceTo(to), 6), material);
  mesh.position.copy(from).add(to).multiplyScalar(0.5);
  mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), to.sub(from).normalize());
  group.add(mesh);
}

// The old bicycle with a rear rack, standing on its kickstand (leaning a little).
export function createBike() {
  const bike = new THREE.Group();
  const lean = new THREE.Group(); // tilts the whole bike a few degrees
  lean.rotation.x = 0.12;
  bike.add(lean);
  const add = adder(lean);
  const rust = mat(0x5a3a26), steel = mat(0x2b2d27), rubber = mat(0x141414, { roughness: 0.95 });
  for (const x of [-0.58, 0.58]) { // wheels: a tyre ring and a thin hub
    add(new THREE.TorusGeometry(0.34, 0.03, 6, 16), rubber, x, 0.36, 0);
    add(new THREE.CylinderGeometry(0.03, 0.03, 0.08, 6), steel, x, 0.36, 0, [Math.PI / 2, 0, 0]);
  }
  // Frame: seat tube, top tube, down tube, stays.
  tube(lean, rust, [-0.58, 0.36, 0], [-0.12, 0.78, 0]);
  tube(lean, rust, [-0.12, 0.78, 0], [0.42, 0.78, 0]);
  tube(lean, rust, [-0.12, 0.78, 0], [0.0, 0.34, 0]);
  tube(lean, rust, [0.0, 0.34, 0], [0.42, 0.78, 0]);
  tube(lean, rust, [0.0, 0.34, 0], [-0.58, 0.36, 0]);
  tube(lean, steel, [0.42, 0.78, 0], [0.58, 0.36, 0]);                  // fork
  add(new THREE.BoxGeometry(0.06, 0.04, 0.5), steel, 0.42, 0.88, 0);    // handlebar
  add(new THREE.BoxGeometry(0.18, 0.05, 0.1), steel, -0.14, 0.86, 0);   // saddle
  add(new THREE.BoxGeometry(0.4, 0.03, 0.2), steel, -0.7, 0.62, 0);     // rear rack
  // An invisible box so the "Odjedź" prompt is easy to aim at (thin tubes are hard to hit); it doesn't block aiming at cables.
  add(new THREE.BoxGeometry(1.9, 1.0, 0.5), new THREE.MeshBasicMaterial({ visible: false, depthWrite: false }), 0, 0.5, 0);
  return bike;
}

// UAZ-452 "bukhanka": a boxy military van, taller and wider than the Łada, with a spare wheel on the back.
export function createUaz() {
  const van = new THREE.Group();
  const add = adder(van);
  const paint = mat(0x4a4f3f, { roughness: 0.7 }), dark = mat(0x2b2d27, { roughness: 0.9 });
  const glass = mat(0x1e2a30, { roughness: 0.2, metalness: 0.3 }), rubber = mat(0x141414, { roughness: 0.95 });
  const rust = mat(0x5a3a26, { roughness: 0.9 }), chrome = mat(0x9a9d9e, { roughness: 0.4, metalness: 0.6 });
  add(new THREE.BoxGeometry(4.4, 1.0, 1.9), paint, 0, 0.9, 0);          // body
  add(new THREE.BoxGeometry(3.4, 0.95, 1.86), paint, -0.35, 1.85, 0);   // box roof
  add(new THREE.BoxGeometry(1.0, 0.5, 1.88), glass, 1.1, 1.9, 0);       // windscreen end
  add(new THREE.BoxGeometry(2.0, 0.4, 1.9), glass, -0.7, 1.95, 0);      // side windows
  add(new THREE.BoxGeometry(0.14, 0.2, 1.96), dark, 2.22, 0.5, 0);      // bumpers
  add(new THREE.BoxGeometry(0.14, 0.2, 1.96), dark, -2.22, 0.5, 0);
  add(new THREE.BoxGeometry(0.5, 0.3, 0.02), rust, 0.3, 0.85, 0.96);    // rust patch on the door
  for (const z of [-0.7, 0.7]) add(new THREE.BoxGeometry(0.06, 0.18, 0.3), mat(0xf2ecd0, { emissive: 0x2a2618 }), 2.2, 0.95, z);
  add(new THREE.CylinderGeometry(0.4, 0.4, 0.22, 12), rubber, -2.3, 1.0, 0, [0, 0, Math.PI / 2]); // spare wheel on the back
  for (const x of [-1.4, 1.4]) for (const z of [-0.95, 0.95]) {
    add(new THREE.CylinderGeometry(0.4, 0.4, 0.3, 14), rubber, x, 0.4, z, [Math.PI / 2, 0, 0]);
    add(new THREE.CylinderGeometry(0.16, 0.16, 0.32, 8), chrome, x, 0.4, z, [Math.PI / 2, 0, 0]);
  }
  return van;
}

// What stands at the exit for each vehicle id (src/data/vehicles.js).
export function createVehicleModel(id) {
  if (id === 'bicycle') return createBike();
  if (id === 'uaz') return createUaz();
  return createCar();
}
