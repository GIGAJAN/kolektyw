// Everything you hear in the cellar: crackling fire and stove, dripping water,
// a faint hum, sounds from the flats upstairs, and the small station sounds.
// All of it sits on the cellar scene's volume bus (src/audio/audio.js), so it
// goes quiet when you leave. The recipes are in sounds.js, numbers in
// src/data/cellarSounds.js.
import * as THREE from 'three';
import { attachSound, playBuffer, playUI, isAudioReady } from '../audio/audio.js';
import { CELLAR_SOUNDS as S } from '../data/cellarSounds.js';
import { levelOf } from './upgrades.js';
import { fuelLeft } from './power.js';
import { cellarBuffer } from './sounds.js';

const rnd = (a, b) => a + Math.random() * (b - a);
const UPSTAIRS = ['upstairsDoor', 'upstairsSteps', 'upstairsMurmur', 'upstairsTrain'];

// scene: the cellar scene. fireplace / stove / bench: the station objects
// (each has .object). Returns update(dt) and sfx, small callbacks for stations.
export function createCellarAudio(scene, { fireplace, stove, bench, generator = null }) {
  let ready = false;
  let fire, stoveIdle, stoveRoar, hatch, scrape, humPlaying = false;
  const drips = []; // { sound, timer }
  let stoveLevel = 0;
  let burning = false, roar = 0;
  let gen, genLevel = 0, genLoad = 0, genFuel = fuelLeft(), genVol = 0; // generator hum (#90)
  let upstairsTimer = rnd(...S.upstairs.firstDelay);

  // Sounds can only be set up once the audio system exists (it starts with the page).
  function setup() {
    fire = attachSound(fireplace.object, scene, { refDistance: S.fire.refDistance });
    stoveIdle = attachSound(stove.object, scene, { refDistance: S.stove.refDistance });
    stoveRoar = attachSound(stove.object, scene, { refDistance: S.stove.refDistance });
    hatch = attachSound(stove.object, scene, { refDistance: S.hatch.refDistance });
    scrape = attachSound(bench.object, scene, { refDistance: S.bench.refDistance });
    if (generator) gen = attachSound(generator.object, scene, { refDistance: S.generator.refDistance });
    for (const p of S.drips.spots) {
      const spot = new THREE.Object3D();
      spot.position.set(p.x, p.y, p.z);
      scene.add(spot);
      drips.push({ sound: attachSound(spot, scene, { refDistance: S.drips.refDistance }), timer: rnd(0.5, S.drips.maxGap) });
    }
    playBuffer(fire, cellarBuffer('fire'), { loop: true, volume: S.fire.volume });
    ready = true;
  }

  // The brick stove (level 2) sounds deeper and more muffled than the rusty barrel.
  function startStoveLoops() {
    stoveLevel = levelOf('stove');
    const brick = stoveLevel >= 3 ? 'Furnace' : stoveLevel >= 2 ? 'Brick' : '';
    playBuffer(stoveIdle, cellarBuffer('stoveIdle' + brick), { loop: true, volume: 0 });
    playBuffer(stoveRoar, cellarBuffer('stoveRoar' + brick), { loop: true, volume: 0 });
  }

  // Starting a burn makes the lid clank. (Wraps setBurning so stoveStation.js needs no change.)
  const setBurning = stove.setBurning;
  stove.setBurning = (on) => {
    if (on && !burning) playBuffer(hatch, cellarBuffer('hatch'), { volume: S.hatch.volume, rate: rnd(0.95, 1.05) });
    burning = on;
    setBurning(on);
  };

  const flat = (name, volume) => playUI(cellarBuffer(name), { volume, scene, rate: rnd(0.97, 1.03) });

  return {
    update(dt) {
      if (!isAudioReady()) return;
      if (!ready) setup();
      if (stoveLevel !== levelOf('stove')) startStoveLoops();

      // The stove swells into a roar while burning, and settles back after.
      roar += ((burning ? 1 : 0) - roar) * Math.min(1, dt * S.stove.roarEase);
      const scale = stoveLevel >= 3 ? S.furnace.volumeScale : stoveLevel >= 2 ? S.stove.brickVolumeScale : 1;
      stoveIdle?.setVolume(S.stove.idleVolume * scale * (1 - 0.6 * roar));
      stoveRoar?.setVolume(S.stove.roarVolume * scale * roar);

      // Generator: starts its loop when bought (and again for the diesel), idles while it has fuel,
      // swells for a few seconds whenever fuel is burnt (a machine drew power).
      if (gen) {
        const lvl = levelOf('generator');
        if (lvl !== genLevel) {
          genLevel = lvl;
          if (lvl >= 1) playBuffer(gen, cellarBuffer(lvl >= 2 ? 'genDiesel' : 'genPetrol'), { loop: true, volume: 0 });
          else gen.isPlaying && gen.stop();
        }
        const fuel = fuelLeft();
        if (fuel < genFuel - 1e-6) genLoad = S.generator.loadSeconds;
        genFuel = fuel;
        genLoad = Math.max(0, genLoad - dt);
        const target = !generator.running ? 0 : genLoad > 0 ? S.generator.loadVolume : S.generator.idleVolume;
        genVol += (target - genVol) * Math.min(1, dt * S.generator.ease);
        gen.setVolume(genVol);
      }

      if (!humPlaying) {
        const src = playUI(cellarBuffer('hum'), { volume: S.hum.volume, scene });
        if (src) { src.loop = true; humPlaying = true; }
      }

      for (const d of drips) {
        d.timer -= dt;
        if (d.timer > 0) continue;
        d.timer = rnd(S.drips.minGap, S.drips.maxGap);
        const high = Math.random() < 0.5;
        playBuffer(d.sound, cellarBuffer(high ? 'dripHigh' : 'dripLow'), { volume: S.drips.volume * rnd(0.6, 1), rate: rnd(0.9, 1.15) });
      }

      upstairsTimer -= dt;
      if (upstairsTimer <= 0) {
        upstairsTimer = rnd(...S.upstairs.gap);
        flat(UPSTAIRS[Math.floor(Math.random() * UPSTAIRS.length)], S.upstairs.volume);
      }
    },
    // Called by the stations and the shop screen.
    sfx: {
      benchStart: () => playBuffer(scrape, cellarBuffer('scrape'), { volume: S.bench.volume, rate: rnd(0.95, 1.05) }),
      shopOpen: () => flat('paper', S.shop.openVolume),
      shopBuy: () => flat('buy', S.shop.buyVolume),
      shopFail: () => flat('thud', S.shop.failVolume),
    },
  };
}
