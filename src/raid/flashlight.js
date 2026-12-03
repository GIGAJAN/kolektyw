// The player's flashlight: a cone of light from your eyes in the direction
// you're looking. One per raid scene (a light only shines in its own scene).
import * as THREE from 'three';
import { RAID } from '../data/raid.js';
import { flashlightLens } from './playerBody.js';

// On or off (L on a raid). One switch for the whole game: you only carry one flashlight.
let lit = true;
export const flashlightOn = () => lit;
export function setFlashlight(on) { lit = on; }
export function toggleFlashlight() { lit = !lit; return lit; }
// How far guards can see you: less when your flashlight is off (see data/raid.js).
export const sightScale = () => (lit ? 1 : RAID.darkSightScale);

export function createFlashlight(scene) {
  const light = new THREE.SpotLight(0xfff2d6, 0, 26, THREE.MathUtils.degToRad(28), 0.45, 1.4);
  scene.add(light, light.target);
  const ahead = new THREE.Vector3();
  let time = 0;

  return {
    // strength: from flashlightStrength() in raidTimer.js (0 = off).
    update(dt, camera, strength) {
      time += dt;
      camera.getWorldDirection(ahead);
      // From the flashlight in your hand (src/raid/playerBody.js); without a body, a little below and right of your eyes.
      const lens = flashlightLens();
      if (lens) light.position.copy(lens);
      else light.position.copy(camera.position).add(new THREE.Vector3(0.15, -0.25, 0).applyQuaternion(camera.quaternion));
      light.target.position.copy(camera.position).addScaledVector(ahead, 10);
      light.intensity = lit ? strength : 0;
    },
    off() { light.intensity = 0; },
    light, // the light itself (stealth.js skips it: your own lamp doesn't hide you)
    get time() { return time; },
  };
}
