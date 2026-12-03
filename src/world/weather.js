// The weather: one kind per day (clear, cloudy, overcast, drizzle, rain, fog) that follows
// yesterday's, a temperature, and smooth changes over the evening into tomorrow's.
// It is a pure function of the save's world seed and the day number, so every scene, the
// radio's forecast and friends in a room see the same sky. Below 1 °C rain falls as snow.
import { WEATHER } from '../data/time.js';
import { dateOf } from './calendar.js';
import { state } from '../state.js';

// A small deterministic random in 0..1 from a number (same input, same output).
function hash(n) {
  let x = (n | 0) ^ 0x9e3779b9;
  x = Math.imul(x ^ (x >>> 16), 0x85ebca6b);
  x = Math.imul(x ^ (x >>> 13), 0xc2b2ae35);
  x ^= x >>> 16;
  return (x >>> 0) / 4294967296;
}
const seedOf = () => state.worldSeed | 0;
const rnd = (day, salt) => hash(seedOf() * 7919 + day * 131 + salt);

function pick(weights, r) {
  const total = weights.reduce((a, b) => a + b, 0);
  let x = r * total;
  for (let i = 0; i < weights.length; i++) { x -= weights[i]; if (x < 0) return i; }
  return weights.length - 1;
}

// Day kinds are a chain: each day depends on the one before. Cached per seed.
let cacheSeed = null;
const kinds = [];
function kindOf(day) {
  if (cacheSeed !== seedOf()) { cacheSeed = seedOf(); kinds.length = 0; }
  day = Math.max(1, Math.floor(day));
  if (kinds[1] === undefined) kinds[1] = 'cloudy';
  for (let d = kinds.length; d <= day; d++) {
    const prev = kinds[d - 1];
    kinds[d] = WEATHER.kinds[pick(WEATHER.next[prev], rnd(d, 1))];
  }
  return kinds[day];
}

/** The day's mean temperature in °C. */
export function dayTemp(day) {
  const { month } = dateOf(day);
  const base = WEATHER.monthTemp[month - 1];
  return Math.round((base + (rnd(day, 2) * 2 - 1) * WEATHER.tempSpread) * 10) / 10;
}

// Debug (menu on the pause screen): force today's weather. Session only, never saved.
let override = null; // { kind, snow }
/** Force a kind ('clear'...'fog') and optionally snow; null goes back to the normal weather. */
export function setWeatherOverride(kind, { snow = false } = {}) {
  override = kind && WEATHER.look[kind] ? { kind, snow: !!snow } : null;
}
export const getWeatherOverride = () => override;
function forced(day) {
  const temp = override.snow ? Math.min(dayTemp(day), -2) : dayTemp(day);
  return { kind: override.kind, temp, snow: override.snow, ...WEATHER.look[override.kind] };
}

/** The weather of a whole day: { kind, snow, temp, cloud, rain, fog, wind }. */
export function dayWeather(day) {
  if (override && day === state.day) return forced(day);
  const kind = kindOf(day);
  const temp = dayTemp(day);
  return { kind, temp, snow: temp < 1 && (kind === 'rain' || kind === 'drizzle'), ...WEATHER.look[kind] };
}

/**
 * The weather right now: today's, sliding into tomorrow's from 18:00 to 06:00, with a
 * little gusting. { kind, snow, temp, cloud, rain, fog, wind } (numbers 0..1, temp in °C).
 */
export function weatherAt(day, minutes) {
  if (override && day === state.day) return forced(day); // no blending into tomorrow
  const a = dayWeather(day);
  // Evening into night: blend towards tomorrow so the change happens while you play.
  let k = 0;
  if (minutes >= 18 * 60) k = (minutes - 18 * 60) / (12 * 60);
  const b = k > 0 ? dayWeather(day + 1) : a;
  const mix = (x, y) => x + (y - x) * k;
  const night = minutes < 6 * 60 || minutes > 20 * 60;
  const gust = 0.85 + 0.15 * Math.sin(minutes * 0.21 + day) * Math.sin(minutes * 0.047);
  const kind = k > 0.5 ? b.kind : a.kind;
  const temp = Math.round((mix(a.temp, b.temp) - (night ? WEATHER.nightCooler : 0)) * 10) / 10;
  return {
    kind,
    temp,
    snow: temp < 1 && (kind === 'rain' || kind === 'drizzle'),
    cloud: mix(a.cloud, b.cloud),
    rain: mix(a.rain, b.rain),
    fog: mix(a.fog, b.fog),
    wind: mix(a.wind, b.wind) * gust,
  };
}

/** What the radio says about tomorrow: usually right, sometimes off by one kind. */
export function forecast(day) {
  const real = dayWeather(day + 1);
  if (rnd(day, 3) >= WEATHER.forecastWrong) return real;
  const i = WEATHER.kinds.indexOf(real.kind);
  const j = Math.max(0, Math.min(WEATHER.kinds.length - 2, i + (rnd(day, 4) < 0.5 ? -1 : 1)));
  const kind = WEATHER.kinds[j];
  return { ...real, kind, ...WEATHER.look[kind] };
}

const KIND_PL = {
  clear: 'pogodnie', cloudy: 'zachmurzenie umiarkowane', overcast: 'pochmurno',
  drizzle: 'mżawka', rain: 'deszcz', fog: 'mgły',
};
/** A short forecast line in Polish for the radio: 'Jutro: deszcz, 6 stopni.' */
export function forecastText(day) {
  const f = forecast(day);
  const what = f.snow ? 'śnieg' : KIND_PL[f.kind];
  return `Jutro: ${what}, ${Math.round(f.temp)} ${Math.abs(Math.round(f.temp)) === 1 ? 'stopień' : 'stopni'}.`;
}
