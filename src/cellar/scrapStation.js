// "Palnik i kowadło" (#341): a gas torch, two bottles and an anvil on a stump by the stove. Look at it
// and hold the use key ("Przerób złom na stal"): all the steel scrap in your stock is cut and melted into steel
// (weight × yield, the rust is lost). The numbers (yield, time, Heat) are in src/data/upgrades.js
// (`scrapStation`). Without generator power it is slower and loses more, like the smelting crucible.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { CONTROLS } from '../data/controls.js';
import { addMetal, removeItem, state } from '../state.js';
import { ITEMS } from '../data/items.js';
import { SCRAP_IDS } from '../data/scrap.js';
import { autosave } from '../ui/savedFlash.js';
import { addHeat } from '../market/heatHook.js';
import { levelOf, effectsOf } from './upgrades.js';
import { burnFuel, noPowerNote } from './power.js';
import { createWorkUI } from './workUI.js';

const SPOT = { x: -3.3, z: 0.45 }; // on the stove's other side from the crucible, against the left wall
const HOLD_SECONDS = 0.6;          // E must be held this long to start (so a stray tap doesn't burn the stock)
const SPARKS = 16;

// Scrap pieces in the cellar stock: [{ item, count, kg }].
const scrapStock = () => state.inventory
  .filter((e) => SCRAP_IDS.includes(e.item))
  .map((e) => ({ item: e.item, count: e.count, kg: ITEMS[e.item].weightKg * e.count }));

