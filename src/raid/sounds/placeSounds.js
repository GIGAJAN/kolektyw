// What you hear just from being in a raid place: your own footsteps, the wind,
// and random far-off things (a drip, a train horn, a dog). Which sounds a place
// has is listed in src/data/raidSounds.js under `places`. Add a place there and
// it gets the same treatment.
import * as THREE from 'three';
import { attachSound, playBuffer, playUI, isAudioReady } from '../../audio/audio.js';
import { RAID_SOUNDS } from '../../data/raidSounds.js';
import { raidBuffer } from './raidSounds.js';
import { isCrouching, surfaceAt } from '../stealth.js';
import { SURFACES } from '../../data/stealth.js';

const between = ([a, b]) => a + Math.random() * (b - a);

// scene: the place's scene (sounds are only audible while you are in it).
export function createPlaceSounds({ scene, camera, placeId }) {
  const place = RAID_SOUNDS.places[placeId];
  if (!place) return { update() {}, stop() {} };
  const P = RAID_SOUNDS.player;

  // Wind: a flat loop, started once the audio is running.
  let windSource = null;
  const startWind = () => {
    windSource = playUI(raidBuffer(place.windWhistle ? 'windWhistle' : 'windOpen'), { volume: place.windVolume, scene });
    if (windSource) windSource.loop = true;
  };

  // Far-off random events, each from a fixed spot in the place (made on first use).
  let events = null;
  const makeEvents = () => place.events.map((e) => {
    const anchor = new THREE.Object3D();
    anchor.position.set(...e.at);
    scene.add(anchor);
    const source = attachSound(anchor, scene, { refDistance: e.refDistance, maxDistance: e.maxDistance });
    return { ...e, source, wait: between(e.every) * 0.5 }; // the first one comes sooner
  });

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
      volume: landing ? P.landVolume * Math.min(1.6, 0.6 + landing * 0.35) : (running ? P.runVolume : P.walkVolume) * (isCrouching() ? P.crouchVolume : 1),
      rate: 1 + (Math.random() * 2 - 1) * P.pitchJitter,
      scene,
    });
  }

  window.addEventListener('raid:noise', (e) => { if (e.detail?.kind === 'land' && scene.visible !== false) footstep(true, e.detail.height ?? 1); });

  function update(dt, playing) {
    if (!isAudioReady() || dt <= 0) return;
    if (!windSource) startWind();
    events ??= makeEvents();
    for (const e of events) {
      e.wait -= dt;
      if (e.wait <= 0) {
        playBuffer(e.source, raidBuffer(e.sound), { volume: e.volume });
        e.wait = between(e.every);
      }
    }

    // How fast did the camera move on the ground this frame?
    const dx = camera.position.x - last.x;
    const dz = camera.position.z - last.z;
    const dist = Math.hypot(dx, dz);
    last.copy(camera.position);
    if (!haveLast || dist > P.maxJump || !playing) { haveLast = true; walked = 0; return; }
    if (dist < 0.001) { walked = Math.min(walked, P.walkStride * 0.5); return; } // standing still: silence
    const running = dist / dt > P.runSpeed;
    walked += dist;
    if (walked >= (running ? P.runStride : P.walkStride)) {
      walked = 0;
      footstep(running);
    }
  }

  // Leaving the place: stop the loop (it starts again when you come back).
  function stop() {
    try { windSource?.stop(); } catch { /* already stopped */ }
    windSource = null;
    haveLast = false;
    walked = 0;
    for (const e of events ?? []) if (e.source?.isPlaying) e.source.stop();
  }

  return { update, stop };
}
