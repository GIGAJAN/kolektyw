// The steel workbench (#342): a heavy table with a vise on the back wall. Look at it and press the use key:
// a list of things you can make from steel (recipes in src/data/crafting.js), your steel in kg, and a
// "Zrób" button per recipe. What is made shows in the cellar (refresh()): heavy bars over the windows, a
// riveted steel chest by the wardrobe, a rope with hooks on a nail. The roof rack shows only in the garage text.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { CRAFTING } from '../data/crafting.js';
import { openPanel, closePanel } from '../ui/uiLock.js';
import { ROOM, WINDOWS } from './room.js';
import { isCrafted, craft, steelKg } from './crafting.js';

const BENCH = { x: -0.62, z: -4.62 }; // back wall between the bed and the radio (x -0.75 cut into the bed)
const CHEST = { x: 3.62, z: 4.5 };    // on the floor beside the wardrobe (right wall)
const ROPE = { x: ROOM.w / 2 - 0.02, y: 1.55, z: -4.5 }; // a nail on the right wall

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.75, ...extra });
const steel = mat(0x2b2d27, { metalness: 0.6, roughness: 0.5 });
const rust = mat(0x5a3a26), wood = mat(0x5a4632), grey = mat(0x8f8d84, { metalness: 0.4 });

function add(parent, geo, m, x, y, z) {
  const mesh = new THREE.Mesh(geo, m);
  mesh.position.set(x, y, z);
  mesh.castShadow = mesh.receiveShadow = true;
  parent.add(mesh);
  return mesh;
}
const box = (w, h, d) => new THREE.BoxGeometry(w, h, d);

function buildBench() {
  const g = new THREE.Group();
  g.position.set(BENCH.x, 0, BENCH.z);
  const W = 1.2, D = 0.6, H = 0.9;
  add(g, box(W, 0.07, D), wood, 0, H - 0.035, 0);                        // thick plank top
  add(g, box(W + 0.02, 0.025, D + 0.02), steel, 0, H + 0.0125, 0);       // steel sheet on it
  for (const x of [-W / 2 + 0.05, W / 2 - 0.05]) for (const z of [-D / 2 + 0.05, D / 2 - 0.05]) add(g, box(0.08, H - 0.07, 0.08), wood, x, (H - 0.07) / 2, z);
  add(g, box(W - 0.1, 0.05, 0.05), wood, 0, 0.3, D / 2 - 0.05);          // lower brace
  add(g, box(0.1, 0.12, 0.14), steel, 0.4, H + 0.085, 0.1);              // vise body
  add(g, box(0.1, 0.07, 0.06), steel, 0.4, H + 0.13, 0.22);              // movable jaw
  add(g, new THREE.CylinderGeometry(0.012, 0.012, 0.22, 6), steel, 0.4, H + 0.09, 0.3).rotation.x = Math.PI / 2; // screw
  add(g, box(0.3, 0.012, 0.18), rust, -0.2, H + 0.031, 0);               // a steel plate waiting to be cut
  add(g, box(0.14, 0.03, 0.03), grey, -0.42, H + 0.04, 0.15);            // a file
  const solid = new THREE.Mesh(box(W, H, D), new THREE.MeshBasicMaterial({ visible: false }));
  solid.position.y = H / 2;
  g.add(solid);
  return { group: g, solid };
}

// Heavy extra grille on the inside of each window: thick flat bars, a cross rail, a bolted frame.
function buildBars() {
  const g = new THREE.Group();
  for (const { x, width, bottom, top } of WINDOWS) {
    const hgt = top - bottom, cy = (bottom + top) / 2, z = -ROOM.d / 2 + 0.04;
    for (let i = 0; i < 4; i++) add(g, box(0.035, hgt + 0.06, 0.035), steel, x - width / 2 + (width / 5) * (i + 1), cy, z);
    for (const dy of [-hgt / 3, hgt / 3]) add(g, box(width + 0.1, 0.04, 0.04), steel, x, cy + dy, z + 0.015);
    for (const sx of [-1, 1]) add(g, box(0.05, hgt + 0.1, 0.05), steel, x + sx * (width / 2 + 0.02), cy, z + 0.01); // frame uprights
  }
  g.visible = false;
  return g;
}

function buildChest() {
  const g = new THREE.Group();
  g.position.set(CHEST.x, 0, CHEST.z);
  g.rotation.y = -Math.PI / 2; // front faces into the room
  add(g, box(0.8, 0.45, 0.5), steel, 0, 0.225, 0);
  add(g, box(0.82, 0.06, 0.52), steel, 0, 0.48, 0);                      // lid
  for (const x of [-0.28, 0.28]) add(g, box(0.07, 0.5, 0.54), rust, x, 0.25, 0); // bands
  for (const x of [-0.28, 0.28]) for (const y of [0.08, 0.4]) for (const z of [-0.2, 0.2]) add(g, box(0.03, 0.03, 0.02), grey, x, y, z + (z > 0 ? 0.27 : -0.27)); // rivets
  add(g, box(0.1, 0.12, 0.04), grey, 0, 0.42, 0.275);                    // lock plate
  g.visible = false;
  return g;
}

