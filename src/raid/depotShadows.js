// Decides, every frame, which of the depot's shadow maps are worth redrawing. A light with
// a shadow draws the whole scene again from its own point of view each time (a point light
// six times), so: the hut fire only redraws now and then and only when you're near it, and
// the guards' torches every other frame and only when they are close enough to matter.
// Your flashlight redraws every frame (you turn fast, and it is the light you watch most).
// The moon and the sodium lamp never move, so they stay drawn once (depot.js).
// Switching a light's shadow off altogether would recompile every shader: so the maps just
// stay as they were (autoUpdate = false) and are refreshed on request (needsUpdate).
import * as THREE from 'three';
import { SHADOW_TUNING as S } from '../data/depot.js';

const _p = new THREE.Vector3();

/** scene: the depot scene (all lights already have castShadow). camera: yours. fire: the hut's PointLight. */
export function createDepotShadows(scene, camera, fire) {
  const torches = [];
  scene.traverse((o) => {
    if (!o.isSpotLight || !o.castShadow) return;
    if (o.shadow.autoUpdate === false) return;           // the moon and the lamp are already static
    // guard torches hang off a guard; the flashlight is a direct child of the scene
    if (o.parent === scene) return;
    o.shadow.autoUpdate = false;
    o.shadow.needsUpdate = true;
    torches.push(o);
  });
  if (fire) { fire.shadow.autoUpdate = false; fire.shadow.needsUpdate = true; }

  let frame = 0, fireTimer = 0;
  return {
    update(dt) {
      frame++;
      torches.forEach((l, i) => {
        l.getWorldPosition(_p);
        if (_p.distanceTo(camera.position) > S.torchRange) return;
        if ((frame + i) % S.torchEvery === 0) l.shadow.needsUpdate = true;
      });
      if (fire) {
        fireTimer += dt;
        if (fireTimer >= S.hutFireEvery) {
          fireTimer = 0;
          fire.getWorldPosition(_p);
          if (_p.distanceTo(camera.position) < S.hutFireRange) fire.shadow.needsUpdate = true;
        }
      }
    },
  };
}
