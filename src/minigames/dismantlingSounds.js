// Small synthesised sounds for the electronics dismantling minigame (no audio files).
// Moodboard: dull, dry, a bit tired. Quiet clinks and hisses, nothing bright or cartoony.
import { makeBuffer, noise, env, playUI } from '../audio/audio.js';

const TAU = Math.PI * 2;
const cache = new Map();

const RECIPES = {
  // A screw turning in a rusty thread: a short falling chirp.
  squeak: () => makeBuffer(0.14, (t) => Math.sin(TAU * (2400 * t - 1500 * t * t)) * env(t, 0.005, 0.05) * 0.3),
  // Hot solder: hissing noise with the lows taken out.
  hiss: () => { let prev = 0; return makeBuffer(0.5, (t) => { const x = noise(); const y = (x - prev) * 0.5; prev = x; return y * 0.45 * env(t, 0.03, 0.35); }); },
  // A burning board: random little pops that die away.
  crackle: () => { let lv = 0; return makeBuffer(0.7, (t) => { lv = Math.max(lv * 0.995, Math.random() < 0.004 ? 0.5 + Math.random() * 0.5 : 0); return noise() * lv * 0.7 * Math.exp(-t * 2.5); }); },
  // A small metal part dropping into a tin bin.
  clink: () => makeBuffer(0.22, (t) => (Math.sin(TAU * 3200 * t) * env(t, 0.002, 0.05) * 0.4 + Math.sin(TAU * 4870 * t) * env(t, 0.002, 0.03) * 0.25)),
};

// Plays one of the sounds. Quietly does nothing until the audio system has started.
export function dismantleSfx(name, { volume = 0.6, rate = 1 } = {}) {
  if (!cache.has(name)) {
    const buffer = RECIPES[name]?.() ?? null;
    if (!buffer) return;
    cache.set(name, buffer);
  }
  playUI(cache.get(name), { volume, rate: rate * (0.95 + Math.random() * 0.1) });
}
