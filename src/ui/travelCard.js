// The trip card (#216): a small card in the middle of the screen during the fade,
// "🚲 Droga do piwnicy · 35 min · 22:15", and the one place where a trip moves the clock.
// travel() is used by the car exit (src/raid/raidLocation.js) and the map board
// (src/cellar/locationMap.js), so the time moves once and is always shown.
import { advanceMinutes, now, clockText } from '../world/clock.js';
import { currentVehicle } from '../cellar/garage.js';

let el = null;
let hideTimer = 0;

function card() {
  if (el) return el;
  el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:50%;top:50%;transform:translate(-50%,-50%);z-index:60;pointer-events:none;' +
    'background:rgba(20,16,12,.85);border:1px solid #9a8a4e;color:#ffe3a8;font:15px/1.4 monospace;letter-spacing:1px;' +
    'padding:12px 22px;text-shadow:0 0 6px #000;opacity:0;transition:opacity .3s;white-space:nowrap;';
  document.body.appendChild(el);
  return el;
}

/** Move the clock by `minutes` and show "<vehicle> <label> · N min · arrival time". label: 'Droga do piwnicy'. */
export function travel(label, minutes) {
  advanceMinutes(minutes);
  const c = card();
  c.textContent = `${currentVehicle().icon} ${label} · ${Math.round(minutes)} min · ${clockText(now().minutes)}`;
  c.style.opacity = 1;
  clearTimeout(hideTimer);
  hideTimer = setTimeout(() => { c.style.opacity = 0; }, 1600);
}
