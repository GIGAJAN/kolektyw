// The watch in the top-right corner, in every view (cellar, courtyard, raids):
// "🕗 21:07 · wt. 14.10" from the world clock. A raid can add a second part next to it
// (the battery: setClockExtra('🔋 62%')) and flash a short warning under it (flashClockNote).
import { state } from '../state.js';
import { clockText } from '../world/clock.js';
import { dateOf } from '../world/calendar.js';

const WEEKDAYS = ['niedz.', 'pon.', 'wt.', 'śr.', 'czw.', 'pt.', 'sob.'];

let el = null;
let extra = '', extraColor = '';
let note = '', noteUntil = 0;
let last = '';

/** Something to show next to the time, e.g. '🔋 62%' ('' removes it). color: optional CSS colour. */
export function setClockExtra(text, color = '') { extra = text; extraColor = color; }

/** A short line under the watch for a few seconds ("Świta! Wracaj do auta"). */
export function flashClockNote(text, ms = 6000) { note = text; noteUntil = performance.now() + ms; }

/** '🕗 21:07 · wt. 14.10' */
export function watchText() {
  const d = dateOf(state.day);
  return `🕗 ${clockText(state.minutes)} · ${WEEKDAYS[d.weekday]} ${d.day}.${d.month}`;
}

/** Call once from main.js: builds the element and keeps it up to date every frame. */
export function startClockHud({ views }) {
  el = document.createElement('div');
  // Same look and spot as the old raid watch: under the money counter.
  el.style.cssText = 'position:fixed;top:82px;right:14px;z-index:10;pointer-events:none;white-space:pre;' +
    'color:#d8d2c0;font:bold 14px monospace;text-shadow:0 0 6px #000;text-align:right;';
  document.body.appendChild(el);
  views.onFrame(() => {
    const text = watchText() + (extra ? `   ${extra}` : '') + (performance.now() < noteUntil ? `\n${note}` : '');
    const key = text + extraColor;
    if (key === last) return;
    last = key;
    el.style.color = extraColor || '#d8d2c0';
    el.textContent = text;
  });
}
