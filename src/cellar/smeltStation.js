// The smelting furnace's crucible (#90, stove level 3): an iron stand beside the stove with a
// crucible and a tray of copper ingots. Look at it and press E ("Przetop na sztaby") and all the
// copper in your stock (bright and burnt) is melted into copper_ingot, which sells for more.
// Powered by the generator: without fuel the melt is slower and loses more.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { addMetal, removeMetal, state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { addHeat } from '../market/heatHook.js';
import { levelOf, effectsOf } from './upgrades.js';
import { burnFuel, noPowerNote } from './power.js';
import { createWorkUI } from './workUI.js';

const SPOT = { x: -3.3, z: 2.55 };

// stove: from createBarrelStove (it roars while we melt). Returns { object, update(dt), reset(), refresh() }.
export function createSmeltStation(scene, camera, stove, isPlaying) {
  const g = new THREE.Group();
  g.position.set(SPOT.x, 0, SPOT.z);
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...extra });
  const steel = mat(0x2b2d27, { metalness: 0.6, roughness: 0.5 }), soot = mat(0x2b2725), brick = mat(0x8a4a35), copper = mat(0xc87533, { metalness: 0.8, roughness: 0.35 });
  const part = (geo, m, x, y, z) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    return mesh;
  };
  const H = 0.7;
  part(new THREE.BoxGeometry(0.6, 0.05, 0.5), steel, 0, H, 0);
  for (const x of [-0.26, 0.26]) for (const z of [-0.21, 0.21]) part(new THREE.BoxGeometry(0.05, H, 0.05), steel, x, H / 2, z);
  part(new THREE.BoxGeometry(0.5, 0.03, 0.4), soot, 0, 0.3, 0); // low shelf
  // Brick-lined crucible with a glowing surface of molten copper.
  part(new THREE.CylinderGeometry(0.13, 0.1, 0.18, 14), brick, -0.1, H + 0.115, 0);
  const molten = new THREE.MeshBasicMaterial({ color: 0x6a3a18 });
  part(new THREE.CircleGeometry(0.1, 14), molten, -0.1, H + 0.206, 0).rotation.x = -Math.PI / 2;
  // Tray with finished ingots, and tongs lying across.
  for (const [x, z] of [[0.14, -0.1], [0.14, 0.02], [0.14, 0.14], [0.22, -0.04]]) part(new THREE.BoxGeometry(0.1, 0.03, 0.08), copper, x, H + 0.04, z);
  part(new THREE.BoxGeometry(0.34, 0.012, 0.012), steel, -0.05, H + 0.035, -0.19).rotation.y = 0.2;
  const glow = new THREE.PointLight(0xff8a3c, 0, 2.2, 1.8);
  glow.position.set(-0.1, H + 0.4, 0);
  g.add(glow);
  g.visible = false;
  scene.add(g);

  const ui = createWorkUI({ text: '#ffc27a', border: '#a5653a', fill: '#ff8a3a' });
  let timer = null, total = 1;
  const copperKg = () => (state.metals.copper_bright ?? 0) + (state.metals.copper_burnt ?? 0);

  function finish() {
    const fx = effectsOf('stove').smelt;
    const bright = state.metals.copper_bright ?? 0, burnt = state.metals.copper_burnt ?? 0;
    const ingots = bright * fx.keepBright + burnt * fx.keepBurnt;
    if (ingots <= 0) return;
    removeMetal('copper_bright', bright);
    removeMetal('copper_burnt', burnt);
    addMetal('copper_ingot', ingots);
    burnFuel('stove');
    addHeat(fx.heat * effectsOf('stove').smokeFactor);
    autosave();
    ui.message(`Przetopiono ${(bright + burnt).toFixed(1)} kg miedzi → ${ingots.toFixed(1)} kg Sztaby miedzi`, '#ffb36b');
  }
  function stop() {
    timer = null;
    stove.setBurning(false);
    ui.hideProgress();
  }

  const use = createInteraction(camera, g, {
    text: 'Przetop miedź na sztaby',
    maxDistance: 2.4,
    onUse() {
      if (timer !== null || levelOf('stove') < 3) return;
      if (copperKg() <= 0) {
        ui.message('Nie masz miedzi do przetopienia. Najpierw spal albo zdejmij izolację z kabli.', '#e8c98a');
        return;
      }
      const note = noPowerNote('stove');
      if (note) ui.message(note, '#e8c98a');
      total = timer = effectsOf('stove').smelt.seconds;
      stove.setBurning(true);
    },
  });

  return {
    object: g,
    // Call after a purchase and at start: the crucible stand only exists from level 3.
    refresh() { g.visible = levelOf('stove') >= 3; },
    update(dt) {
      if (!g.visible) { use.reset(); return; }
      if (isPlaying()) use.update(); else use.reset();
      // Molten copper glows while melting and cools to dull brown after.
      const k = timer === null ? 0 : 1;
      molten.color.setRGB(0.42 + 0.55 * k, 0.23 + 0.3 * k, 0.09 + 0.06 * k);
      glow.intensity += (k * 2.2 - glow.intensity) * Math.min(1, dt * 3);
      if (timer === null) return;
      timer -= dt;
      ui.progress('🔥 Przetop na sztaby…', 1 - timer / total);
      if (timer <= 0) { stop(); finish(); }
    },
    // Leaving the cellar mid-melt: finish at once, so nothing is lost.
    reset() {
      use.reset();
      if (timer !== null) { stop(); finish(); }
    },
  };
}
