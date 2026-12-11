// A shabby mattress on pallets in the back-left corner (#201): look at it, press the use key,
// pick how long to sleep. The screen fades to black, the world clock jumps forward
// (src/world/clock.js), and a short note says when you woke up. Long sleeps calm the neighbours.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { advanceMinutes, minutesUntil, clockText, now } from '../world/clock.js';
import { coolDownHeat } from './heat.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

// Where it lies: along the back wall, left of centre (#214: moved off the electronics bench at x -3.65, z -3.7; clear of the windows' wall space, the radio table at x 0.9 and the walking lane).
// Pushed left (x -1.9 -> -2.28) so it no longer runs into the steel workbench (#342); its left end now just clears the electronics bench.
export const BED = { x: -2.28, z: -4.45, w: 1.9, d: 0.9 };
export const bedCollider = () => new THREE.Box3(
  new THREE.Vector3(BED.x - BED.w / 2 - 0.05, 0, BED.z - BED.d / 2 - 0.05),
  new THREE.Vector3(BED.x + BED.w / 2 + 0.05, 0.6, BED.z + BED.d / 2 + 0.05));

const FADE_MS = 1000;
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const hhmm = (min) => clockText(min).padStart(5, '0'); // '07:00'
const dayMonth = (date) => `${date.day} ${date.text.split(' ')[1]}`; // '15 października'

function buildBed() {
  const g = new THREE.Group();
  g.position.set(BED.x, 0, BED.z);
  const mat = (color) => new THREE.MeshStandardMaterial({ color, roughness: 1 });
  const wood = mat(0x5a4632), mattress = mat(0xcdb98a), stain = mat(0x5a4632), blanket = mat(0x4a4f3f), pillow = mat(0xe8dfc8);
  const add = (sx, sy, sz, x, y, z, m, ry = 0) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), m);
    mesh.position.set(x, y, z);
    mesh.rotation.y = ry;
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    return mesh;
  };
  // Two pallets: three runners and a few planks on top of each.
  for (const px of [-0.48, 0.48]) {
    for (const rz of [-0.36, 0, 0.36]) add(0.9, 0.08, 0.08, px, 0.04, rz, wood);
    for (let i = 0; i < 4; i++) add(0.2, 0.03, 0.86, px - 0.33 + i * 0.22, 0.095, 0, wood);
  }
  add(1.8, 0.14, 0.8, 0, 0.19, 0, mattress);                 // thin old mattress
  add(0.35, 0.005, 0.3, -0.3, 0.262, 0.12, stain, 0.4);       // stains
  add(0.22, 0.005, 0.18, 0.45, 0.262, -0.2, stain, -0.3);
  add(0.86, 0.06, 0.78, 0.45, 0.28, 0, blanket, 0.03);        // rough blanket, bunched on the right half
  add(0.3, 0.05, 0.7, 0.0, 0.27, 0, blanket, 0.05);           // fold across the middle
  add(0.4, 0.1, 0.3, -0.65, 0.3, 0, pillow, 0.1);             // flat pillow at the head
  return g;
}

function createPanel(onPick) {
  const root = document.createElement('div');
  // Nearly opaque so the pause screen (shown whenever the mouse is free) doesn't peek through.
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:flex-end;justify-content:center;' +
    'background:rgba(8,7,5,.94);font:14px monospace;color:#e8dfc8;padding-bottom:6vh;';
  root.innerHTML = `
    <div style="width:min(420px,94vw);background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:16px 18px;box-shadow:0 0 30px #000">
      <div style="font:bold 18px monospace;letter-spacing:2px;color:#e0b25a">ŚPIJ</div>
      <div data-time style="opacity:.7;margin:2px 0 10px"></div>
      <div data-list style="display:flex;flex-direction:column;gap:8px"></div>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:12px"></div>
    </div>`;
  document.body.appendChild(root);
  const btn = (label, bg, pick) => {
    const b = document.createElement('button');
    b.textContent = label;
    b.style.cssText = `padding:8px 12px;cursor:pointer;color:#1d1a14;background:${bg};border:1px solid #8a6a2a;` +
      'border-radius:3px;font:bold 14px monospace;text-align:left;';
    b.addEventListener('click', (e) => { e.stopPropagation(); onPick(pick); });
    return b;
  };
  const list = root.querySelector('[data-list]');
  for (const [label, key] of [['Do rana (07:00)', 'morning'], ['Do wieczora (20:00)', 'evening'], ['3 godziny', 'short']]) {
    list.appendChild(btn(label, '#e0b25a', key));
  }
  root.querySelector('[data-actions]').appendChild(btn('Wstań (Esc)', '#8a8170', null));
  return { root, time: root.querySelector('[data-time]') };
}

function createFade() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;inset:0;z-index:30;display:none;align-items:center;justify-content:center;' +
    `background:#000;opacity:0;transition:opacity ${FADE_MS}ms;color:#e8dfc8;font:16px monospace;text-align:center;pointer-events:none;`;
  document.body.appendChild(el);
  return el;
}

// canSleep(): false e.g. during the militia raid.
export function createBed(scene, camera, isPlaying, canSleep = () => true) {
  const model = buildBed();
  scene.add(model);
  let isOpen = false, busy = false;

  const panel = createPanel((key) => (key ? sleep(key) : close()));
  const fade = createFade();

  function open() {
    if (isOpen || busy || !canSleep()) return;
    isOpen = true;
    openPanel('bed'); // the panel takes the mouse
    const n = now();
    panel.time.textContent = `Jest ${hhmm(n.minutes)}, ${n.date.weekdayName} ${n.date.text}`;
    panel.root.style.display = 'flex';
  }
  function close() {
    isOpen = false;
    panel.root.style.display = 'none';
    closePanel('bed');
  }

  async function sleep(key) {
    if (busy || !canSleep()) return;
    const target = { morning: 7 * 60, evening: 20 * 60 }[key];
    const minutes = target === undefined ? 180 : minutesUntil(target);
    close();
    busy = true;
    fade.textContent = '';
    fade.style.display = 'flex';
    void fade.offsetWidth; // let the browser see opacity 0 first, so the fade animates
    fade.style.opacity = '1';
    await wait(FADE_MS + 200);
    advanceMinutes(minutes);
    if (minutes >= 360) coolDownHeat(); // a night's rest: the neighbours forget a little
    const n = now();
    fade.textContent = target === undefined
      ? `Spałeś 3 godziny. Jest ${hhmm(n.minutes)}, ${dayMonth(n.date)}`
      : `Spałeś do ${hhmm(n.minutes)}, ${dayMonth(n.date)}`;
    await wait(1800);
    fade.style.opacity = '0';
    busy = false; // you can move as soon as the screen starts to brighten (#214); the overlay ignores the mouse
    await wait(FADE_MS);
    if (!busy) fade.style.display = 'none'; // unless you fell asleep again meanwhile
  }

  // While the panel is open or you're asleep, keys don't reach the game. Esc gets up.
  const swallowKeys = (e) => {
    if (!isOpen && !busy) return;
    if (isOpen && e.code === 'Escape' && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  const use = createInteraction(camera, model, { text: 'Prześpij się', maxDistance: 2.6, onUse: open });
  return {
    update() {
      if (isPlaying() && !isOpen && !busy && canSleep()) use.update();
      else use.reset();
      if (isOpen && !canSleep()) close();
    },
    reset() { use.reset(); close(); },
  };
}
