// The chemical lab (#35), on the front wall by the right corner. Level 1 is a plank table with plastic
// tubs; the glass set (2) and the fume hood (3) are added by upgradeVisuals.js. Look at it and press E:
// pick one of your electronics boards and dissolve its gold, palladium and silver in the minigame
// (src/minigames/chemLab.js). Metals go to your stock, fumes raise Heat, and the fume hood burns generator fuel.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state, removeItem, addMetal } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { addHeat } from '../market/heatHook.js';
import { ROOM } from './room.js';
import { createWorkUI } from './workUI.js';
import { burnFuel, noPowerNote } from './power.js';
import { openChemLabMinigame, cancelChemLabMinigame, labTargets } from '../minigames/chemLab.js';

// Boards the lab can use, cheapest first (so you practise recipes on a TV, not on a radar board).
const boards = () => state.inventory.map((e) => e.item)
  .filter((id) => ITEMS[id].kind === 'electronics' && Object.keys(labTargets(id)).length > 0)
  .sort((a, b) => worth(a) - worth(b));
const worth = (id) => Object.entries(labTargets(id)).reduce((s, [m, kg]) => s + kg * METALS[m].pricePerKg, 0);

const gramsText = (y) => Object.entries(y).map(([m, kg]) => `${(kg * 1000).toFixed(1)} g ${METALS[m].name}`).join(', ');

// Builds the table, adds it to `scene` and its collision box to `solids`.
// Returns { object, update(), reset() }.
export function createChemLab(scene, camera, isPlaying, solids = []) {
  const g = new THREE.Group();
  g.position.set(2.4, 0, ROOM.d / 2 - 0.42);
  g.rotation.y = Math.PI; // front faces into the room
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.85, ...extra });
  const wood = mat(0x5a4632), moss = mat(0x8a9174), dark = mat(0x2b2d27), brass = mat(0xe0b25a, { metalness: 0.5 });
  const add = (geo, m, x, y, z) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    return mesh;
  };
  const W = 1.3, D = 0.6, H = 0.84;
  add(new THREE.BoxGeometry(W, 0.05, D), wood, 0, H - 0.025, 0);
  for (const x of [-W / 2 + 0.05, W / 2 - 0.05]) for (const z of [-D / 2 + 0.05, D / 2 - 0.05]) add(new THREE.BoxGeometry(0.06, H - 0.05, 0.06), wood, x, (H - 0.05) / 2, z);
  // Three plastic tubs, one per bath: moss, brass-dull and dark (rust-brown label strip on each).
  [[moss, -0.4], [brass, -0.15], [dark, 0.1]].forEach(([m, x]) => {
    add(new THREE.BoxGeometry(0.22, 0.12, 0.3), m, x, H + 0.06, 0.05);
    add(new THREE.BoxGeometry(0.2, 0.005, 0.28), mat(0x14160f), x, H + 0.12, 0.05); // dark liquid
    add(new THREE.BoxGeometry(0.06, 0.04, 0.005), mat(0x8a4a35), x, H + 0.07, 0.205);
  });
  add(new THREE.CylinderGeometry(0.05, 0.06, 0.2, 10), mat(0x8f8d84), 0.42, H + 0.1, 0.05); // plastic jug
  g.updateMatrixWorld(true);
  const solid = new THREE.Mesh(new THREE.BoxGeometry(W, H, D), new THREE.MeshBasicMaterial({ visible: false }));
  solid.position.y = H / 2;
  g.add(solid);
  solids.push(solid);
  scene.add(g);

  const ui = createWorkUI({ text: '#e8dfc8', border: '#8f8d84', fill: '#9fdc7a' });
  let busy = false;
  const use = createInteraction(camera, g, {
    text: 'Rozpuść metale szlachetne (laboratorium)',
    maxDistance: 2.4,
    onUse() {
      if (busy) return;
      const items = [...new Set(boards())];
      if (items.length === 0) {
        ui.message('Nie masz płyt z metalami szlachetnymi do rozpuszczenia. Szukaj starej elektroniki.', '#e8c98a');
        return;
      }
      const note = noPowerNote('chemLab'); // level 3 without generator fuel
      if (note) ui.message(note, '#e8c98a');
      busy = true;
      openChemLabMinigame({ items }).then((r) => {
        busy = false;
        if (!r || !removeItem(r.itemId, 1)) return; // Esc before any bath: nothing used up
        for (const [m, kg] of Object.entries(r.yields)) addMetal(m, kg);
        burnFuel('chemLab', r.runs); // the extractor fan ran (level 3)
        addHeat(r.heat);
        autosave();
        const got = Object.keys(r.yields).length ? `→ ${gramsText(r.yields)}` : '→ nic nie odzyskano';
        ui.message(`Rozpuszczono: ${ITEMS[r.itemId].name} ${got}` + (r.heat >= 1 && typeof state.heat === 'number' ? ' (opary podniosły Heat)' : ''),
          r.heat >= 1 ? '#ff8a6a' : '#e8dfc8');
      });
    },
  });

  return {
    object: g,
    update() { if (isPlaying()) use.update(); else use.reset(); },
    reset() { use.reset(); cancelChemLabMinigame(); },
  };
}
