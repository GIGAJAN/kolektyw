// The ambience of a raid place (#189): a very quiet room tone, sparse far-off events from
// real 3D spots, gusts of wind and (depot) trains. What each place has is in
// src/data/raidSounds.js under `places`. This file plays it; the recipes are in
// ambienceRecipes.js and trainRecipes.js.
//
// Why it is built like this: the old constant wind loop sounded like waves and drowned
// the steps, guards and dogs. Now the bed is tiny and flat (no echo), and everything else
// is rare and 3D, so the room's echo and the walls act on it.
import * as THREE from 'three';
import { attachSound, playBuffer, playUI, isAudioReady, audioContext, isSceneActive } from '../../audio/audio.js';
import { raidBuffer } from './raidSounds.js';
import * as R from './ambienceRecipes.js';
import * as T from './trainRecipes.js';
import { createTrains } from './trains.js';

// name -> { variants, make }
const RECIPES = {
  toneIndoor: { variants: 1, make: () => R.tone('indoor') },
  toneHall: { variants: 1, make: () => R.tone('hall') },
  toneOutdoor: { variants: 1, make: () => R.tone('outdoor') },
  gustField: { variants: 2, make: () => R.gust('field') },
  gustPlanks: { variants: 2, make: () => R.gust('planks') },
  gustWhistle: { variants: 2, make: () => R.gust('whistle') },
  tvMurmur: { variants: 3, make: R.tvMurmur },
  radioCrackle: { variants: 3, make: R.radioCrackle },
  pipeKnock: { variants: 3, make: R.pipeKnock },
  liftMotor: { variants: 1, make: R.liftMotor },
  stairSteps: { variants: 2, make: R.stairSteps },
  carPass: { variants: 2, make: R.carPass },
  relayBurst: { variants: 4, make: R.relayBurst },
  tubeBuzz: { variants: 2, make: R.tubeBuzz },
  ratScuttle: { variants: 2, make: R.ratScuttle },
  beamCreak: { variants: 3, make: R.beamCreak },
  crow: { variants: 3, make: R.crow },
  cablePing: { variants: 3, make: R.cablePing },
  dieselThump: { variants: 1, make: R.dieselThump },
  trainRumble: { variants: 1, make: T.trainRumble },
  trainClack: { variants: 2, make: T.trainClack },
  trainClackFast: { variants: 2, make: T.trainClackFast },
  couplingBang: { variants: 3, make: T.couplingBang },
  wireHum: { variants: 1, make: T.wireHum },
};
const cache = new Map();

// A (random variant of a) sound by name, from here or from raidSounds.js; null if audio isn't ready.
export function ambienceBuffer(name) {
  const r = RECIPES[name];
  if (!r) return raidBuffer(name);
  if (!audioContext()) return null;
  const key = `${name}${Math.floor(Math.random() * r.variants)}`;
  let b = cache.get(key);
  if (!b) {
    b = r.make();
    if (b) cache.set(key, b); // null while audio isn't ready: try again later
  }
  return b;
}

const between = ([a, b]) => a + Math.random() * (b - a);
const TAU = Math.PI * 2;

// scene: the place's scene. place: its entry in RAID_SOUNDS.places.
export function createAmbience({ scene, camera, place }) {
  let bed = null;
  let loops = null;   // 3D loops that are always there: [{ cfg, anchor, source }]
  let events = null;
  const gust = place.gusts ? { wait: between(place.gusts.first ?? place.gusts.every) } : null;
  const trains = place.trains ? createTrains({ scene, cfg: place.trains, buffer: ambienceBuffer }) : null;

  const makeSpot = (pos, opts) => {
    const anchor = new THREE.Object3D();
    anchor.position.set(...pos);
    scene.add(anchor);
    return { anchor, source: attachSound(anchor, scene, opts) };
  };
  // A random spot `r` metres from you (a generated building has a new layout every raid).
  const aroundYou = ([min, max], y) => {
    const b = Math.random() * TAU;
    const r = min + Math.random() * (max - min);
    return { x: camera.position.x + Math.cos(b) * r, y, z: camera.position.z + Math.sin(b) * r, b };
  };

  // Made once (sources can't be thrown away), restarted every time you enter.
  function init() {
    loops ??= (place.loops ?? []).map((l) => ({ cfg: l, ...makeSpot(l.at ?? [0, 0, 0], { refDistance: l.refDistance, maxDistance: l.maxDistance }) }));
    events ??= place.events.map((e) => ({
      ...e, ...makeSpot(e.at ?? [0, 0, 0], { refDistance: e.refDistance, maxDistance: e.maxDistance }), slideLeft: 0, vel: null,
    }));
    for (const l of loops) {
      if (l.cfg.around) { const p = aroundYou(l.cfg.around, l.cfg.height ?? 1.5); l.anchor.position.set(p.x, p.y, p.z); }
      playBuffer(l.source, ambienceBuffer(l.cfg.sound), { loop: true, volume: l.cfg.volume });
    }
    for (const e of events) e.wait = between(e.first ?? [e.every[0] * 0.3, e.every[1] * 0.7]);
  }

  function fire(e) {
    if (e.chance !== undefined && Math.random() > e.chance) return;
    const buf = ambienceBuffer(e.sound);
    if (!buf || !e.source) return;
    if (e.around) {
      const p = aroundYou(e.around, e.height ?? 1.5);
      e.anchor.position.set(p.x, p.y, p.z);
      if (e.slide) { // driving past: start half a pass back and move along the tangent
        const sign = Math.random() < 0.5 ? 1 : -1;
        e.vel = new THREE.Vector3(-Math.sin(p.b) * sign * e.slide, 0, Math.cos(p.b) * sign * e.slide);
        e.anchor.position.addScaledVector(e.vel, -buf.duration / 2);
        e.slideLeft = buf.duration;
      }
    }
    playBuffer(e.source, buf, { volume: e.volume, rate: e.rate ? between(e.rate) : 1 });
  }

  function update(dt) {
    if (!isAudioReady() || dt <= 0) return;
    // Safety net: only the place you are in has ambience. If this runs while another place is
    // active, silence everything now (it all restarts afresh when you come back).
    if (!isSceneActive(scene)) { if (bed || events?.started || trains?.running()) stop(); return; }
    // The bed: flat and dry (wet: 0, it feeds no echo) and very quiet.
    if (!bed && place.bed) {
      bed = playUI(ambienceBuffer(place.bed.sound), { volume: place.bed.volume, scene, wet: 0 });
      if (bed) bed.loop = true;
      else return; // audio not running yet: nothing else starts before the bed
    }
    if (!events || !events.started) { init(); events.started = true; }
    for (const e of events) {
      if (e.slideLeft > 0) { e.slideLeft -= dt; e.anchor.position.addScaledVector(e.vel, dt); }
      e.wait -= dt;
      if (e.wait <= 0) { fire(e); e.wait = between(e.every); }
    }
    if (gust) {
      gust.wait -= dt;
      if (gust.wait <= 0) {
        playUI(ambienceBuffer(place.gusts.sound), { volume: place.gusts.volume, scene, wet: 0 });
        gust.wait = between(place.gusts.every);
      }
    }
    trains?.update(dt);
  }

  // Leaving the place: stop everything; it all starts afresh when you come back.
  function stop() {
    try { bed?.stop(); } catch { /* already stopped */ }
    bed = null;
    for (const s of [...(loops ?? []), ...(events ?? [])]) if (s.source?.isPlaying) s.source.stop();
    if (events) events.started = false;
    trains?.stop();
    if (gust) gust.wait = between(place.gusts.first ?? place.gusts.every);
  }

  return { update, stop };
}
