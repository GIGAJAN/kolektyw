// The test building as a raid location (boiler room, two side rooms with
// cables, yard with your car). The shared raid wiring is in raidLocation.js.
import { TORCH_TONE } from '../data/flashlight.js';
import * as THREE from 'three';
import { createTestBuilding } from './testBuilding.js';
import { attachSky } from '../world/sky.js'; // sky, weather, moon (#206)

export const testBuilding = {
  id: 'building',
  name: 'Budynek testowy',
  tier: 1,
  blurb: 'Kotłownia z dwoma pokoikami i podwórkiem: tu uczysz się fachu.',
  // Makes the place. Gets { camera, player, isPlaying }; hands back what is
  // special about this place (see raidLocation.js for the full list).
  create(ctx) {
    const scene = new THREE.Scene();
    const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
    scene.background = new THREE.Color(fogColor);
    scene.fog = new THREE.Fog(fogColor, 7, 26);
    scene.userData.acoustics = { default: 'concrete', ground: 'soil', outdoor: false }; // boiler room, concrete (#184)

    const sky = ctx ? attachSky(scene, { camera: ctx.camera, stealth: true, fill: false, fogDay: 0.35 }) : null; // the yard's sky; the boiler room keeps its own light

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
      toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure, // soft highlights (#273)
      update(dt) { sky?.update(dt); },
    };
  },
};
