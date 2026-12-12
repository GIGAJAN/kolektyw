// The old landline phone on a little wall shelf (#193): look at it and press the use key,
// a small menu offers three calls: the scrapyard, the pawnshop, the shady garage.
// Replaces the on-screen buttons that used to sit in the corner.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { ROOM } from './room.js';
import { playUI, makeBuffer, noise, env } from '../audio/audio.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const TAU = Math.PI * 2;
// On the right wall a few steps from the main door, at eye level (#201): the first thing you see coming in.
const X = ROOM.w / 2 - 0.16, Y = 1.35, Z = 0.55;

// The shelf sticks 30 cm out of the wall at head height: a solid box so you can't walk through it.
export const phoneCollider = () => new THREE.Box3(
  new THREE.Vector3(ROOM.w / 2 - 0.33, Y - 0.17, Z - 0.32), new THREE.Vector3(ROOM.w / 2, Y + 0.2, Z + 0.32));

function buildPhone() {
  const g = new THREE.Group();
  g.position.set(X, Y, Z);
  g.rotation.y = -Math.PI / 2; // faces into the room
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.6, ...extra });
  const wood = mat(0x5a4632, { roughness: 0.9 });
  const bakelite = mat(0x2b2d27, { roughness: 0.35 }); // dark bakelite
  const cream = mat(0xe8dfc8, { roughness: 0.8 });
  const brass = mat(0xe0b25a, { metalness: 0.7, roughness: 0.4 });
  const add = (geo, m, x, y, z, parent = g) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  };
  const box = (sx, sy, sz) => new THREE.BoxGeometry(sx, sy, sz);
  const cyl = (r, h, n = 14) => new THREE.CylinderGeometry(r, r, h, n);

  add(box(0.6, 0.03, 0.3), wood, 0, 0, 0);                                           // shelf board
  for (const x of [-0.22, 0.22]) add(box(0.03, 0.14, 0.2), wood, x, -0.085, -0.04);  // brackets
  add(box(0.24, 0.07, 0.22), bakelite, -0.08, 0.05, 0);                              // body
  add(box(0.2, 0.05, 0.17), bakelite, -0.08, 0.1, 0);                                // upper part
  add(cyl(0.065, 0.015), cream, -0.08, 0.128, 0);                                    // rotary dial, face up
  add(cyl(0.02, 0.018), bakelite, -0.08, 0.133, 0);                                  // dial centre
  for (let i = 0; i < 8; i++) {                                                      // finger holes
    const a = 0.5 + i * 0.6;
    add(cyl(0.009, 0.018, 8), bakelite, -0.08 + Math.cos(a) * 0.045, 0.133, Math.sin(a) * 0.045);
  }
  // Heavy handset lying in the cradle on top.
  const hs = new THREE.Group();
  hs.position.set(-0.08, 0.17, -0.06);
  g.add(hs);
  add(cyl(0.017, 0.2), bakelite, 0, 0, 0, hs).rotation.z = Math.PI / 2;
  for (const x of [-0.1, 0.1]) add(cyl(0.03, 0.04), bakelite, x, -0.012, 0, hs);     // ear and mouth pieces
  add(box(0.06, 0.012, 0.012), brass, 0, 0.02, 0, hs);                               // brass plate
  // Curly cord: little rings in a line from the body to the handset.
  for (let i = 0; i < 7; i++) {
    const ring = add(new THREE.TorusGeometry(0.014, 0.004, 5, 10), bakelite, 0.06 + i * 0.022, 0.07, 0.07 - i * 0.012);
    ring.rotation.y = Math.PI / 2;
  }
  return g;
}

// A short rotary dial and a ring: the dial ticking back, then one soft double-tone bell.
let dialBuffer = null;
function playDial() {
  if (!dialBuffer) {
    dialBuffer = makeBuffer(1.3, (t) => {
      let s = 0;
      for (let k = 0; k < 6; k++) { // the dial ticks back 6 times
        const u = t - 0.05 - k * 0.075;
        if (u >= 0) s += noise() * 0.5 * env(u, 0.0005, 0.012) + Math.sin(TAU * 1300 * u) * 0.2 * env(u, 0.0005, 0.01);
      }
      const r = t - 0.7; // then the line rings, a low warbling tone
      if (r >= 0) s += Math.sin(TAU * 425 * r) * (0.5 + 0.5 * Math.sin(TAU * 25 * r)) * 0.22 * env(r, 0.01, 0.35);
      return s;
    });
  }
  playUI(dialBuffer, { volume: 0.6 });
}

function createMenu(onPick) {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:flex-end;justify-content:center;' +
    'background:rgba(8,7,5,.94);font:14px monospace;color:#e8dfc8;padding-bottom:6vh;';
  root.innerHTML = `
    <div style="width:min(420px,94vw);background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:16px 18px;box-shadow:0 0 30px #000">
      <div style="font:bold 18px monospace;letter-spacing:2px;color:#e0b25a">☎ TELEFON</div>
      <div style="opacity:.7;margin:2px 0 10px">Do kogo dzwonisz?</div>
      <div data-list style="display:flex;flex-direction:column;gap:8px"></div>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:12px"></div>
    </div>`;
  document.body.appendChild(root);
  const btn = (label, bg, key) => {
    const b = document.createElement('button');
    b.textContent = label;
    b.style.cssText = `padding:8px 12px;cursor:pointer;color:#1d1a14;background:${bg};border:1px solid #8a6a2a;` +
      'border-radius:3px;font:bold 14px monospace;text-align:left;';
    b.addEventListener('click', (e) => { e.stopPropagation(); onPick(key); });
    return b;
  };
  const list = root.querySelector('[data-list]');
  for (const [label, key] of [['Skup złomu', 'scrapyard'], ['Lombard', 'pawnshop'], ['Garaż', 'garage']]) {
    list.appendChild(btn(`☎ ${label}`, '#e0b25a', key));
  }
  root.querySelector('[data-actions]').appendChild(btn('Odłóż słuchawkę (Esc)', '#8a8170', null));
  return root;
}

// calls: { scrapyard(), pawnshop(), garage() } open the matching screens.
export function createPhone(scene, camera, isPlaying, calls) {
  const model = buildPhone();
  scene.add(model);
  let isOpen = false;

  function close(call) {
    if (!isOpen) return;
    isOpen = false;
    root.style.display = 'none';
    closePanel('phone');
    if (call) { playDial(); calls[call]?.(); }
  }
  const root = createMenu(close);
  function open() {
    if (isOpen) return;
    isOpen = true;
    openPanel('phone'); // the panel takes the mouse
    root.style.display = 'flex';
  }

  // While the menu is open keys don't reach the game; Esc hangs up.
  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') close(null);
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  const use = createInteraction(camera, model, { text: 'Zadzwoń', maxDistance: 2.6, onUse: open });
  return {
    update() {
      if (isPlaying() && !isOpen) use.update();
      else use.reset();
    },
    reset() { use.reset(); close(null); },
  };
}
