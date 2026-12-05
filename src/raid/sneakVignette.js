// Sneaking hint (#264): while crouched or lying, the screen edges darken a little.
// One fixed div over the picture, under the HUD; only its opacity changes.
import { SNEAK_VIGNETTE as V } from '../data/player.js';

let el = null, amount = 0;

// on: true while sneaking. dt: seconds since the last frame.
export function updateSneakVignette(on, dt) {
  if (!el) {
    el = document.createElement('div');
    // Dark concrete #2b2d27, clear in the middle, darkest at the corners.
    el.style.cssText = `position:fixed;inset:0;z-index:0;pointer-events:none;opacity:0;background:radial-gradient(ellipse at center,rgba(43,45,39,0) ${V.clearPercent}%,rgba(43,45,39,${V.maxAlpha}) 100%)`;
    document.body.appendChild(el);
  }
  const step = dt / V.fadeSeconds;
  amount = on ? Math.min(1, amount + step) : Math.max(0, amount - step);
  el.style.opacity = amount.toFixed(3);
}
