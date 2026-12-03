// Heat: how suspicious the neighbours are. Burning cable sends black smoke
// up the stovepipe (the more plastic, the more smoke), which raises Heat.
// It cools down a bit every day. Stripping on the bench makes no smoke.
// This is the ONE place that changes Heat: smoke, shady buyers, chemistry
// fumes and the elevator all call addHeat() (market/heatHook.js re-exports it).
// What happens when it gets too high (a milicja raid) lives in police.js (#29).
import { HEAT } from '../data/cellar.js';
import { POLICE } from '../data/police.js';
import { state } from '../state.js';
import { effectsOf } from './upgrades.js';

const clamp = (n) => Math.max(0, Math.min(100, n));

// Adds Heat (can be negative). Returns how much it really changed (after the 0-100 limit).
export function addHeat(n) {
  const before = state.heat;
  state.heat = clamp(state.heat + n);
  return state.heat - before;
}

// The Heat everybody reacts to: the real Heat plus the summons penalty while the summons is
// unpaid (src/cellar/komisariat.js). state.heat itself is never changed by it.
export function effectiveHeat() {
  return clamp(state.heat + (state.summons ? POLICE.summonsHeat : 0));
}

// Called after burning. The brick stove's chimney (smokeFactor) means less smoke.
// Returns how much Heat was added.
export function addSmoke(plasticKg) {
  const factor = effectsOf('stove').smokeFactor ?? 1;
  return Math.round(addHeat(plasticKg * HEAT.perKgPlastic * factor));
}

// Called once per new day.
export function coolDownHeat() {
  state.heat = clamp(state.heat - HEAT.dailyCooldown);
}

// What the neighbours are up to at this level.
export function heatMood(heat = effectiveHeat()) {
  // Moodboard colours: good-news green, brass, fire orange, warning red.
  if (heat < 25) return { text: 'spokój, nikt nic nie czuje', color: '#9fdc7a' };
  if (heat < 50) return { text: 'sąsiadka pyta, czym tu tak śmierdzi', color: '#e0b25a' };
  if (heat < 75) return { text: 'dozorca węszy pod drzwiami', color: '#ff8a3c' };
  return { text: 'ktoś dzwoni na milicję!', color: '#ff8a6a' };
}

// Cellar screen, bottom-left above the key hints: "🌫️ Heat ▓▓▓░░ 45 · dozorca węszy…".
export function createHeatMeter() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:16px;bottom:36px;display:none;pointer-events:none;' +
    'font:bold 13px monospace;color:#e8dfc8;text-shadow:0 0 6px #000;';
  el.innerHTML = '<span>🌫️ Heat</span> <span style="display:inline-block;vertical-align:middle;width:120px;height:8px;margin:0 6px;' +
    'background:#26221b;border:1px solid #5a4632"><span style="display:block;height:100%;width:0"></span></span>' +
    '<span></span> <span style="font-weight:normal"></span>';
  document.body.appendChild(el);
  const [, track, number, mood] = el.children;
  const bar = track.firstChild;
  let shown = null;
  const note = document.createElement('span');
  note.style.cssText = 'margin-left:8px;font-weight:normal;color:#ff8a3c';
  el.appendChild(note);

  return {
    show(visible) { el.style.display = visible ? 'block' : 'none'; },
    update() {
      const h = Math.round(effectiveHeat());
      const key = `${h}${state.summons ? 's' : ''}`;
      if (key === shown) return;
      shown = key;
      note.textContent = state.summons ? `· wezwanie: +${POLICE.summonsHeat}` : '';
      const m = heatMood(h);
      bar.style.width = `${h}%`;
      bar.style.background = m.color;
      number.textContent = h;
      mood.textContent = `· ${m.text}`;
      mood.style.color = m.color;
    },
  };
}
