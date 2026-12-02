// Heat: how suspicious the neighbours are. Burning cable sends black smoke
// up the stovepipe (the more plastic, the more smoke), which raises Heat.
// It cools down a bit every day. Stripping on the bench makes no smoke.
// What happens when it gets too high (a milicja raid) comes later, in #29.
import { HEAT } from '../data/cellar.js';
import { state } from '../state.js';

const clamp = (n) => Math.max(0, Math.min(100, n));

// Called after burning. Returns how much Heat was added.
export function addSmoke(plasticKg) {
  const before = state.heat;
  state.heat = clamp(state.heat + plasticKg * HEAT.perKgPlastic);
  return Math.round(state.heat - before);
}

// Called once per new day.
export function coolDownHeat() {
  state.heat = clamp(state.heat - HEAT.dailyCooldown);
}

// What the neighbours are up to at this level.
export function heatMood(heat = state.heat) {
  if (heat < 25) return { text: 'spokój, nikt nic nie czuje', color: '#9fbf6a' };
  if (heat < 50) return { text: 'sąsiadka pyta, czym tu tak śmierdzi', color: '#e0c25a' };
  if (heat < 75) return { text: 'dozorca węszy pod drzwiami', color: '#e0903a' };
  return { text: 'ktoś dzwoni na milicję!', color: '#e0583b' };
}

// Cellar screen, bottom-left above the key hints: "🌫️ Heat ▓▓▓░░ 45 · dozorca węszy…".
export function createHeatMeter() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:16px;bottom:36px;display:none;pointer-events:none;' +
    'font:bold 13px monospace;color:#ddd6c4;text-shadow:0 0 6px #000;';
  el.innerHTML = '<span>🌫️ Heat</span> <span style="display:inline-block;vertical-align:middle;width:120px;height:8px;margin:0 6px;' +
    'background:rgba(0,0,0,.5);border:1px solid #6b604c"><span style="display:block;height:100%;width:0"></span></span>' +
    '<span></span> <span style="font-weight:normal"></span>';
  document.body.appendChild(el);
  const [, track, number, mood] = el.children;
  const bar = track.firstChild;
  let shown = null;

  return {
    show(visible) { el.style.display = visible ? 'block' : 'none'; },
    update() {
      const h = Math.round(state.heat);
      if (h === shown) return;
      shown = h;
      const m = heatMood(h);
      bar.style.width = `${h}%`;
      bar.style.background = m.color;
      number.textContent = h;
      mood.textContent = `· ${m.text}`;
      mood.style.color = m.color;
    },
  };
}
