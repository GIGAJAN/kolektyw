// The courtyard place (#88): the panel-block yard at dusk with the space elevator build site.
// Reached through the cellar's main door; left through the basement door in the south block.
// Puts together: the yard (courtyardScene.js), the tower that grows (elevatorSite.js), the
// donate panel (elevatorPanel.js), the ending (elevatorEnding.js) and the sounds (courtyardAudio.js).
//
// Debug (needs ?debug): &elevator=N sets the stage (0..6, 6 = all done, capsule ready);
// &rich also puts the needed metals and money in your storage;
// with &elevator=6, &ending (or &ending=SECONDS to skip into the ride) starts the ending by itself.
import { addHeat } from './heat.js';
import * as THREE from 'three';
import { attachSky } from '../world/sky.js'; // sky, weather, moon and day light (#206)
import { DEBUG } from '../debug.js';
import { ELEVATOR_STAGES } from '../data/elevator.js';
import { state, addMetal } from '../state.js';
import { createInteraction } from '../interact.js';
import { onStageComplete, stageIndex, currentStage } from '../elevator.js';
import { createCourtyardScene, YARD } from './courtyardScene.js';
import { createElevatorSite } from './elevatorSite.js';
import { createElevatorPanel } from './elevatorPanel.js';
import { createEnding } from './elevatorEnding.js';
import { createCourtyardAudio } from './courtyardAudio.js';

function applyDebugSwitches() {
  if (!DEBUG) return;
  const params = new URLSearchParams(location.search);
  if (params.has('elevator')) {
    const n = parseInt(params.get('elevator'), 10);
    state.elevator.stage = Math.max(0, Math.min(ELEVATOR_STAGES.length, Number.isFinite(n) ? n : 0));
    state.elevator.donated = {};
  }
  if (params.has('rich')) {
    state.money = Math.max(state.money, 50000);
    for (const stage of ELEVATOR_STAGES) {
      for (const [id, need] of Object.entries(stage.needs)) {
        if (id !== 'money' && (state.metals[id] ?? 0) < need * 2) addMetal(id, need * 2 - (state.metals[id] ?? 0));
      }
    }
  }
}

// A line across the top of the screen when a stage is finished, gone after a few seconds.
function createBanner() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:50%;top:18%;transform:translateX(-50%);z-index:15;pointer-events:none;opacity:0;' +
    'transition:opacity .6s;text-align:center;font:bold 22px monospace;letter-spacing:2px;color:#e0b25a;text-shadow:0 0 8px #000;';
  document.body.appendChild(el);
  let timer = 0;
  return {
    show(title, sub) {
      el.innerHTML = '';
      const a = document.createElement('div'); a.textContent = title;
      const b = document.createElement('div'); b.textContent = sub;
      b.style.cssText = 'font:14px monospace;letter-spacing:0;color:#e8dfc8;margin-top:6px';
      el.append(a, b);
      el.style.opacity = '1';
      clearTimeout(timer);
      timer = setTimeout(() => (el.style.opacity = '0'), 5000);
    },
    hide() { clearTimeout(timer); el.style.opacity = '0'; },
  };
}

// camera: the player's eyes. goTo: views.goTo. isPlaying: false while the pause screen is up.
export function createCourtyard(camera, { goTo, isPlaying = () => true }) {
  applyDebugSwitches();
  const scene = new THREE.Scene();
  const fog = 0x262a31; // cold dusk haze, a little lighter so the blocks fade in layers
  scene.background = new THREE.Color(fog);
  scene.fog = new THREE.Fog(fog, 8, 54);
  scene.userData.acoustics = { default: 'concrete', ground: 'soil', outdoor: true }; // open yard between panel blocks (#184)

  const yard = createCourtyardScene();
  const site = createElevatorSite();
  scene.add(yard.object, site.object);
  scene.updateMatrixWorld(true);
  const colliders = [...yard.colliders, ...site.colliders];

  const audio = createCourtyardAudio(scene);
  const ending = createEnding(camera, { scene, site, guard: yard.guard, sky: yard.sky, sfx: audio.sfx, isPlaying, goTo });
  // The live sky replaces the old dusk dome; the old one only shows during the ending (it fades into the stars).
  const liveSky = attachSky(scene, { camera, outdoor: true, moon: yard.moon, hold: () => ending.running });
  const busy = () => ending.running || panel.isOpen;
  const panel = createElevatorPanel(camera, site.siteHit, () => isPlaying() && !ending.running, audio.sfx);
  const doorUse = createInteraction(camera, yard.doorTarget, { text: 'Zejdź do piwnicy', maxDistance: 2.6, onUse: () => goTo('cellar') });
  const banner = createBanner();

  // A finished stage: Heat goes up (when Heat exists), and if you're standing here the tower grows.
  let active = false;
  onStageComplete(({ stage, finished }) => {
    addHeat(stage.heat);
    site.setStage(stageIndex(), active);
    if (!active) return;
    audio.sfx.clank();
    setTimeout(() => active && audio.sfx.fanfare(), 350);
    const next = currentStage();
    banner.show(`Etap ukończony: ${stage.name}`, finished ? 'Wieża stoi. Kapsuła czeka na podwórku.' : `Następny: ${next.name}`);
  });

  return {
    scene, colliders,
    site, // the build site, so tools/export_place.js can export its stages one by one
    // You come up the stairs from the basement door, facing the build site.
    spawn: { position: new THREE.Vector3(YARD.doorX + 2, 0, YARD.doorZ - 4), lookAt: new THREE.Vector3(0, 3, -3) },
    far: 450, // the sky sphere and the tether are far away
    toneMapping: THREE.ACESFilmicToneMapping,
    exposure: 1.7,
    switchLabel: '🔥 Do piwnicy',
    switchTo: 'cellar',
    onEnter() {
      active = true;
      site.setStage(stageIndex(), false);
      if (DEBUG && new URLSearchParams(location.search).has('ending')) {
        const from = parseFloat(new URLSearchParams(location.search).get('ending')) || 0;
        setTimeout(() => ending.start(from), 1500);
      }
    },
    update(dt) {
      site.update(dt);
      yard.guard.update(dt);
      audio.update(dt);
      ending.update(dt);
      yard.sky.object.position.copy(camera.position); // the sky is always the same distance away
      liveSky.update(dt);
      for (const c of yard.sky.object.children) c.visible = ending.running;
      panel.update();
      if (isPlaying() && !busy()) doorUse.update();
      else doorUse.reset();
    },
    onLeave() {
      active = false;
      panel.reset();
      doorUse.reset();
      ending.reset();
      banner.hide();
    },
  };
}
