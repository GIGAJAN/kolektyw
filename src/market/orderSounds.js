// Sounds for special orders, synthesised once (see audio/audio.js). Volumes: ORDER_SOUNDS in data/orders.js.
import { playUI, makeBuffer, noise, env } from '../audio/audio.js';
import { ORDER_SOUNDS } from '../data/orders.js';

const TAU = Math.PI * 2;
const cache = {};

const makers = {
  // Accepted: a rubber stamp thumped on paper (dull knock + a little paper rustle).
  accepted: () => makeBuffer(0.35, (t) =>
    (Math.sin(TAU * (130 - 60 * t) * t) * 0.9 * env(t, 0.002, 0.05) + noise() * 0.25 * env(t, 0.001, 0.03)
      + (t > 0.1 ? noise() * 0.08 * env(t - 0.1, 0.01, 0.06) : 0)) * 0.9),
  // Delivered: a cash-register drawer, a bright bell "ding" then coins.
  delivered: () => makeBuffer(0.9, (t) => {
    let s = Math.sin(TAU * 2600 * t) * 0.5 * env(t, 0.001, 0.22) + Math.sin(TAU * 3900 * t) * 0.2 * env(t, 0.001, 0.15);
    s += noise() * 0.2 * env(t, 0.001, 0.02); // the drawer click
    for (const [t0, f] of [[0.25, 2400], [0.31, 3000], [0.4, 2700]]) {
      const u = t - t0;
      if (u >= 0) s += Math.sin(TAU * f * u) * 0.25 * env(u, 0.001, 0.07);
    }
    return s * 0.8;
  }),
  // Missed: a low thud, like a heavy door closing in the next room.
  missed: () => makeBuffer(0.7, (t) =>
    (Math.sin(TAU * (60 - 25 * t) * t) * env(t, 0.005, 0.18) + noise() * 0.12 * env(t, 0.002, 0.08)) * 0.9),
};

// The raw buffer (tools/export_sounds.html renders it to a .wav for the Godot port).
export function orderBuffer(name) { return (cache[name] ??= makers[name]()); }

export function playOrderSound(name) {
  if (!cache[name]) cache[name] = makers[name]();
  playUI(cache[name], { volume: ORDER_SOUNDS[name] });
}
