// The player's flashlight: a cone of light from the torch in your hand (or your forehead with the
// headlamp), aimed a little towards the middle of your view. Walls and doorframes block it (a shadow map). One per raid scene (a light only shines in its own scene).
import * as THREE from 'three';
import { RAID } from '../data/raid.js';
import { flashlightLens } from './playerBody.js';
import { hasHeadlamp, currentLamp, currentFilter, beamColor, beamCookie } from './lightGear.js';
import { flashlightCookie } from './flashlightCookie.js';
import { TORCH_CONVERGE, TORCH_SHADOW_MAP, TORCH_WALL_MARGIN, TORCH_SHADOW_NEAR, TORCH_DECAY, TORCH_FILL } from '../data/flashlight.js';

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
const _ray = new THREE.Ray(), _dir = new THREE.Vector3(), _hit = new THREE.Vector3();

// Pulls `pos` back along the line from the eye until it is just in front of the first wall (collider box)
// between them: standing close to a wall, your hand is already on the other side of it.
function keepInFront(pos, eye, boxes) {
  if (!boxes) return;
  _dir.subVectors(pos, eye);
  const len = _dir.length();
  if (len < 1e-4) return;
  _dir.divideScalar(len);
  _ray.set(eye, _dir);
  let reach = len;
  for (const b of boxes) {
    if (b.containsPoint(eye)) continue; // the eye is inside it (a doorway, thin edge): not a wall in the way
    if (_ray.intersectBox(b, _hit)) reach = Math.min(reach, _hit.distanceTo(eye) - TORCH_WALL_MARGIN);
  }
  if (reach < len) pos.copy(eye).addScaledVector(_dir, Math.max(0, reach));
}

export function createFlashlight(scene) {
  const light = new THREE.SpotLight(0xffd98a, 0, 26, THREE.MathUtils.degToRad(28), 0.85, TORCH_DECAY);
  // One extra shadow map (the only one of your own): small, so a wall beside you blocks the beam cheaply.
  light.castShadow = true;
  light.shadow.mapSize.set(TORCH_SHADOW_MAP, TORCH_SHADOW_MAP);
  light.shadow.camera.near = TORCH_SHADOW_NEAR;
  light.shadow.bias = -0.0006;
  light.shadow.normalBias = 0.02;
  light.map = flashlightCookie('retro'); // always set (swapped, never removed), so the shader never recompiles
  scene.add(light, light.target);
  // The bounce glow: always in the scene (intensity 0 when off), so shaders never recompile.
  const fill = new THREE.PointLight(0xffd98a, 0, TORCH_FILL.distance, TORCH_FILL.decay);
  fill.castShadow = false;
  fill.userData.ownFill = true; // stealth.js: your own light doesn't light you up
  scene.add(fill);
  const ahead = new THREE.Vector3();
  let time = 0;

  return {
    // strength: from flashlightStrength() in raidTimer.js (0 = off). colliders: the place's Box3 walls.
    update(dt, camera, strength, colliders) {
      time += dt;
      camera.getWorldDirection(ahead);
      // The headlamp shines from your forehead, exactly where you look; a hand flashlight from the lens
      // in your hand (src/raid/playerBody.js), or a little below and right of your eyes without a body.
      const lamp = currentLamp(), filter = currentFilter();
      const lens = flashlightLens();
      if (hasHeadlamp()) light.position.copy(camera.position).add(_up.set(0, 0.1, -0.05).applyQuaternion(camera.quaternion));
      else if (lens && !camera.userData.peek) light.position.copy(lens);
      else light.position.copy(camera.position).add(new THREE.Vector3(0.15, -0.25, 0).applyQuaternion(camera.quaternion));
      keepInFront(light.position, camera.position, colliders); // never inside or behind a wall
      // Headlamp: straight where you look. Hand torch: crosses the middle of your view a few metres ahead.
      light.target.position.copy(camera.position).addScaledVector(ahead, hasHeadlamp() ? 10 : TORCH_CONVERGE);
      light.color.setHex(beamColor());
      light.map = flashlightCookie(beamCookie());
      light.penumbra = lamp.penumbra;
      light.distance = lamp.distance * filter.distance;
      light.angle = THREE.MathUtils.degToRad(lamp.angleDeg);
      light.intensity = lit ? strength * lamp.intensity * filter.intensity : 0;
      light.shadow.autoUpdate = light.intensity > 0; // off: no redraw of the shadow map
      // Glow a little ahead along the beam, never behind a wall.
      fill.position.copy(light.position).addScaledVector(ahead, TORCH_FILL.ahead);
      keepInFront(fill.position, camera.position, colliders);
      fill.color.copy(light.color);
      fill.intensity = light.intensity * TORCH_FILL.share;
    },
    off() { light.intensity = 0; fill.intensity = 0; },
    light, // the light itself (stealth.js skips it: your own lamp doesn't hide you)
    get time() { return time; },
  };
}