export function createScrapStation(scene, camera, isPlaying) {
  const g = new THREE.Group();
  g.position.set(SPOT.x, 0, SPOT.z);
  g.rotation.y = Math.PI / 2; // front (+z locally) faces into the room (+x)
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...extra });
  const steel = mat(0x2b2d27, { metalness: 0.6, roughness: 0.5 });
  const wood = mat(0x5a4632), rust = mat(0x5a3a26), brick = mat(0x8a4a35), gas = mat(0x4f5a45, { metalness: 0.3 });
  const part = (geo, m, x, y, z, parent = g) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  };

  // Anvil on a stump.
  part(new THREE.CylinderGeometry(0.22, 0.25, 0.5, 10), wood, 0, 0.25, 0);
  part(new THREE.BoxGeometry(0.12, 0.12, 0.12), steel, 0, 0.56, 0);              // waist (narrower than the face, so nothing sticks out)
  part(new THREE.BoxGeometry(0.5, 0.1, 0.17), steel, 0, 0.67, 0);               // face
  const horn = part(new THREE.ConeGeometry(0.05, 0.2, 8), steel, 0.35, 0.67, 0);
  horn.rotation.z = -Math.PI / 2;
  // A flat plate of half-cut scrap lying on the anvil.
  part(new THREE.BoxGeometry(0.2, 0.03, 0.12), rust, -0.08, 0.735, 0.01);

  // Two bottles chained to the wall side: oxygen (dull green) and acetylene (brick red), with a hose to the torch.
  const bottles = [[-0.55, gas], [-0.78, brick]];
  for (const [bx, m] of bottles) {
    part(new THREE.CylinderGeometry(0.075, 0.075, 0.7, 10), m, bx, 0.35, -0.25);
    part(new THREE.SphereGeometry(0.075, 8, 6), m, bx, 0.7, -0.25);
    part(new THREE.CylinderGeometry(0.02, 0.02, 0.07, 6), steel, bx, 0.79, -0.25); // valve
  }
  part(new THREE.BoxGeometry(0.3, 0.02, 0.02), steel, -0.665, 0.45, -0.25);     // chain
  // The torch lies on the stump in front of the anvil (it used to float in the air), the hose runs from the bottles to its handle.
  const torch = new THREE.Group();
  torch.position.set(0, 0.535, 0.15);
  part(new THREE.CylinderGeometry(0.018, 0.018, 0.4, 6), steel, 0, -0.017, 0, torch).rotation.z = Math.PI / 2;
  part(new THREE.BoxGeometry(0.07, 0.07, 0.04), brick, -0.1, 0, 0, torch);
  g.add(torch);
  const hoseFrom = new THREE.Vector3(-0.55, 0.45, -0.17), hoseTo = new THREE.Vector3(-0.135, 0.535, 0.15);
  const hoseDir = hoseTo.clone().sub(hoseFrom);
  const hose = part(new THREE.CylinderGeometry(0.012, 0.012, hoseDir.length(), 6), mat(0x14160f), 0, 0, 0);
  hose.position.copy(hoseFrom).addScaledVector(hoseDir, 0.5);
  hose.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), hoseDir.normalize());

  // Level 2: a sheet-metal hood over the anvil that draws the smoke away (shown by refresh()).
  const hood = new THREE.Group();
  part(new THREE.BoxGeometry(0.9, 0.04, 0.7), steel, 0, 1.95, 0, hood);
  part(new THREE.BoxGeometry(0.9, 0.5, 0.03), steel, 0, 1.7, -0.33, hood);
  part(new THREE.CylinderGeometry(0.09, 0.09, 0.4, 8), steel, 0, 2.17, -0.2, hood);
  hood.visible = false;
  g.add(hood);

  // Sparks: little bright boxes thrown up from the cut while it works.
  const sparkMat = new THREE.MeshBasicMaterial({ color: 0xffc060 });
  const sparkGeo = new THREE.BoxGeometry(0.02, 0.02, 0.02);
  const sparks = [];
  for (let i = 0; i < SPARKS; i++) {
    const m = new THREE.Mesh(sparkGeo, sparkMat);
    m.visible = false;
    g.add(m);
    sparks.push({ m, v: new THREE.Vector3(), life: 0 });
  }
  const spawn = (s) => {
    s.m.position.set(-0.08 + (Math.random() - 0.5) * 0.15, 0.75, 0.01);
    s.v.set((Math.random() - 0.5) * 1.2, 0.8 + Math.random() * 1.4, (Math.random() - 0.5) * 1.2);
    s.life = 0.3 + Math.random() * 0.4;
    s.m.visible = true;
  };

  const glow = new THREE.PointLight(0xffa04a, 0, 2.5, 1.8);
  glow.position.set(-0.08, 1.0, 0.1);
  g.add(glow);
  scene.add(g);

  const ui = createWorkUI({ text: '#ffc27a', border: '#a5653a', fill: '#ff8a3a' });
  let timer = null, total = 1, held = 0, holding = false;

  function finish() {
    const stock = scrapStock();
    const kg = stock.reduce((sum, s) => sum + s.kg, 0);
    if (kg <= 0) return;
    const fx = effectsOf('scrapStation');
    for (const s of stock) removeItem(s.item, s.count);
    const steelKg = kg * fx.yield;
    addMetal('steel', steelKg);
    burnFuel('scrapStation');
    addHeat(kg * fx.heatPerKg * fx.smokeFactor);
    autosave();
    ui.message(`Przerobiono ${kg.toFixed(1)} kg złomu → ${steelKg.toFixed(1)} kg stali`, '#ffb36b');
  }
  function stop() {
    timer = null;
    ui.hideProgress();
  }

  const use = createInteraction(camera, g, {
    text: `Przytrzymaj ${CONTROLS.use.label}: przerób złom na stal`,
    maxDistance: 2.4,
    onUse() { // keydown while aimed: the hold starts here, update() counts it, keyup cancels
      if (timer !== null) return;
      held = 0;
      holding = true;
    },
  });
  window.addEventListener('keyup', (e) => { if (e.code === CONTROLS.use.code) { holding = false; if (timer === null) ui.hideProgress(); } });
  function begin() {
    const kg = scrapStock().reduce((sum, s) => sum + s.kg, 0);
    if (kg <= 0) {
      ui.message('Nie masz złomu do przerobienia. Wyciągnij go z hałd na rajdach.', '#e8c98a');
      return;
    }
    const note = noPowerNote('scrapStation');
    if (note) ui.message(note, '#e8c98a');
    const fx = effectsOf('scrapStation');
    total = timer = fx.seconds + fx.secondsPerKg * kg;
  }

  return {
    object: g,
    // Call after a purchase and at start: the hood only exists from level 2.
    refresh() { hood.visible = levelOf('scrapStation') >= 2; },
    update(dt) {
      if (isPlaying()) use.update(dt); else use.reset();
      if (holding && timer === null) {
        held += dt;
        ui.progress(`Przytrzymaj ${CONTROLS.use.label}…`, held / HOLD_SECONDS);
        if (held >= HOLD_SECONDS) { holding = false; ui.hideProgress(); begin(); }
      }
      const working = timer !== null;
      glow.intensity += ((working ? 2.4 : 0) - glow.intensity) * Math.min(1, dt * 4);
      for (const s of sparks) {
        if (s.life > 0) {
          s.life -= dt;
          s.v.y -= 6 * dt;
          s.m.position.addScaledVector(s.v, dt);
          if (s.life <= 0 || s.m.position.y < 0.7) { s.life = 0; s.m.visible = false; }
        } else if (working && Math.random() < dt * 14) spawn(s);
      }
      if (!working) return;
      timer -= dt;
      ui.progress('🔥 Cięcie i przetop złomu…', 1 - timer / total);
      if (timer <= 0) { stop(); finish(); }
    },
    // Leaving the cellar mid-work: finish at once, so nothing is lost.
    reset() {
      use.reset();
      holding = false;
      if (timer !== null) { stop(); finish(); }
    },
  };
}
