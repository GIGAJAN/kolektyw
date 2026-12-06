// The warehouse yard zone (#311): fenced yard east of the middle, the existing warehouse turned so its loading dock
// faces the goods track, the boiler house (grey box) with its coal heap, and two coal wagons on the goods track.
import * as THREE from 'three';
import { createZone, fenceRun } from './kit.js';
import { addLamps } from './lamps.js';
import { placeWagons } from './rollingStock.js';
import { createWarehouse } from '../depotWarehouse.js';
import { createCoalHeap } from '../depotCoal.js';
import { PLACES as P, STANDING, TRACKS as T, BUILD_COLORS as C } from '../../data/depot2.js';

// The old warehouse's track side is its west face; turn it a quarter so that face looks south, onto the goods track.
function turnedWarehouse(zone, colliders, W) {
  const w = createWarehouse();
  w.place(0, 0);
  w.group.updateMatrixWorld(true);
  const bb = new THREE.Box3().setFromObject(w.group);
  const rot = (b) => new THREE.Box3(new THREE.Vector3(-b.max.z, b.min.y, b.min.x), new THREE.Vector3(-b.min.z, b.max.y, b.max.x)); // (x, z) -> (-z, x)
  const nb = rot(bb);
  const dx = W.x0 - nb.min.x, dz = (T.goodsZ + 1.9) - nb.min.z;      // dock edge 1.9 m from the goods track centre
  w.group.rotation.y = -Math.PI / 2;
  w.group.position.set(dx, 0, dz);
  zone.group.add(w.group);
  for (const b of w.colliders) {
    const r = rot(b);
    r.min.x += dx; r.max.x += dx; r.min.z += dz; r.max.z += dz;
    colliders.push(r);
  }
  return { size: nb.getSize(new THREE.Vector3()), min: nb.min.clone().add(new THREE.Vector3(dx, 0, dz)) };
}

export function createWarehouseYard({ scene, colliders }) {
  const F = P.yardFence, W = P.warehouse;
  const zone = createZone('warehouseYard', { x0: F.x0 - 2, x1: 102, z0: 8, z1: F.z1 + 2 }, colliders);
  scene.add(zone.group);

  // Fence, open to the south (the tracks): west with a gate at the z 32 road, east and north with a hole each.
  fenceRun(zone, F.x0, F.z0, F.x0, F.z1, [[14.5, 19.5]]);   // z 29.5..34.5
  fenceRun(zone, F.x0, F.z1, F.x1, F.z1, [[17, 21]]);       // north, a hole at x 40
  fenceRun(zone, F.x1, F.z1, F.x1, F.z0 + 10, [[F.z1 - 42, F.z1 - 38]]); // east, a hole at z 40

  let info = null;
  try { info = turnedWarehouse(zone, colliders, W); } catch (e) { // too entangled: a grey box of the same size instead
    console.warn('depot2: warehouse model failed, using a grey box', e);
    zone.box(W.x0, W.x1, 0, W.h, W.z0, W.z1, C.brick, true);
    zone.box(W.x0 - 0.3, W.x1 + 0.3, W.h, W.h + 0.3, W.z0 - 0.3, W.z1 + 0.3, C.tar);
    zone.box(W.x0, W.x1, 0, 1.0, T.goodsZ + 1.9, W.z0, C.concrete, true);
  }

  const b = P.boiler;
  zone.box(b.x - b.w / 2, b.x + b.w / 2, 0, b.h, b.z - b.d / 2, b.z + b.d / 2, C.brick, true);
  zone.box(b.x - b.w / 2 - 0.3, b.x + b.w / 2 + 0.3, b.h, b.h + 0.3, b.z - b.d / 2 - 0.3, b.z + b.d / 2 + 0.3, C.tar);
  zone.box(b.x + 2, b.x + 3, b.h, 11, b.z - 0.5, b.z + 0.5, C.rust, true);   // the chimney
  const heap = createCoalHeap();
  heap.position.set(P.coalHeap.x, 0, P.coalHeap.z);
  zone.group.add(heap);
  heap.updateMatrixWorld(true);
  colliders.push(new THREE.Box3().setFromObject(heap).expandByScalar(-0.3));

  placeWagons(zone, STANDING.coalWagons.centresX.map((x) => ({ kind: 'coal', x, z: T.goodsZ })));
  addLamps(zone, [{ x: 30, z: 30 }, { x: 52, z: 30 }, { x: 58, z: 66 }], { height: 4.5, pool: 3.6 });
  zone.bake();
  return { zone, warehouse: info };
}
