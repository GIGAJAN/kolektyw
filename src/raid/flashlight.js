// The player's flashlight: a cone of light from the torch in your hand (or your forehead with the
// headlamp), aimed a little towards the middle of your view. Walls and doorframes block it (a shadow map). One per raid scene (a light only shines in its own scene).
import * as THREE from 'three';
import { RAID } from '../data/raid.js';
import { flashlightLens } from './playerBody.js';
import { hasHeadlamp, currentLamp, currentFilter, beamColor, beamCookie } from './lightGear.js';
import { flashlightCookie } from './flashlightCookie.js';
import { TORCH_CONVERGE, TORCH_SHADOW_MAP } from '../data/flashlight.js';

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
  const light = new THREE.SpotLight(0xffd98a, 0, 26, THREE.MathUtils.degToRad(28), 0.7, 1.4);
  // One extra shadow map (the only one of your own): small, so a wall beside you blocks the beam cheaply.
  light.castShadow = true;
  light.shadow.mapSize.set(TORCH_SHADOW_MAP, TORCH_SHADOW_MAP);
  light.shadow.camera.near = 0.1;
  light.shadow.bias = -0.0006;
  light.shadow.normalBias = 0.02;
  light.map = flashlightCookie('retro'); // always set (swapped, never removed), so the shader never recompiles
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
      // Headlamp: straight where you look. Hand torch: crosses the middle of your view a few metres ahead.
      light.target.position.copy(camera.position).addScaledVector(ahead, hasHeadlamp() ? 10 : TORCH_CONVERGE);
      light.color.setHex(beamColor());
      light.map = flashlightCookie(beamCookie());
      light.penumbra = lamp.penumbra;
      light.distance = lamp.distance * filter.distance;
      light.angle = THREE.MathUtils.degToRad(lamp.angleDeg);
      light.intensity = lit ? strength * lamp.intensity * filter.intensity : 0;
      light.shadow.autoUpdate = light.intensity > 0; // off: no redraw of the shadow map
    },
    off() { light.intensity = 0; },
    light, // the light itself (stealth.js skips it: your own lamp doesn't hide you)
    get time() { return time; },
  };
}
