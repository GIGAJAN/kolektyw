// The exit spot (#304): every raid map has three, one per vehicle: bicycle, lada, uaz. Only the one for
// the vehicle you own (state.vehicle) is shown and works; you spawn next to it. A map gives
//   spots = { bicycle: { x, z, rot, toward: { x, z } }, lada: {...}, uaz: {...} }
// (toward: where you look and walk to from the spawn) and calls parkVehicle() on every enter.
import * as THREE from 'three';
import { state } from '../state.js';
import { createVehicleModel } from './vehicleModels.js';

const SPAWN_AWAY = { bicycle: 1.5, lada: 2.8, uaz: 3.4 }; // m from the vehicle, towards `toward`

function dispose(root) {
  root.traverse((o) => {
    o.geometry?.dispose();
    for (const m of [].concat(o.material ?? [])) m.dispose();
  });
}

/**
 * Put the right vehicle into the (persistent, empty) group `car` at its spot, move `spawn` next to it and
 * fix the collider. `car` stays the "active exit" object (raidLocation.js reads its position for the ring
 * and the "Odjedź do piwnicy" prompt; guards cut you off from `car.position`).
 */
export function parkVehicle({ car, spots, spawn, colliders, id = state.vehicle }) {
  if (!spots[id]) id = 'lada';
  const s = spots[id];
  for (const child of [...car.children]) { car.remove(child); dispose(child); }
  if (car.userData.box) { // the previous vehicle's collider (a generated map has already cleared its list)
    const i = colliders.indexOf(car.userData.box);
    if (i >= 0) colliders.splice(i, 1);
    car.userData.box = null;
  }
  car.add(createVehicleModel(id));
  car.position.set(s.x, 0, s.z);
  car.rotation.y = s.rot ?? 0;
  car.updateMatrixWorld(true);
  if (id !== 'bicycle') { // a bike is thin: you walk round it, it needs no wall
    car.userData.box = new THREE.Box3().setFromObject(car);
    colliders.push(car.userData.box);
  }
  const away = SPAWN_AWAY[id];
  const dx = s.toward.x - s.x, dz = s.toward.z - s.z, len = Math.hypot(dx, dz) || 1;
  spawn.position.set(s.x + (dx / len) * away, 0, s.z + (dz / len) * away);
  spawn.lookAt.set(s.toward.x, 1.6, s.toward.z);
  return id;
}
