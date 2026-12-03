// The goods shed's rear loading dock (the lorries' side): a brick block 1.1 m high (level with
// the shed's floor) along the east wall, 2.5 m deep and 9 m long, a concrete top slab, a
// weathered timber rubbing beam along the edge with old tyre-rubber bumpers, and concrete
// steps for people at the north end. The back door opens onto it.
//
// Built in the shed's local frame (see depotWarehouse.js). Returns the meshes, the solid boxes
// (local), a floor-height function and the thin boxes guards steer round: they fence the
// dock's east and south sides, so the only way up is the steps.
import * as THREE from 'three';
import { COL, lambert, at, box, FLOOR } from './depotWarehouseParts.js';

const CONCRETE = 0x8f8d84;
const RUBBER = 0x171514;

export function createDock({ DX, brickTex, seed }) {
  const group = new THREE.Group();
  const D = { x0: DX, x1: DX + 2.5, z0: -9, z1: 0 };
  const len = D.z1 - D.z0, cx = (D.x0 + D.x1) / 2, cz = (D.z0 + D.z1) / 2;

  const t = brickTex.clone(); t.needsUpdate = true; t.repeat.set(6, 2);
  group.add(at(box(D.x1 - D.x0, FLOOR - 0.1, len, new THREE.MeshLambertMaterial({ map: t })), cx, (FLOOR - 0.1) / 2, cz));
  // the concrete slab on top, a little proud of the brick all round; cracked in two places
  const slab = box(D.x1 - D.x0 + 0.08, 0.12, len + 0.08, CONCRETE);
  group.add(at(slab, cx + 0.04, FLOOR - 0.06, cz));
  for (const z of [-6.4, -2.2]) group.add(at(box(D.x1 - D.x0, 0.004, 0.03, COL.frame), cx, FLOOR + 0.002, z));
  // the timber rubbing beam along the edge, and the rubber bumpers (cut from old tyres)
  group.add(at(box(0.16, 0.2, len, COL.plankDark), D.x1 + 0.12, FLOOR - 0.2, cz));
  for (let z = D.z0 + 1.0; z < D.z1; z += 2.2) {
    group.add(at(box(0.2, 0.45, 0.4, RUBBER), D.x1 + 0.2, FLOOR - 0.5, z));
    group.add(at(box(0.05, 0.5, 0.05, COL.iron), D.x1 + 0.3, FLOOR - 0.5, z - 0.17));
    group.add(at(box(0.05, 0.5, 0.05, COL.iron), D.x1 + 0.3, FLOOR - 0.5, z + 0.17));
  }
  // a couple of loose planks and a rusty pallet-strap on the slab
  group.add(at(box(0.18, 0.04, 1.5, COL.plank), D.x0 + 0.9, FLOOR + 0.02, -7.4));
  group.add(at(box(0.16, 0.04, 1.2, COL.plankDark), D.x0 + 1.3, FLOOR + 0.02, -7.1));

  // concrete steps up at the north end (4 risers of 0.275 m, treads 0.4 m), going up towards -z
  const S = { x0: D.x0 + 0.2, x1: D.x1 - 0.2, z1: D.z1 + 1.6, n: 4 };
  const rise = FLOOR / S.n, tread = 0.4;
  const solids = [new THREE.Box3(new THREE.Vector3(D.x0, 0, D.z0), new THREE.Vector3(D.x1, FLOOR, D.z1))];
  for (let i = 0; i < S.n; i++) {
    const z1 = S.z1 - i * tread, z0 = z1 - tread, h = rise * (i + 1);
    group.add(at(box(S.x1 - S.x0, h, tread, CONCRETE), (S.x0 + S.x1) / 2, h / 2, (z0 + z1) / 2));
    group.add(at(box(S.x1 - S.x0, 0.03, 0.03, COL.stone), (S.x0 + S.x1) / 2, h + 0.012, z1 - 0.01));   // worn nosing
    solids.push(new THREE.Box3(new THREE.Vector3(S.x0, 0, z0), new THREE.Vector3(S.x1, h, z1)));
  }
  // a rusty iron handrail on the outer side
  const rx = S.x1 + 0.05;
  for (const z of [S.z1 - 0.1, D.z1 + 0.1]) group.add(at(box(0.05, 1.0, 0.05, COL.iron), rx, z === D.z1 + 0.1 ? FLOOR + 0.5 : 0.5, z));
  const rail = box(0.04, 0.04, Math.hypot(S.z1 - 0.2 - D.z1, FLOOR), COL.iron);
  rail.position.set(rx, FLOOR / 2 + 0.95, (S.z1 - 0.1 + D.z1 + 0.1) / 2);
  rail.rotation.x = Math.atan2(FLOOR, S.z1 - D.z1 - 0.2);
  group.add(rail);

  return {
    group,
    solids,
    // Height of the dock or the steps under a local point; 0 elsewhere.
    floorAt(lx, lz) {
      if (lx >= D.x0 && lx <= D.x1 && lz >= D.z0 && lz <= D.z1) return FLOOR;
      if (lx >= S.x0 && lx <= S.x1 && lz > D.z1 && lz < S.z1) return FLOOR * (S.z1 - lz) / (S.z1 - D.z1);
      return 0;
    },
    // Thin fences for the guards' steering: the east edge and the south end. The north end
    // (the steps) stays open.
    navBoxes: [
      { x0: D.x1 - 0.2, z0: D.z0 - 0.2, x1: D.x1, z1: D.z1 },
      { x0: D.x0, z0: D.z0 - 0.2, x1: D.x1, z1: D.z0 },
    ],
  };
}
