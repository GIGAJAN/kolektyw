// Sounds for the pawnshop and the garage, synthesised once (see audio/audio.js).
import { playUI, makeBuffer, noise, env } from '../audio/audio.js';
import { BUYER_SOUNDS } from '../data/buyers.js';

const TAU = Math.PI * 2;
const cache = {};

const makers = {
  // Shop bell on the door: two bright, ringing tones.
  bell: () => makeBuffer(1.2, (t) =>
    (Math.sin(TAU * 2100 * t) * env(t, 0.001, 0.25) + 0.5 * Math.sin(TAU * 3100 * t) * env(t, 0.001, 0.18)
      + (t > 0.18 ? 0.6 * Math.sin(TAU * 1800 * t) * env(t - 0.18, 0.001, 0.3) : 0)) * 0.45),
  // A few coins dropped on the counter.
  coins: () => makeBuffer(0.8, (t) => {
    let s = 0;
    for (const [t0, f] of [[0, 2400], [0.07, 3000], [0.14, 2700], [0.25, 3300]]) {
      const u = t - t0;
      if (u >= 0) s += (Math.sin(TAU * f * u) + 0.4 * Math.sin(TAU * f * 2.76 * u)) * 0.3 * env(u, 0.001, 0.09);
    }
    return s;
  }),
  // A low grumble: slow-wobbling low tone with rough noise.
  grumble: () => makeBuffer(0.9, (t) => {
    const wob = 0.6 + 0.4 * Math.sin(TAU * 7 * t);
    return (Math.sin(TAU * (70 - 15 * t) * t) * 0.8 + noise() * 0.25) * wob * env(t, 0.05, 0.4) * 0.8;
  }),
};

// The raw buffer (tools/export_sounds.html renders it to a .wav for the Godot port).
export function buyerBuffer(name) { return (cache[name] ??= makers[name]()); }

export function playBuyerSound(name) {
  if (!cache[name]) cache[name] = makers[name]();
  playUI(cache[name], { volume: BUYER_SOUNDS[name] });
}
