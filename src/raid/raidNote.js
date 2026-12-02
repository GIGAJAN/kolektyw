// A short centred note shown for a few seconds after you get home from a raid,
// e.g. "Uciekłeś, ale zgubiłeś: 2× kabel telefoniczny". Same look as the rest of
// the HUD: monospace, paper-warm text (#e8dfc8) on a dark translucent backing.
import { RAID } from '../data/raid.js';

export function createRaidNote() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:50%;top:38%;transform:translateX(-50%);z-index:16;display:none;' +
    'max-width:min(560px,86vw);padding:12px 20px;text-align:center;pointer-events:none;' +
    'color:#e8dfc8;background:rgba(20,18,15,.78);border:1px solid #6b604c;border-radius:4px;' +
    'font:bold 15px/1.5 monospace;text-shadow:0 0 6px #000;';
  document.body.appendChild(el);
  let hideTimer = 0;

  return {
    show(text) {
      el.textContent = text;
      el.style.display = 'block';
      clearTimeout(hideTimer);
      hideTimer = setTimeout(() => (el.style.display = 'none'), RAID.noteSeconds * 1000);
    },
  };
}
