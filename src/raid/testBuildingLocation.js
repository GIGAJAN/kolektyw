// The test building as a raid location (boiler room, two side rooms with
// cables, yard with your car). The shared raid wiring is in raidLocation.js.
import * as THREE from 'three';
import { createTestBuilding } from './testBuilding.js';

export const testBuilding = {
  id: 'building',
  name: 'Budynek testowy',
  tier: 1,
  blurb: 'Kotłownia z dwoma pokoikami i podwórkiem: tu uczysz się fachu.',
  // Makes the place. Gets { camera, player, isPlaying }; hands back what is
  // special about this place (see raidLocation.js for the full list).
  create() {
    const scene = new THREE.Scene();
    const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
    scene.background = new THREE.Color(fogColor);
    scene.fog = new THREE.Fog(fogColor, 7, 26);
    scene.userData.acoustics = { default: 'concrete', ground: 'soil', outdoor: false }; // boiler room, concrete (#184)

    const building = createTestBuilding();
    scene.add(building.group);

    return {
      scene,
      colliders: building.colliders,
      pickups: building.pickups,
      onEnter: building.onEnter,
      car: building.car,
      extraction: true, // green ring at the car: walk up and press E
      // Start near the front wall, facing the boiler.
      spawn: { position: new THREE.Vector3(-0.5, 0, 5.5), lookAt: new THREE.Vector3(-1.6, 1.8, -2.5) },
      toneMapping: THREE.NoToneMapping,
    };
  },
};
