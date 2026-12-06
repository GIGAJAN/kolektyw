// Loot of the new depot (#314): the same cables and the same E / F as the old depot, spots and numbers in
// src/data/depot2Loot.js. Rolled again on every enter (reroll). Plus the traction motor on its bench, always there.
// Multiplayer: spotLoot.js keeps the host-seed trick (everyone finds the same pieces); nothing else is synced yet.
import * as THREE from 'three';
import { createSpotLoot } from '../spotLoot.js';
import { finishCableModel } from '../cableModels.js';
import { motor } from './worksParts.js';
import { DEPOT2_LOOT as L } from '../../data/depot2Loot.js';

// The jackpot: worksParts.js' motor (housing, copper windings, cradle) a little bigger, one mesh per part.
function createMotorModel() {
  const inner = new THREE.Group();
  for (const { geo, color } of motor()) inner.add(new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ color, flatShading: true })));
  inner.scale.setScalar(L.motor.scale);
  const model = new THREE.Group();   // (bounds are measured with the scale, so the hit box goes on an unscaled parent)
  model.add(inner);
  finishCableModel(model, 'traction_motor');
  model.position.set(L.motor.x, L.motor.y, L.motor.z);
  model.rotation.y = L.motor.ry;
  return model;
}

// scene: where the pieces go; pickups: the place's Set; officeSpots: office.lootSpots (world coordinates).
export function createDepot2Loot({ scene, colliders, pickups, groundAt, officeSpots }) {
  const group = new THREE.Group();
  group.name = 'loot';
  scene.add(group);
  const spotLoot = createSpotLoot({ placeId: 'depot2', parent: group, pickups, colliders });
  const motorModel = createMotorModel();
  let sinceCheck = 0;

  const batches = () => L.zones.map((z) => ({
    count: z.count,
    table: z.table,
    spots: z.spots === 'office' ? officeSpots : z.spots.map((s) => ({ ...s, y: s.y ?? groundAt(s.x, s.z) })),
  }));

  // Pieces far from you are switched off (like the zones); they stay in `pickups`, but you can only reach what is near.
  function showNear(px, pz) {
    for (const m of pickups) m.visible = Math.hypot(m.position.x - px, m.position.z - pz) < L.viewRange;
  }

  return {
    group,
    /** New raid: new pieces on a random part of the spots, and the motor back on its bench. */
    reroll(px = 0, pz = 0) {
      spotLoot.reroll(batches());
      motorModel.removeFromParent();
      group.add(motorModel);
      pickups.add(motorModel);
      showNear(px, pz);
    },
    update(dt, px, pz) {
      sinceCheck += dt;
      if (sinceCheck < 0.5) return;
      sinceCheck = 0;
      showNear(px, pz);
    },
  };
}
