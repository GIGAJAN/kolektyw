// A small "💾 zapisano" note in the bottom-left corner after an autosave.
import { saveGame } from '../state.js';

let el = null;
let timer = 0;

// Saves the game and flashes the note for ~1.5 s (only if the save worked).
export function autosave() {
  if (!saveGame()) return;
  if (!el) {
    el = document.createElement('div');
    el.textContent = '💾 zapisano';
    el.style.cssText = 'position:fixed;bottom:12px;left:14px;z-index:10;pointer-events:none;opacity:0;' +
      'color:#e8dfc8;font:13px monospace;text-shadow:0 0 6px #000;transition:opacity .3s;';
    document.body.appendChild(el);
  }
  el.style.opacity = '.8';
  clearTimeout(timer);
  timer = setTimeout(() => (el.style.opacity = '0'), 1500);
}
