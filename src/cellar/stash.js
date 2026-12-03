// The stash (#214): an old wooden wardrobe on the right wall, between the door and the chemistry table.
// Look at it and press the use key: a read-only overview of everything stored in the cellar
// (items with weights, metals in kg, money). Same panel pattern as the phone and the bed: Esc closes.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state, inventoryWeight } from '../state.js';
import { ROOM } from './room.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const X = ROOM.w / 2 - 0.28, Z = 3.3; // centre of the wardrobe (0.55 deep, 1.0 wide)
export const stashCollider = () => new THREE.Box3(new THREE.Vector3(X - 0.3, 0, Z - 0.55), new THREE.Vector3(ROOM.w / 2, 1.9, Z + 0.55));

const kg = (n) => String(Math.round(n * 100) / 100);
const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;

function buildStash() {
  const g = new THREE.Group();
  g.position.set(X, 0, Z);
  g.rotation.y = -Math.PI / 2; // front faces into the room
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.9, ...extra });
  const wood = mat(0x5a4632), dark = mat(0x3e3022), brass = mat(0xe0b25a, { metalness: 0.6, roughness: 0.5 });
  const add = (sx, sy, sz, x, y, z, m) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    return mesh;
  };
  const W = 1.0, D = 0.55, H = 1.85;
  add(W, H - 0.12, D, 0, 0.12 + (H - 0.12) / 2, 0, wood);          // carcass
  for (const x of [-W / 2 + 0.05, W / 2 - 0.05]) for (const z of [-D / 2 + 0.05, D / 2 - 0.05]) add(0.07, 0.12, 0.07, x, 0.06, z, dark); // stubby feet
  add(W + 0.06, 0.05, D + 0.04, 0, H + 0.025, 0, dark);             // cornice
  const doorY = 0.12 + (H - 0.3) / 2 + 0.05;
  for (const x of [-0.25, 0.25]) add(0.46, H - 0.3, 0.03, x, doorY, D / 2 + 0.005, dark); // two door panels
  add(0.02, H - 0.2, 0.04, 0, 0.12 + (H - 0.2) / 2, D / 2 + 0.01, mat(0x14160f));       // dark gap between the doors
  for (const x of [-0.07, 0.07]) add(0.025, 0.14, 0.03, x, 1.0, D / 2 + 0.04, brass);   // two dull handles
  add(0.3, 0.04, 0.02, 0.25, 0.9, D / 2 + 0.03, mat(0xcdb98a));     // a strip of paper tape on the right door
  return g;
}

function createPanel() {
  const root = document.createElement('div');
  // Nearly opaque so the pause screen (shown whenever the mouse is free) doesn't peek through.
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:flex-end;justify-content:center;' +
    'background:rgba(8,7,5,.94);font:14px monospace;color:#e8dfc8;padding-bottom:6vh;';
  root.innerHTML = `
    <div style="width:min(420px,94vw);max-height:80vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:16px 18px;box-shadow:0 0 30px #000">
      <div style="font:bold 18px monospace;letter-spacing:2px;color:#e0b25a">SZAFA</div>
      <div style="opacity:.7;margin:2px 0 10px">Wszystko, co masz w piwnicy</div>
      <pre data-body style="margin:0;white-space:pre-wrap;font:14px/1.5 monospace"></pre>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:12px"></div>
    </div>`;
  document.body.appendChild(root);
  return { root, body: root.querySelector('[data-body]'), actions: root.querySelector('[data-actions]') };
}

function overview() {
  const lines = [`Pieniądze: ${rub(state.money)}`, '', `Rzeczy (${kg(inventoryWeight())} kg):`];
  if (state.inventory.length === 0) lines.push('  (pusto)');
  for (const e of state.inventory) {
    const it = ITEMS[e.item];
    lines.push(`  ${e.count}× ${it.name} · ${kg(it.weightKg * e.count)} kg`);
  }
  lines.push('', 'Metal do sprzedania:');
  const metals = Object.entries(state.metals);
  if (metals.length === 0) lines.push('  (brak)');
  for (const [id, amount] of metals) lines.push(`  ${kg(amount)} kg ${METALS[id].name}`);
  return lines.join('\n');
}

export function createStash(scene, camera, isPlaying) {
  const model = buildStash();
  scene.add(model);
  let isOpen = false;
  const panel = createPanel();

  function close() {
    isOpen = false;
    panel.root.style.display = 'none';
    closePanel('stash'); // harmless if it wasn't open (reset() calls this too)
  }
  const closeBtn = document.createElement('button');
  closeBtn.textContent = 'Zamknij (Esc)';
  closeBtn.style.cssText = 'padding:8px 12px;cursor:pointer;color:#1d1a14;background:#8a8170;border:1px solid #8a6a2a;' +
    'border-radius:3px;font:bold 14px monospace;text-align:left;';
  closeBtn.addEventListener('click', (e) => { e.stopPropagation(); close(); });
  panel.actions.appendChild(closeBtn);

  function open() {
    if (isOpen) return;
    isOpen = true;
    openPanel('stash'); // the panel takes the mouse (src/ui/uiLock.js)
    panel.body.textContent = overview();
    panel.root.style.display = 'flex';
  }

  // While the panel is open keys don't reach the game; Esc closes it.
  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  const use = createInteraction(camera, model, { text: 'Zajrzyj do szafy', maxDistance: 2.6, onUse: open });
  return {
    update() {
      if (isPlaying() && !isOpen) use.update();
      else use.reset();
    },
    reset() { use.reset(); close(); },
  };
}
