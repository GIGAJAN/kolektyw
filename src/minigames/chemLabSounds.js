// Small synthesised sounds for the chemical lab minigame (no audio files).
// Moodboard: quiet, damp and dull. Bubbling in a plastic tub, a muffled glass clink, a long dry hiss for fumes.
import { makeBuffer, noise, env, playUI } from '../audio/audio.js';

const TAU = Math.PI * 2;
const cache = new Map();

const RECIPES = {
  // Bubbling: a few dozen little rising "bloops" spread over three seconds.
  bubble: () => {
    const bloops = Array.from({ length: 28 }, () => ({ t: Math.random() * 2.7, f: 280 + Math.random() * 420, a: 0.3 + Math.random() * 0.5 }));
    return makeBuffer(3, (t) => {
      let s = 0;
      for (const b of bloops) {
        const u = t - b.t;
        if (u > 0 && u < 0.08) s += Math.sin(TAU * (b.f * u + 2400 * u * u)) * b.a * env(u, 0.004, 0.025);
      }
      return s * 0.35;
    });
  },
  // A glass rod on a flask: soft and short.
  clink: () => makeBuffer(0.3, (t) => (Math.sin(TAU * 1900 * t) * 0.3 + Math.sin(TAU * 2870 * t) * 0.15) * env(t, 0.002, 0.07)),
  // Fumes: hissing noise, the highs taken out so it stays dull.
  fume: () => { let y = 0; return makeBuffer(1.4, (t) => { y += 0.2 * (noise() - y); return y * 1.6 * env(t, 0.1, 0.5) * 0.6; }); },
};

// Plays one of the sounds. Quietly does nothing until the audio system has started.
export function chemSfx(name, { volume = 0.5, rate = 1 } = {}) {
  if (!cache.has(name)) {
    const buffer = RECIPES[name]?.() ?? null;
    if (!buffer) return;
    cache.set(name, buffer);
  }
  playUI(cache.get(name), { volume, rate: rate * (0.95 + Math.random() * 0.1) });
}
