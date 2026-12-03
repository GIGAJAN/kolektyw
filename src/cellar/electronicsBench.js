// The electronics workbench (#34): a desk with a magnifier lamp, against the left wall.
// Look at it and press E: your electronics (richest first) are taken apart one by one in the
// dismantling minigame (src/minigames/dismantling.js). The metals go to your stock. Esc = stop.
// Wired into the cellar with a few lines in cellarScene.js (the Cellar's file).
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state, removeItem, addMetal } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { ROOM } from './room.js';
import { createWorkUI } from './workUI.js';
import { burnFuel, noPowerNote } from './power.js';
import { openDismantlingMinigame, cancelDismantlingMinigame, perfectYields } from '../minigames/dismantling.js';

const GRAMS = ['gold', 'palladium', 'silver'];
const worth = (id) => Object.entries(perfectYields(id)).reduce((s, [m, kg]) => s + kg * METALS[m].pricePerKg, 0);
const nextItem = () => state.inventory
  .filter((e) => ITEMS[e.item].kind === 'electronics')
  .sort((a, b) => worth(b.item) - worth(a.item))[0]?.item ?? null;

// "1.2 g Złoto, 0.4 kg Aluminium"
const yieldsText = (y) => Object.entries(y)
  .map(([m, kg]) => (GRAMS.includes(m) ? `${(kg * 1000).toFixed(1)} g` : `${kg.toFixed(2)} kg`) + ` ${METALS[m].name}`).join(', ');

// Builds the desk, adds it to `scene` and its collision box to `solids`.
// Returns update(dt) (call every frame in the cellar) and reset() (call when leaving).
export function createElectronicsBench(scene, camera, isPlaying, solids = []) {
  const bench = buildModel();
  scene.add(bench);
  solids.push(...bench.userData.solids);

  const ui = createWorkUI({ text: '#e8dfc8', border: '#8f8d84', fill: '#9fdc7a' });
  let job = null; // { item, done, got, playing }

  function finishJob() {
    if (job.done > 0) ui.message(`Rozebrano ${job.done} szt. → ${yieldsText(job.got)}`, '#e8dfc8');
    ui.hideProgress();
    job = null;
  }

  const use = createInteraction(camera, bench, {
    text: 'Rozbierz elektronikę (lutownica i śrubokręt)',
    maxDistance: 2.4,
    onUse() {
      if (job) { finishJob(); return; } // E again: stop after what's done so far
      if (!nextItem()) {
        ui.message('Nie masz elektroniki do rozebrania. Szukaj radiotelewizorów i płyt na wyprawach.', '#e8c98a');
        return;
      }
      job = { done: 0, got: {} };
      const note = noPowerNote('electronicsBench'); // level 3 without generator fuel
      if (note) ui.message(note, '#e8c98a');
    },
  });

  return {
    object: bench, // upgradeVisuals.js adds the level 2 and 3 parts to it
    update() {
      if (isPlaying()) use.update();
      else use.reset();
      if (!job || job.playing) return;
      const mine = job;
      job.item = nextItem();
      if (!job.item) { finishJob(); return; }
      mine.playing = true;
      ui.progress(`🔧 ${ITEMS[job.item].name}`, 0);
      openDismantlingMinigame({ itemId: job.item }).then((result) => {
        if (job !== mine) return; // stopped meanwhile (left the cellar)
        if (!result) { finishJob(); return; } // Esc: nothing used up
        if (removeItem(mine.item, 1)) {
          for (const [metal, kg] of Object.entries(result.yields)) {
            addMetal(metal, kg);
            mine.got[metal] = (mine.got[metal] ?? 0) + kg;
          }
          mine.done += 1;
          burnFuel('electronicsBench'); // the soldering station drew power (also saves)
          autosave();
        }
        mine.playing = false; // on to the next one
      });
    },
    // Leaving the cellar: stop. Finished items are done, the rest stay in storage.
    reset() {
      use.reset();
      cancelDismantlingMinigame();
      if (job) finishJob();
    },
  };
}

