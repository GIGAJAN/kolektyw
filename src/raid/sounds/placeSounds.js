// What you hear just from being in a raid place: your own footsteps and the place's
// ambience (a quiet room tone and sparse far-off sounds, see ambience.js). Which sounds a
// place has is listed in src/data/raidSounds.js under `places`. Add a place there and it
// gets the same treatment.
import * as THREE from 'three';
import { playUI, isAudioReady } from '../../audio/audio.js';
import { RAID_SOUNDS } from '../../data/raidSounds.js';
import { raidBuffer } from './raidSounds.js';
import { createAmbience } from './ambience.js';
import { isCrouching, surfaceAt } from '../stealth.js';
import { SURFACES } from '../../data/stealth.js';
import { WATER } from '../../data/water.js';
import { sampleWater, byDepth } from '../water.js';

// Generated buildings all borrow 'building'; tell them apart by their acoustics tag, and give
// an unknown type the indoor or outdoor default (data/raidSounds.js).
function placeFor(placeId, scene) {
  const places = RAID_SOUNDS.places;
  const a = scene.userData.acoustics;
  if (placeId !== 'building' || !a) return places[placeId];
  const hit = RAID_SOUNDS.placeByAcoustics.find((m) => (m.default === undefined || m.default === a.default)
    && (m.ground === undefined || m.ground === a.ground) && (m.outdoor === undefined || m.outdoor === !!a.outdoor));
  if (hit) return places[hit.place];
  const testBuilding = a.default === 'concrete' && a.ground === 'soil' && !a.outdoor; // the boiler room itself
  return testBuilding ? places.building : places[a.outdoor ? places.defaultOutdoor : places.defaultIndoor];
}

// scene: the place's scene (sounds are only audible while you are in it).
export function createPlaceSounds({ scene, camera, placeId }) {
  const place = placeFor(placeId, scene);
  if (!place) return { update() {}, stop() {} };
  const P = RAID_SOUNDS.player;
  const ambience = createAmbience({ scene, camera, place });

  // Footsteps: distance walked, not time, so slow creeping is quiet and slow.
  const last = new THREE.Vector3();
  let haveLast = false;
  let walked = 0;

  // Crouched steps are soft; a landing after a jump is the loudest step of all.
  // The step sound comes from the floor under you (metal grating, glass, a puddle...), see data/stealth.js.
  // landing: how far you fell (m); a bigger drop is a louder thump.
  function footstep(running, landing = 0) {
    const floor = SURFACES[surfaceAt(camera.position.x, camera.position.z)];
    playUI(raidBuffer(floor?.sound ?? 'stepConcrete'), {
      volume: (landing ? P.landVolume * Math.min(1.6, 0.6 + landing * 0.35) : (running ? P.runVolume : P.walkVolume) * (isCrouching() ? P.crouchVolume : 1))
        * (floor?.sound === 'stepWater' ? byDepth([[WATER.minDepth, WATER.stepVolume[0]], [WATER.stepFullDepth, WATER.stepVolume[1]]], sampleWater(camera.position.x, camera.position.z)) : 1), // softer in shallow water
      rate: 1 + (Math.random() * 2 - 1) * P.pitchJitter,
      scene,
    });
  }

  // A splash stepping into water and a smaller one stepping out.
  let wasWet = false;
  function watchWater() {
    const d = sampleWater(camera.position.x, camera.position.z);
    const wet = wasWet ? d > WATER.minDepth - WATER.splashHysteresis : d > WATER.minDepth;
    if (wet !== wasWet) {
      wasWet = wet;
      playUI(raidBuffer(wet ? 'splashIn' : 'splashOut'), { volume: wet ? WATER.splashIn : WATER.splashOut, rate: 1 + (Math.random() * 2 - 1) * P.pitchJitter, scene });
    }
  }

  window.addEventListener('raid:noise', (e) => { if (e.detail?.kind === 'land' && scene.visible !== false) footstep(true, e.detail.height ?? 1); });

  function update(dt, playing) {
    if (!isAudioReady() || dt <= 0) return;
    ambience.update(dt);

    // How fast did the camera move on the ground this frame?
    const dx = camera.position.x - last.x;
    const dz = camera.position.z - last.z;
    const dist = Math.hypot(dx, dz);
    last.copy(camera.position);
    if (!haveLast || dist > P.maxJump || !playing) { haveLast = true; walked = 0; wasWet = sampleWater(camera.position.x, camera.position.z) > WATER.minDepth; return; }
    watchWater();
    if (dist < 0.001) { walked = Math.min(walked, P.walkStride * 0.5); return; } // standing still: silence
    const running = dist / dt > P.runSpeed;
    walked += dist;
    if (walked >= (running ? P.runStride : P.walkStride)) {
      walked = 0;
      footstep(running);
    }
  }

  // Leaving the place: stop the ambience (it starts again when you come back).
  function stop() {
    ambience.stop();
    haveLast = false;
    walked = 0;
    wasWet = false;
  }

  return { update, stop };
}
