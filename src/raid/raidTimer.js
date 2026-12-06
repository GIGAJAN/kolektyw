// Raid time: the watch is the world clock (src/ui/clockHud.js, with the battery next to it)
// and a flashlight battery that drains while the flashlight is on (L switches it off).
// Night darkens the edges of the view (from real daylight); a weak battery makes the
// flashlight fade and flicker. A raid ends when you have been out RAID.maxHours (too tired),
// or, at a night-only place, when dawn is near (src/data/raid.js). Then onTimeUp(reason).
import { RAID } from '../data/raid.js';
import { state } from '../state.js';
import { daylight } from '../world/calendar.js';
import { absNow, dawnDeadline } from '../cellar/mapAccess.js';
import { setClockExtra, flashClockNote } from '../ui/clockHud.js';
import { setClockRate } from '../world/clock.js';

// Debug hook (#216): the running raid timer registers itself here, so the debug menu
// can refill the battery without knowing about the raid runtime. false when not on a raid.
let refillHook = null;
export const refillBattery = () => (refillHook ? refillHook() : false);

export function createRaidTimer({ onTimeUp }) {
  const dark = createNightOverlay();
  const banner = createBanner();
  let endAbs = null; // absolute game minute when the raid must end, null when you're not on a raid
  let reason = 'late';
  let battery = 1; // 1 = full, 0 = dead; drains only while the flashlight is on
  let warned = false;

  refillHook = () => { if (endAbs === null) return false; battery = 1; return true; };

  return {
    get running() { return endAbs !== null; },
    // 1 = full battery, 0 = dead.
    battery: () => battery,
    start(placeId) {
      const from = absNow();
      const dawn = dawnDeadline(placeId, from);
      endAbs = dawn ?? from + RAID.maxHours * 60;
      reason = dawn ? 'day' : 'late';
      // A place with a fixed real length (the depot: 15 min): slow the clock so the deadline lands then.
      const real = RAID.realMinutes?.[placeId];
      setClockRate(real ? (endAbs - from) / (real * 60) : null);
      battery = 1;
      warned = false;
    },
    stop() {
      endAbs = null;
      setClockRate(null);
      setClockExtra('');
      dark.set(0, 0);
    },
    // ticking: false on the pause screen. lit: is the flashlight on?
    update(dt, ticking, lit = true, drain = 1) {
      if (endAbs === null) return;
      if (ticking && lit) battery = Math.max(0, battery - dt / RAID.seconds * drain); // the headlamp drains slower
      setClockExtra(`🔋 ${Math.ceil(battery * 100)}%`, battery < 0.2 ? '#ff9a6a' : '');
      // Night creeps in from the edges as the sky darkens, and the middle goes dark once the battery is nearly flat.
      const night = (1 - daylight(state.day, state.minutes)) * RAID.nightEdge;
      const centre = battery < RAID.dimsBelow ? (1 - battery / RAID.dimsBelow) * 0.75 : 0;
      dark.set(night, centre);
      const left = endAbs - absNow();
      if (!warned && left <= RAID.warnMinutes) {
        warned = true;
        flashClockNote(reason === 'day' ? 'Świta! Wracaj do auta' : 'Opadasz z sił, wracaj do auta');
      }
      if (left <= 0) {
        endAbs = null;
        setClockRate(null);
        banner.show(reason);
        onTimeUp(reason);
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

// Big message in the middle when the raid ends because of dawn or tiredness.
function createBanner() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;inset:0;z-index:15;display:none;flex-direction:column;align-items:center;justify-content:center;' +
    'pointer-events:none;color:#ffd9b0;font:bold 28px monospace;letter-spacing:4px;text-shadow:0 0 10px #000;text-align:center;';
  document.body.appendChild(el);
  const TEXT = {
    day: ['ŚWITA', 'Zrobiło się jasno. Wracasz do piwnicy z tym, co masz.'],
    late: ['PADASZ Z NÓG', 'Za długo na nogach. Wracasz do piwnicy z tym, co masz.'],
  };
  return {
    show(reason) {
      const [head, sub] = TEXT[reason] ?? TEXT.late;
      el.innerHTML = `${head}<div style="font-size:15px;letter-spacing:1px;margin-top:10px">${sub}</div>`;
      el.style.display = 'flex';
      setTimeout(() => (el.style.display = 'none'), 3500);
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
