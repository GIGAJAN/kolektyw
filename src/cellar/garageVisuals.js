// The old bicycle leaning against the cellar's front wall (your first vehicle,
// #24). You keep it after buying a car. Simple tubes and two torus wheels in
// rust and dark steel, like the other props.
import * as THREE from 'three';
import { ROOM } from './room.js';

export function createBicycle() {
  const g = new THREE.Group();
  g.position.set(-3.3, 0, ROOM.d / 2 - 0.12); // flat against the wall, frame along x
  const rust = new THREE.MeshStandardMaterial({ color: 0x5a3a26, roughness: 0.9 });
  const steel = new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 0.6, metalness: 0.4 });
  const add = (geo, mat, x, y, z, rz = 0) => {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(x, y, z);
    m.rotation.z = rz;
    m.castShadow = m.receiveShadow = true;
    g.add(m);
  };
  const tube = (ax, ay, bx, by, r = 0.016) => {
    const len = Math.hypot(bx - ax, by - ay);
    add(new THREE.CylinderGeometry(r, r, len, 6), rust, (ax + bx) / 2, (ay + by) / 2, 0, Math.atan2(by - ay, bx - ax) - Math.PI / 2);
  };
  const R = 0.34;
  for (const x of [-0.55, 0.55]) add(new THREE.TorusGeometry(R, 0.022, 6, 20), steel, x, R, 0);
  tube(-0.55, R, -0.1, 0.35);   // rear stay
  tube(-0.1, 0.35, 0.4, 0.62);  // top tube
  tube(-0.1, 0.35, -0.1, 0.65); // seat tube
  tube(-0.1, 0.35, 0.4, 0.3);   // down tube
  tube(0.4, 0.62, 0.4, 0.3);    // head tube
  tube(0.4, 0.3, 0.55, R);      // fork
  tube(0.38, 0.62, 0.34, 0.78); // stem
  add(new THREE.BoxGeometry(0.34, 0.016, 0.016), steel, 0.34, 0.8, 0); // handlebar
  add(new THREE.BoxGeometry(0.2, 0.04, 0.06), steel, -0.12, 0.68, 0);  // saddle
  add(new THREE.BoxGeometry(0.28, 0.02, 0.12), steel, -0.68, 0.7, 0);  // rear rack
  g.rotation.z = 0.05; // leans a little
  return g;
}
