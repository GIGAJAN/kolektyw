// Player settings: volumes, mouse, invert Y, controls hint. Saved in the browser (not in the save game)
// and applied live. The screen itself is opened with openSettings() from the title and pause menus.
import * as THREE from 'three';
import { SETTINGS_KEY, SLIDERS, TOGGLES } from '../data/settings.js';
import { PLAYER } from '../data/player.js';
import { setMasterVolume, setSfxVolume } from '../audio/audio.js';
import { setMusicVolume } from '../audio/music.js';
import { modal, COLORS } from './menuKit.js';

const defaults = () => Object.fromEntries([...SLIDERS, ...TOGGLES].map((d) => [d.key, d.def]));
export const settings = defaults();

// Read what was saved before; anything missing or damaged keeps its default.
try {
  const saved = JSON.parse(localStorage.getItem(SETTINGS_KEY));
  if (saved && typeof saved === 'object') {
    for (const d of SLIDERS) if (Number.isFinite(saved[d.key])) settings[d.key] = Math.min(d.max, Math.max(d.min, saved[d.key]));
    for (const d of TOGGLES) if (typeof saved[d.key] === 'boolean') settings[d.key] = saved[d.key];
  }
} catch { /* no storage: defaults */ }

function persist() {
  try { localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings)); } catch { /* fine */ }
}

// Pushes every setting into the game. Audio setters work even before the sound system starts.
export function applySettings() {
  setMasterVolume(settings.master);
  setMusicVolume(settings.music);
  setSfxVolume(settings.sfx);
  PLAYER.mouseSensitivity = settings.mouse; // playerControls reads this on every mouse move
  const hint = document.getElementById('hint');
  if (hint) hint.style.visibility = settings.hint ? '' : 'hidden';
}

// Invert Y: PointerLockControls can't flip one axis, so after each mouse move we mirror the pitch change.
export function installInvertY(camera) {
  const euler = new THREE.Euler(0, 0, 0, 'YXZ');
  let before = 0;
  document.addEventListener('mousemove', () => { euler.setFromQuaternion(camera.quaternion); before = euler.x; }, true);
  document.addEventListener('mousemove', () => {
    if (!settings.invertY || !document.pointerLockElement) return;
    euler.setFromQuaternion(camera.quaternion);
    euler.x = Math.max(-Math.PI / 2, Math.min(Math.PI / 2, before - (euler.x - before)));
    camera.quaternion.setFromEuler(euler);
  });
}

export function openSettings(z = 40) {
  return modal(z, 'Ustawienia', (body) => {
    for (const d of SLIDERS) {
      const row = document.createElement('label');
      row.style.cssText = 'display:flex;align-items:center;gap:12px;';
      const name = document.createElement('span');
      name.textContent = d.label;
      name.style.flex = '1';
      const input = document.createElement('input');
      Object.assign(input, { type: 'range', min: d.min, max: d.max, step: d.step, value: settings[d.key] });
      input.style.cssText = `width:170px;accent-color:${COLORS.brass};cursor:pointer;`;
      const val = document.createElement('span');
      val.style.cssText = 'width:46px;text-align:right;';
      const show = () => { val.textContent = Math.round((settings[d.key] / d.shown) * 100) + '%'; };
      input.addEventListener('input', () => { settings[d.key] = Number(input.value); show(); applySettings(); persist(); });
      show();
      row.append(name, input, val);
      body.appendChild(row);
    }
    for (const d of TOGGLES) {
      const row = document.createElement('label');
      row.style.cssText = 'display:flex;align-items:center;gap:12px;cursor:pointer;';
      const box = document.createElement('input');
      Object.assign(box, { type: 'checkbox', checked: settings[d.key] });
      box.style.cssText = `accent-color:${COLORS.brass};width:18px;height:18px;cursor:pointer;`;
      box.addEventListener('change', () => { settings[d.key] = box.checked; applySettings(); persist(); });
      const name = document.createElement('span');
      name.textContent = d.label;
      row.append(box, name);
      body.appendChild(row);
    }
  });
}
