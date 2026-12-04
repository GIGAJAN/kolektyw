// The two stealth bars, the same everywhere in a raid: HAŁAS (how loud you are) and WIDOCZNOŚĆ
// (how visible you are), each a level from 1 to 100 written on the bar. A small tick on a bar marks
// the level at which the nearest guard that matters would just notice you right now (from his
// distance, where he looks and how he hears: the same maths as the guards use, detection.js).
// The bar turns warm when you are above the tick. No guard near = no tick.
// Places tell the bars about their guards with setWatchers(); the depot adds its alarm noise with setAlarmNoise().
import { currentNoise, currentVisibility, currentHidden, currentMoveLevel } from './stealth.js';
import { toLevel, thresholdsFor } from './detection.js';
import { HEARING } from '../data/stealth.js';

const watcherSources = new Map(); // key -> () => [{ x, z, gazeDeg, hearThreshold, viewDistance, eyeScale, muffle(x, z) }]
let alarmNoise = 0;               // 0..100: a gunshot or a shout still ringing, so the bar tells one story

/** A place with guards: fn returns its awake guards now (or [] when nobody matters). fn = null removes it. */
export function setWatchers(key, fn) { if (fn) watcherSources.set(key, fn); else watcherSources.delete(key); }
/** The loudness of the alarm still in the air (0..100); the bar shows the louder of this and your own noise. */
export function setAlarmNoise(level) { alarmNoise = level; }

const TICK_EVERY = 0.1;  // seconds between redraws: the bars need no more, and it keeps the cost tiny
// Moodboard palette: dark panel track #2b2d27, plank edge #5a4632, concrete fill #8f8d84, fire orange when above the tick, flashlight cream tick and number.
const COOL = '#8f8d84', WARM = '#ff8a3c';

function makeRow(label) {
  const row = document.createElement('div');
  row.style.cssText = 'position:relative;width:170px;height:13px;background:#2b2d27;border:1px solid #5a4632;margin-bottom:4px;overflow:hidden';
  row.innerHTML = `<div data-fill style="position:absolute;left:0;top:0;bottom:0;width:0%;background:${COOL};opacity:.75;transition:width .12s linear"></div>
    <div data-tick style="position:absolute;top:0;bottom:0;width:2px;margin-left:-1px;background:#ffe3a8;display:none"></div>
    <div style="position:absolute;left:4px;top:0;line-height:13px;font:9px/13px monospace;letter-spacing:1px;color:#e8dfc8;text-shadow:0 0 3px #000">${label}</div>
    <div data-num style="position:absolute;right:4px;top:0;font:bold 10px/13px monospace;color:#e8dfc8;text-shadow:0 0 3px #000"></div>`;
  return { row, fill: row.querySelector('[data-fill]'), tick: row.querySelector('[data-tick]'), num: row.querySelector('[data-num]'), shown: -1, tickAt: -1, warm: null };
}

export function createStealthBars() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:16px;top:100px;z-index:10;display:none;pointer-events:none';
  const noise = makeRow('HAŁAS'), vis = makeRow('WIDOCZNOŚĆ');
  el.append(noise.row, vis.row);
  document.body.appendChild(el);
  let timer = 0;

  function paint(r, level, tick) {
    if (level !== r.shown) { r.shown = level; r.fill.style.width = `${level}%`; r.num.textContent = level; }
    const t = tick == null ? -1 : Math.round(tick);
    if (t !== r.tickAt) {
      r.tickAt = t;
      r.tick.style.display = t < 0 ? 'none' : 'block';
      if (t >= 0) r.tick.style.left = `${Math.min(100, t)}%`;
    }
    const warm = t >= 0 && level >= t;
    if (warm !== r.warm) { r.warm = warm; r.fill.style.background = warm ? WARM : COOL; }
  }

  // The nearest awake guard within earshot, and the levels at which he would just notice you.
  function nearestThresholds(camera) {
    let best = null, bestD = HEARING.range;
    const px = camera.position.x, pz = camera.position.z;
    for (const fn of watcherSources.values()) {
      for (const w of fn()) {
        const d = Math.hypot(w.x - px, w.z - pz);
        if (d < bestD) { bestD = d; best = w; }
      }
    }
    if (!best) return null;
    const angleOff = (((Math.atan2(px - best.x, pz - best.z) * 180 / Math.PI - best.gazeDeg + 180) % 360) + 360) % 360 - 180;
    return thresholdsFor({ ...best, dist: bestD, angleOff, muffle: best.muffle?.(px, pz) ?? 1 }, { moveLevel: currentMoveLevel(), hidden: currentHidden() });
  }

  return {
    show(v) { el.style.display = v ? 'block' : 'none'; },
    update(dt, camera) {
      timer -= dt;
      if (timer > 0) return;
      timer = TICK_EVERY;
      const t = nearestThresholds(camera);
      paint(noise, Math.max(toLevel(currentNoise()), Math.min(100, Math.round(alarmNoise))), t?.noise);
      paint(vis, toLevel(currentVisibility()), t?.vis);
    },
  };
}
