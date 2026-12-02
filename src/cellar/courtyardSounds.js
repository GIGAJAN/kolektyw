// Recipes for the courtyard sounds, synthesised in code (no audio files), made once and reused.
// Moodboard: low-fi, detuned, muffled, never cartoony. Wind, a far tram, a far dog,
// a dull metal clank for donating, a crooked little fanfare, and the launch hum.
import { makeBuffer, noise } from '../audio/audio.js';

const SR = 22050; // same as makeBuffer()
const TAU = Math.PI * 2;
const lowpass = (a) => { let y = 0; return (x) => (y += a * (x - y)); };
const crush = (x, steps) => Math.round(x * steps) / steps; // a bit of lo-fi grit

const cache = new Map();
export function courtyardBuffer(name) {
  if (cache.has(name)) return cache.get(name);
  const buffer = RECIPES[name]?.() ?? null;
  if (buffer) cache.set(name, buffer); // null = audio not started yet, try again later
  return buffer;
}

// Wind that swells and falls, seamless (the tail is blended into the start).
function windLoop() {
  const seconds = 8, n = seconds * SR, fade = Math.floor(SR * 0.4);
  const lpA = lowpass(0.05), lpB = lowpass(0.02);
  const raw = new Float32Array(n + fade);
  for (let i = 0; i < raw.length; i++) {
    const t = i / SR;
    const swell = 0.55 + 0.3 * Math.sin(TAU * t / seconds) + 0.15 * Math.sin(TAU * 3 * t / seconds + 1);
    raw[i] = (lpA(noise()) * 0.7 + lpB(noise()) * 2.2) * swell;
  }
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) out[i] = i < fade ? raw[i] * (i / fade) + raw[n + i] * (1 - i / fade) : raw[i];
  let max = 1e-6;
  for (let i = 0; i < n; i++) max = Math.max(max, Math.abs(out[i]));
  return makeBuffer(seconds, (t, i) => (out[i] / max) * 0.8);
}

const RECIPES = {
  wind: windLoop,

  // A tram far away behind the blocks: a rumble that swells and fades, rail clicks, a thin bell.
  tram() {
    const lp = lowpass(0.04);
    return makeBuffer(5, (t) => {
      const swell = Math.sin(Math.PI * Math.min(1, t / 5)) ** 2;
      const rumble = lp(noise()) * 2.2 + 0.4 * Math.sin(TAU * 38 * t);
      const click = (t * 7) % 1 < 0.02 ? noise() * 0.5 : 0;
      const bell = t > 3.2 && t < 3.9 ? Math.sin(TAU * 1760 * t) * Math.exp(-(t - 3.2) * 7) * 0.25 : 0;
      return (rumble + click) * swell * 0.5 + bell;
    });
  },

  // A dog barking miles off: two short woofs.
  dog() {
    const woof = (t) => {
      if (t < 0 || t > 0.28) return 0;
      const f = 420 - 600 * t;
      const body = Math.sin(TAU * f * t) + 0.5 * Math.sin(TAU * f * 2 * t) + 0.3 * noise();
      return body * Math.min(1, t / 0.01) * Math.exp(-t * 11);
    };
    const lp = lowpass(0.25);
    return makeBuffer(1.1, (t) => lp(woof(t) + woof(t - 0.42)) * 0.8);
  },

  // Donating metal: a dull clank, like a rail dropped on concrete.
  clank() {
    const partials = [[310, 1], [523, 0.7], [811, 0.5], [1233, 0.3]];
    return makeBuffer(0.8, (t) => {
      let s = 0;
      for (const [f, a] of partials) s += a * Math.sin(TAU * f * t) * Math.exp(-t * (6 + f / 150));
      return (s * 0.35 + noise() * Math.exp(-t * 60) * 0.5) * Math.min(1, t / 0.002);
    });
  },

  // Stage done: three crooked, detuned low notes with a clank on top. Not triumphant, just stubborn.
  fanfare() {
    const notes = [[0, 110], [0.35, 164.8], [0.7, 220], [1.05, 277.2]];
    const lp = lowpass(0.3);
    return makeBuffer(3, (t) => {
      let s = 0;
      for (const [start, f] of notes) {
        const u = t - start;
        if (u < 0) continue;
        const env = Math.min(1, u / 0.03) * Math.exp(-u * 1.6);
        const wobble = 1 + 0.004 * Math.sin(TAU * 5 * u);
        for (const detune of [0.994, 1.006]) { // two oscillators a little apart
          const ph = (f * detune * wobble * u) % 1;
          s += (ph < 0.5 ? 1 : -1) * 0.5 * env * (0.5 + 0.5 * Math.min(1, u * 4)) * 0.18; // square-ish, thin
        }
      }
      const clank = Math.sin(TAU * 523 * t) * Math.exp(-t * 7) * 0.2 + noise() * Math.exp(-t * 80) * 0.3;
      return crush(lp(s) * 2.2 + clank, 40);
    });
  },

  // The launch: a hum climbing from 45 Hz upwards with a rough edge (26 s, fades in and out).
  hum() {
    const total = 26;
    let phase = 0;
    const lp = lowpass(0.3);
    return makeBuffer(total, (t) => {
      const k = t / total;
      phase += (45 + 260 * k * k) / SR;
      const amp = Math.min(1, t / 3) * Math.min(1, (total - t) / 3) * (0.5 + 0.5 * k);
      const tone = Math.sin(TAU * phase) + 0.5 * Math.sin(TAU * phase * 2.01) + 0.25 * Math.sin(TAU * phase * 3);
      return (lp(tone) * 0.5 + 0.05 * noise()) * amp * 0.9;
    });
  },

  // Wind during the ride: gets louder, higher and thinner as the town falls away.
  rideWind() {
    const total = 26;
    const lp = lowpass(0.04);
    return makeBuffer(total, (t) => {
      const k = t / total;
      const amp = Math.min(1, t / 2) * Math.min(1, (total - t) / 4) * (0.4 + 0.6 * Math.sin(Math.PI * Math.min(1, k * 1.2)));
      return lp(noise()) * 3 * amp * 0.7;
    });
  },
};
