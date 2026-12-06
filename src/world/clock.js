// World time: one clock for the whole game (cellar, courtyard, raids, travel, sleep).
// state.day is the day number, state.minutes the time of day (minutes after midnight).
// It runs while you play (not on the pause screen) at TIME.minutesPerSecond, and jumps
// forward for travel and sleep (advanceMinutes). Crossing midnight starts a new day:
// prices.js advanceDay() moves the prices, orders and news on, as a raid used to.
//
// Use from anywhere:
//   import { now, advanceMinutes, onTimeJump, clockText } from '../world/clock.js';
//   now()  -> { day, minutes, hour, date, daylight, sun, moon, moonLight, weather }
import { TIME } from '../data/time.js';
import { state, saveGame } from '../state.js';
import { advanceDay } from '../market/prices.js';
import { dateOf, daylight, sunHeight, moonPhase, moonLight } from './calendar.js';
import { weatherAt } from './weather.js';

const jumpFns = [];
const dayFns = [];
let speed = 1; // debug multiplier (x1 / x10 / x60), session only
let rate = null; // game minutes per real second set by a raid (RAID.realMinutes), null = TIME.minutesPerSecond
let frozen = 0; // >0 while something holds the clock (a cut-scene, a fade)

/** Called after a jump forward (travel, sleep): fn(minutesJumped). */
export const onTimeJump = (fn) => jumpFns.push(fn);
/** Called when a new day starts (after advanceDay): fn(day). */
export const onNewDay = (fn) => dayFns.push(fn);

/** Hold / release the clock (e.g. while an ending or a menu that should stop time is up). */
export function holdClock(on) { frozen = Math.max(0, frozen + (on ? 1 : -1)); }

function addMinutes(m) {
  if (!(m > 0)) return;
  state.minutes += m;
  while (state.minutes >= 1440) {
    state.minutes -= 1440;
    advanceDay(); // state.day += 1, prices, orders, news; autosaves
    for (const fn of dayFns) fn(state.day);
  }
}

/** Debug: run the clock k times faster while playing (1 = normal). Not saved. */
export function setClockSpeed(k) { speed = k > 0 ? k : 1; }
export const getClockSpeed = () => speed;
/** A raid with a fixed real length sets its own pace (game minutes per real second); null = normal. */
export function setClockRate(r) { rate = r > 0 ? r : null; }

/** Real-time ticking; call every frame with the frame time and whether the game is being played. */
export function tickClock(dt, playing) {
  if (!playing || frozen > 0 || !(dt > 0)) return;
  addMinutes(dt * (rate ?? TIME.minutesPerSecond) * speed);
}

/** Jump forward (travel, sleep, waiting). Saves afterwards. */
export function advanceMinutes(m) {
  if (!(m > 0)) return;
  addMinutes(m);
  for (const fn of jumpFns) fn(m);
  saveGame();
}

/** Minutes until the next time the clock shows `target` (minutes after midnight); 0..1440. */
export function minutesUntil(target) {
  const d = target - state.minutes;
  return d > 0 ? d : d + 1440;
}

/** Everything a scene needs to know about "now". */
export function now() {
  const day = state.day, minutes = state.minutes;
  const moon = moonPhase(day, minutes);
  return {
    day, minutes, hour: Math.floor(minutes / 60),
    date: dateOf(day),
    daylight: daylight(day, minutes), // 0 night .. 1 day
    sun: sunHeight(day, minutes),     // -1 midnight .. 1 noon
    moon, moonLight: moonLight(moon), // phase 0..1, lit share 0..1
    weather: weatherAt(day, minutes),
  };
}

/** Is it night (sky dark) at this time of day today? */
export const isNight = (minutes = state.minutes, day = state.day) => daylight(day, minutes) <= 0;

/** '21:07' */
export function clockText(minutes = state.minutes) {
  const m = Math.floor(minutes) % 1440;
  return `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}`;
}

/** Start ticking (main.js): views.onFrame + whether the player is actually playing. */
export function startWorldClock({ views, isPlaying }) {
  views.onFrame((dt) => tickClock(dt, isPlaying()));
}

export { TIME };
