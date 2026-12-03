// Everything you hear in the courtyard: wind all the time, a tram far away now and then,
// a dog somewhere behind the blocks. Plus the build-site sounds (clank, stage fanfare) and
// the launch (rising hum + wind). All on the courtyard scene's bus (src/audio/audio.js).
import * as THREE from 'three';
import { attachSound, playBuffer, playUI, isAudioReady } from '../audio/audio.js';
import { courtyardBuffer } from './courtyardSounds.js';

const rnd = (a, b) => a + Math.random() * (b - a);

export function createCourtyardAudio(scene) {
  let ready = false, windOn = false;
  let tram, dog;
  let tramTimer = rnd(8, 16), dogTimer = rnd(5, 12);
  let launch = []; // the launch sounds playing right now (so they can be stopped)

  function setup() {
    const far = (x, y, z) => { // a spot far away, so the sound is quiet and comes from a direction
      const spot = new THREE.Object3D();
      spot.position.set(x, y, z);
      scene.add(spot);
      return attachSound(spot, scene, { refDistance: 14 });
    };
    tram = far(42, 2, -30);
    dog = far(-34, 1, -24);
    ready = !!(tram && dog);
  }

  const flat = (name, volume, rate = 1) => playUI(courtyardBuffer(name), { volume, scene, rate });

  return {
    update(dt) {
      if (!isAudioReady()) return;
      if (!ready) setup();
      if (!windOn) {
        const src = flat('wind', 0.35);
        if (src) { src.loop = true; windOn = true; }
      }
      if (!ready) return;
      tramTimer -= dt;
      if (tramTimer <= 0) {
        tramTimer = rnd(25, 50);
        playBuffer(tram, courtyardBuffer('tram'), { volume: 0.9, rate: rnd(0.95, 1.05) });
      }
      dogTimer -= dt;
      if (dogTimer <= 0) {
        dogTimer = rnd(12, 35);
        playBuffer(dog, courtyardBuffer('dog'), { volume: 0.8, rate: rnd(0.9, 1.15) });
      }
    },
    sfx: {
      clank: () => flat('clank', 0.7, rnd(0.9, 1.1)),
      fanfare: () => flat('fanfare', 0.7),
      // Launch sounds are not tied to a place, so they keep going while the credits roll.
      launch() {
        launch = [playUI(courtyardBuffer('hum'), { volume: 0.6 }), playUI(courtyardBuffer('rideWind'), { volume: 0.5 })];
      },
      stopLaunch() {
        for (const src of launch) try { src?.stop(); } catch { /* already finished */ }
        launch = [];
      },
    },
  };
}
