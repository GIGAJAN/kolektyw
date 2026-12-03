// A chimney-sweep's walkway along the old shed's roof ridge, and the iron ladder up the north
// gable to it. Planks with cleats lie on the ridge cap on iron hooks; the walkway ends at the
// chimney stack. The ladder stands off the gable on brackets, past the roof's overhang, and
// lands on a little plank stage at the end of the walkway.
//
// Local frame of the shed (depotWarehouse.js). Returns meshes, solids (local) and the ladder
// in the shape ladders.js wants ({ hit, base, exit, top }; base/exit are local points).
import * as THREE from 'three';
import { COL, lambert, at, box } from './depotWarehouseParts.js';

export function createRoofWalk({ DZ, H, GABLE, DX }) {
  const group = new THREE.Group();
  const ridge = H + GABLE + 0.1 + 0.07;      // the top of the ridge cap
  const top = ridge + 0.08;                   // the top of the planks
  const W = 0.5, z0 = -7.0, z1 = DZ + 0.4;    // from the chimney (z -8) to the gable's edge
  const solids = [];

  // planks in 3 m lengths with small gaps, cleats across them, iron hooks over the ridge
  for (let z = z0; z < z1 - 0.01; z += 3.05) {
    const l = Math.min(3, z1 - z);
    group.add(at(box(W, 0.08, l, COL.plank), 0, ridge + 0.04, z + l / 2));
  }
  for (let z = z0 + 0.4; z < z1; z += 0.55) group.add(at(box(W - 0.06, 0.03, 0.06, COL.plankDark), 0, top + 0.015, z));
  const hookMat = lambert(COL.iron);
  for (let z = z0 + 1.2; z < z1; z += 3) {
    for (const s of [-1, 1]) {
      const h = box(0.04, 0.9, 0.04, hookMat);
      h.position.set(s * 0.32, ridge - 0.38, z);
      h.rotation.z = -s * 0.5;
      group.add(h);
    }
  }
  solids.push(new THREE.Box3(new THREE.Vector3(-W / 2, ridge - 0.12, z0), new THREE.Vector3(W / 2, top, z1)));

  // the landing stage at the gable end, and the ladder up to it
  const LX = -1.6, RZ = DZ + 1.1;             // ladder x; the rails' z, outside the roof's overhang
  group.add(at(box(2.2, 0.08, 0.6, COL.plank), -0.8, ridge + 0.04, DZ + 0.7));
  solids.push(new THREE.Box3(new THREE.Vector3(-1.9, ridge - 0.12, DZ + 0.4), new THREE.Vector3(0.3, top, DZ + 1.0)));
  const rail = lambert(COL.iron);
  const railTop = top + 0.9;
  for (const dx of [-0.275, 0.275]) {
    group.add(at(box(0.05, railTop, 0.05, rail), LX + dx, railTop / 2, RZ));
    // two struts from the landing stage to the gable wall's corbel
    group.add(at(box(0.05, 0.05, 0.5, rail), LX + dx, ridge - 0.05, DZ + 0.75));
  }
  for (let y = 0.5; y < top; y += 0.35) group.add(at(box(0.55, 0.04, 0.04, rail), LX, y, RZ));
  for (const y of [1.6, 3.6, 5.6]) {          // brackets back to the wall
    for (const dx of [-0.275, 0.275]) group.add(at(box(0.05, 0.05, RZ - DZ, rail), LX + dx, y, (RZ + DZ) / 2));
  }
  const hit = new THREE.Mesh(new THREE.BoxGeometry(0.8, top + 0.4, 0.4), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.set(LX, (top + 0.4) / 2, RZ + 0.1);
  group.add(hit);

  return {
    group,
    solids,
    ladder: {
      hit, top,
      base: new THREE.Vector3(LX, 0, RZ + 0.37),   // you on the rungs, just outside the rails
      exit: new THREE.Vector3(0, 0, DZ - 0.8),     // you on the planks
    },
  };
}