// A plank desk on the left wall with a magnifier lamp, a small green board, a soldering iron and sorting tins.
function buildModel() {
  const g = new THREE.Group();
  g.position.set(-ROOM.w / 2 + 0.35, 0, -3.7);
  g.rotation.y = -Math.PI / 2; // front faces into the room
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.85, ...extra });
  const wood = mat(0x5a4632), dark = mat(0x2b2d27, { metalness: 0.6, roughness: 0.5 });
  const pcb = mat(0x3d5a3a), brass = mat(0xe0b25a, { metalness: 0.7, roughness: 0.4 }), tin = mat(0x8f8d84, { metalness: 0.6, roughness: 0.5 });
  const add = (geo, m, x, y, z) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    return mesh;
  };
  const W = 1.3, D = 0.62, H = 0.84;
  add(new THREE.BoxGeometry(W, 0.05, D), wood, 0, H - 0.025, 0);
  for (const x of [-W / 2 + 0.05, W / 2 - 0.05]) for (const z of [-D / 2 + 0.05, D / 2 - 0.05]) add(new THREE.BoxGeometry(0.06, H - 0.05, 0.06), wood, x, (H - 0.05) / 2, z);
  // The board being worked on, with a few chips and a copper trace.
  add(new THREE.BoxGeometry(0.28, 0.012, 0.2), pcb, -0.1, H + 0.006, 0.08);
  for (const [x, z] of [[-0.17, 0.05], [-0.07, 0.12], [-0.02, 0.04]]) add(new THREE.BoxGeometry(0.05, 0.016, 0.035), mat(0x14160f), x, H + 0.02, z);
  add(new THREE.BoxGeometry(0.2, 0.002, 0.008), mat(0xc87533, { metalness: 0.8 }), -0.1, H + 0.013, 0.14);
  // Soldering iron lying on a stand.
  add(new THREE.BoxGeometry(0.1, 0.03, 0.08), dark, 0.3, H + 0.015, 0.16);
  const iron = add(new THREE.CylinderGeometry(0.01, 0.014, 0.3, 8), mat(0x4a4f3f), 0.3, H + 0.06, 0.1);
  iron.rotation.z = Math.PI / 2 - 0.12;
  // Three sorting tins at the back: brass, silver, grey.
  [[brass, -0.45], [tin, -0.33], [dark, -0.21]].forEach(([m, x]) => add(new THREE.CylinderGeometry(0.05, 0.045, 0.05, 12), m, x, H + 0.025, -0.2));
  // Magnifier lamp: clamp, two arms and a lens ring over the board.
  add(new THREE.CylinderGeometry(0.05, 0.06, 0.03, 12), dark, 0.45, H + 0.015, -0.2);
  add(new THREE.CylinderGeometry(0.008, 0.008, 0.4, 6), dark, 0.45, H + 0.2, -0.2);
  const arm = add(new THREE.CylinderGeometry(0.008, 0.008, 0.5, 6), dark, 0.2, H + 0.4, -0.12);
  arm.rotation.z = Math.PI / 2 - 0.35;
  add(new THREE.TorusGeometry(0.1, 0.012, 8, 20), dark, -0.05, H + 0.34, 0.0).rotation.x = Math.PI / 2;
  const lens = add(new THREE.CircleGeometry(0.09, 20), new THREE.MeshStandardMaterial({ color: 0xc8d6e8, transparent: true, opacity: 0.25, roughness: 0.1 }), -0.05, H + 0.34, 0);
  lens.rotation.x = -Math.PI / 2;
  const light = new THREE.PointLight(0xffe3a8, 1.6, 2.4, 1.6);
  light.position.set(-0.05, H + 0.3, 0.05);
  g.add(light);
  // What you bump into (and what E looks at).
  const solid = new THREE.Mesh(new THREE.BoxGeometry(W, H, D), new THREE.MeshBasicMaterial({ visible: false }));
  solid.position.y = H / 2;
  g.add(solid);
  g.userData.solids = [solid];
  return g;
}