function buildRope() {
  const g = new THREE.Group();
  g.position.set(ROPE.x, ROPE.y, ROPE.z);
  g.rotation.y = -Math.PI / 2; // hangs on the right wall, facing -x... into the room
  add(g, new THREE.CylinderGeometry(0.012, 0.012, 0.1, 6), steel, 0, 0.2, 0.03).rotation.x = Math.PI / 2; // the nail
  const coil = add(g, new THREE.TorusGeometry(0.17, 0.035, 6, 14), wood, 0, 0, 0.05);   // coiled rope
  coil.scale.y = 1.4;
  add(g, new THREE.TorusGeometry(0.12, 0.03, 6, 12), wood, 0, 0, 0.09).scale.y = 1.3;
  for (const x of [-0.08, 0.08]) { // two steel hooks hanging from it
    add(g, box(0.02, 0.2, 0.02), steel, x, -0.3, 0.07);
    const hook = add(g, new THREE.TorusGeometry(0.04, 0.012, 5, 8, Math.PI * 1.5), steel, x, -0.42, 0.07);
    hook.rotation.z = Math.PI;
  }
  g.visible = false;
  return g;
}

function createPanel() {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.9);font:14px monospace;color:#e8dfc8;';
  root.innerHTML = `
    <div style="width:min(560px,94vw);max-height:92vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:18px 20px;box-shadow:0 0 30px #000">
      <div style="font:bold 20px monospace;letter-spacing:2px;color:#e0b25a">STÓŁ ŚLUSARSKI</div>
      <div style="opacity:.7;margin:2px 0 10px">Stal na sprzęt albo na windę. Każdą rzecz zrobisz raz.</div>
      <div data-list></div>
      <div data-steel style="margin-top:12px;font-weight:bold;color:#f0d68a"></div>
      <div data-note style="min-height:18px;margin-top:8px"></div>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:10px"></div>
    </div>`;
  document.body.appendChild(root);
  return { root, list: root.querySelector('[data-list]'), steel: root.querySelector('[data-steel]'), note: root.querySelector('[data-note]'), actions: root.querySelector('[data-actions]') };
}

const btnCss = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;border-radius:3px;font:bold 13px monospace;white-space:nowrap';

// colliders: the cellar's list; the chest is added to it once made, so you can't walk through it.
export function createCraftBench(scene, camera, isPlaying, colliders, sfx = {}) {
  const { group, solid } = buildBench();
  const bars = buildBars(), chest = buildChest(), rope = buildRope();
  scene.add(group, bars, chest, rope);
  const chestBox = new THREE.Box3(new THREE.Vector3(CHEST.x - 0.3, 0, CHEST.z - 0.42), new THREE.Vector3(CHEST.x + 0.3, 0.5, CHEST.z + 0.42));
  group.updateMatrixWorld(true);
  const benchBox = new THREE.Box3().setFromObject(solid);
  colliders.push(benchBox);

  function refresh() {
    bars.visible = isCrafted('window_bars');
    chest.visible = isCrafted('strong_chest');
    rope.visible = isCrafted('rope_ladder');
    const has = colliders.includes(chestBox);
    if (chest.visible && !has) colliders.push(chestBox);
    else if (!chest.visible && has) colliders.splice(colliders.indexOf(chestBox), 1);
  }
  refresh();

  const panel = createPanel();
  let isOpen = false;
  function render(message = '', good = false) {
    panel.list.innerHTML = '';
    for (const [id, r] of Object.entries(CRAFTING)) {
      const row = document.createElement('div');
      row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:10px 0;border-bottom:1px dashed #5a5040;';
      const info = document.createElement('div');
      info.style.flex = '1';
      info.innerHTML = `<b>${r.name}</b> <span style="color:#e0b25a">· ${r.steel} kg stali</span><br><span style="opacity:.8;font-size:12px">${r.desc}</span>`;
      row.appendChild(info);
      const done = isCrafted(id), enough = steelKg() >= r.steel - 1e-9;
      const b = document.createElement('button');
      b.textContent = done ? 'Zrobione' : 'Zrób';
      b.disabled = done || !enough;
      b.style.cssText = btnCss + (b.disabled ? ';opacity:.45;cursor:default' : '');
      b.addEventListener('click', () => {
        const res = craft(id);
        if (res.ok) { refresh(); sfx.shopBuy?.(); } else sfx.shopFail?.();
        render(res.message, res.ok);
      });
      row.appendChild(b);
      panel.list.appendChild(row);
    }
    panel.steel.textContent = `Masz: ${Math.round(steelKg() * 10) / 10} kg stali`;
    panel.note.textContent = message;
    panel.note.style.color = good ? '#9fdc7a' : '#ff8a3c';
  }
  function open() {
    if (isOpen) return;
    isOpen = true;
    openPanel('craftBench');
    render();
    panel.root.style.display = 'flex';
  }
  function close() {
    isOpen = false;
    panel.root.style.display = 'none';
    closePanel('craftBench');
  }
  const closeBtn = document.createElement('button');
  closeBtn.textContent = 'Wróć do piwnicy (Esc)';
  closeBtn.style.cssText = btnCss.replace('#e0b25a', '#8a8170');
  closeBtn.addEventListener('click', (e) => { e.stopPropagation(); close(); });
  panel.actions.appendChild(closeBtn);
  // While the panel is open keys don't reach the game; Esc closes it.
  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  const use = createInteraction(camera, group, { text: 'Stół ślusarski: zrób sprzęt ze stali', maxDistance: 2.6, onUse: open });
  return {
    object: group, refresh,
    update() { if (isPlaying() && !isOpen) use.update(); else use.reset(); },
    reset() { use.reset(); close(); },
  };
}
