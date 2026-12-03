// The player's flashlight: a cone of light from your eyes in the direction
// you're looking. One per raid scene (a light only shines in its own scene).
import * as THREE from 'three';
import { RAID } from '../data/raid.js';
import { flashlightLens } from './playerBody.js';
import { hasHeadlamp, currentLamp, currentFilter } from './lightGear.js';

// On or off (L on a raid). One switch for the whole game: you only carry one flashlight.
let lit = true;
export const flashlightOn = () => lit;
export function setFlashlight(on) { lit = on; }
export function toggleFlashlight() { lit = !lit; return lit; }
// How far guards can see you: less when your flashlight is off (see data/raid.js).
export const sightScale = () => (lit ? 1 : RAID.darkSightScale);
// Your gear (src/raid/lightGear.js): how fast it eats the battery, and how much your light gives you away.
export const batteryDrain = () => currentLamp().drain;
export const lightGivesAway = () => currentFilter().seen;

const _up = new THREE.Vector3();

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
      // The headlamp shines from your forehead, exactly where you look; a hand flashlight from the lens
      // in your hand (src/raid/playerBody.js), or a little below and right of your eyes without a body.
      const lamp = currentLamp(), filter = currentFilter();
      const lens = flashlightLens();
      if (hasHeadlamp()) light.position.copy(camera.position).add(_up.set(0, 0.1, -0.05).applyQuaternion(camera.quaternion));
      else if (lens) light.position.copy(lens);
      else light.position.copy(camera.position).add(new THREE.Vector3(0.15, -0.25, 0).applyQuaternion(camera.quaternion));
      light.target.position.copy(camera.position).addScaledVector(ahead, 10);
      light.color.setHex(filter.color);
      light.distance = lamp.distance * filter.distance;
      light.angle = THREE.MathUtils.degToRad(lamp.angleDeg);
      light.intensity = lit ? strength * lamp.intensity * filter.intensity : 0;
    },
    off() { light.intensity = 0; },
    light, // the light itself (stealth.js skips it: your own lamp doesn't hide you)
    get time() { return time; },
  };
}
