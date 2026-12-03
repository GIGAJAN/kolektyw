// Raid time: a watch in the corner (20:00 → 23:00) and a flashlight battery
// that drains while the flashlight is on (L switches it off). As night falls
// the edges of the view go dark; a weak battery makes the flashlight fade and flicker. When time's up, onTimeUp is called.
import { RAID } from '../data/raid.js';

export function createRaidTimer({ onTimeUp }) {
  const hud = createWatchHud();
  const dark = createNightOverlay();
  let left = null; // seconds left, null when you're not on a raid
  let battery = 1; // 1 = full, 0 = dead; drains only while the flashlight is on
  let warned = false;

  const share = () => (left === null ? 1 : Math.max(0, left / RAID.seconds));

  return {
    get running() { return left !== null; },
    // 1 = full battery, 0 = dead.
    battery: () => battery,
    start() {
      left = RAID.seconds;
      battery = 1;
      warned = false;
    },
    stop() {
      left = null;
      hud.show(false);
      dark.set(0, 0);
    },
    // ticking: false on the pause screen, so the clock waits for you. lit: is the flashlight on?
    update(dt, ticking, lit = true, drain = 1) {
      if (left === null) return;
      hud.show(true);
      if (ticking) left -= dt;
      if (ticking && lit) battery = Math.max(0, battery - dt / RAID.seconds * drain); // the headlamp drains slower
      const s = share();
      const minutes = RAID.clockEnd - (RAID.clockEnd - RAID.clockStart) * s;
      hud.set(minutes, battery, lit);
      // Night creeps in from the edges over the second half of the raid,
      // and the middle goes dark too once the battery is nearly flat.
      const night = Math.min(1, Math.max(0, (0.5 - s) / 0.5));
      const centre = battery < RAID.dimsBelow ? (1 - battery / RAID.dimsBelow) * 0.75 : 0;
      dark.set(night * 0.9, centre);
      if (!warned && s < 0.2) {
        warned = true;
        hud.warn();
      }
      if (left <= 0) {
        left = null;
        hud.timeUp();
        onTimeUp();
      }
    },
  };
}

// How bright the flashlight is for a given battery share (with a flicker when nearly empty).
export function flashlightStrength(battery, time) {
  if (battery <= 0) return 0;
  let k = battery < RAID.dimsBelow ? 0.25 + 0.75 * (battery / RAID.dimsBelow) : 1;
  if (battery < RAID.flickersBelow && Math.sin(time * 37) + Math.sin(time * 23.3) > 1.2) k *= 0.15;
  return RAID.flashlight * k;
}

// Top-right, under the money: "🕗 21:34   🔋 62%".
function createWatchHud() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;top:82px;right:14px;z-index:10;display:none;pointer-events:none;' +
    'color:#d8d2c0;font:bold 14px monospace;text-shadow:0 0 6px #000;text-align:right;';
  document.body.appendChild(el);
  const banner = document.createElement('div');
  banner.style.cssText = 'position:fixed;inset:0;z-index:15;display:none;flex-direction:column;align-items:center;justify-content:center;' +
    'pointer-events:none;color:#ffd9b0;font:bold 28px monospace;letter-spacing:4px;text-shadow:0 0 10px #000;text-align:center;';
  banner.innerHTML = 'ZAPADŁA NOC<div style="font-size:15px;letter-spacing:1px;margin-top:10px">Za ciemno na szukanie. Wracasz do piwnicy z tym, co masz.</div>';
  document.body.appendChild(banner);
  let warnUntil = 0;
  return {
    show(v) { el.style.display = v ? 'block' : 'none'; },
    set(minutes, battery, lit = true) {
      const h = Math.floor(minutes / 60), m = Math.floor(minutes % 60);
      const pct = Math.ceil(battery * 100);
      const low = battery < 0.2;
      el.style.color = low ? '#ff9a6a' : '#d8d2c0';
      el.textContent = `🕗 ${h}:${String(m).padStart(2, '0')}   🔋 ${pct}%` + (lit ? '' : ' · 🔦 zgaszona') +
        (performance.now() < warnUntil ? '\nZapada noc, wracaj do auta!' : '');
      el.style.whiteSpace = 'pre';
    },
    warn() { warnUntil = performance.now() + 5000; },
    // Big message in the middle when the raid ends because of the dark.
    timeUp() {
      banner.style.display = 'flex';
      setTimeout(() => (banner.style.display = 'none'), 3500);
    },
  };
}

// A dark frame over the whole view: edges = nightfall, centre = flat battery.
function createNightOverlay() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;inset:0;pointer-events:none;';
  // First in the page, so it darkens the 3D view but not the text on top of it.
  document.body.prepend(el);
  return {
    set(edges, centre) {
      el.style.background = edges <= 0 && centre <= 0
        ? 'none'
        : `radial-gradient(ellipse at center, rgba(0,0,0,${centre.toFixed(3)}) 0%, rgba(0,0,0,${Math.max(centre, edges).toFixed(3)}) 70%)`;
    },
  };
}
