// Recipes for the sounds of the rebuilt cellar rooms (#659): pipe hum, pipe knocks, the bad bulb, echoing drips.
// New in Godot (the archived JS game has no such rooms), so they live with the export tools, not in src/.
// Same approach as src/cellar/sounds.js (synthesised, low-passed, no audio files); tools/export_sounds.html renders them.
// Each entry: { seconds, loop, make(sr) -> Float32Array }. Noise is seeded, so a re-render gives the same file.
const TAU = Math.PI * 2;

const seeded = (seed) => () => { seed = (Math.imul(seed, 48271) >>> 0) % 2147483647; return (seed / 2147483647) * 2 - 1; };
const lowpass = (a) => { let y = 0; return (x) => (y += a * (x - y)); };
const env = (u, attack, decay) => (u < 0 ? 0 : u < attack ? u / attack : Math.exp(-(u - attack) / decay));

const render = (seconds, sr, fn) => Float32Array.from({ length: Math.floor(seconds * sr) }, (_, i) => fn(i / sr));

function normalise(a, peak) {
  let max = 1e-6;
  for (const v of a) max = Math.max(max, Math.abs(v));
  return a.map((v) => (v / max) * peak);
}

// District heating pipes: a low beating hum and a thin hiss of steam. Every frequency makes whole cycles
// in the loop; the noise tail is blended into the start so the join can't click.
function pipeHum(sr, seconds) {
  const noise = seeded(11), lp = lowpass(0.3), lp2 = lowpass(0.05);
  const n = Math.floor(seconds * sr), fade = Math.floor(sr * 0.3);
  const hiss = Float32Array.from({ length: n + fade }, () => { const x = lp(noise()); return x - lp2(x); });
  return normalise(render(seconds, sr, (t) => {
    const i = Math.round(t * sr);
    const h = i < fade ? hiss[i] * (i / fade) + hiss[n + i] * (1 - i / fade) : hiss[i];
    const hum = Math.sin(TAU * 55 * t) * 0.6 + Math.sin(TAU * 55.5 * t) * 0.35 + Math.sin(TAU * 110 * t) * 0.3 + Math.sin(TAU * 165.25 * t) * 0.12;
    return hum + h * (0.9 + 0.3 * Math.sin((TAU * 2 * t) / seconds));
  }), 0.7);
}

// Water hammer or a cooling joint: a dull hit on a fat iron pipe, ringing in uneven partials.
function pipeKnock(sr, seconds, { base, hits, seed }) {
  const noise = seeded(seed), lp = lowpass(0.35);
  const partials = [[1, 0.35, 1], [2.71, 0.22, 0.6], [5.13, 0.12, 0.3], [8.4, 0.06, 0.15]];
  const ring = (u) => {
    if (u < 0) return 0;
    let s = lp(noise()) * env(u, 0.001, 0.015) * 1.4;
    for (const [k, d, a] of partials) s += Math.sin(TAU * base * k * u) * a * env(u, 0.002, d);
    return s;
  };
  return normalise(render(seconds, sr, (t) => hits.reduce((s, [at, a]) => s + ring(t - at) * a, 0)), 0.8);
}

// A bad contact: a short 100 Hz rasp with a few dry ticks.
function bulbBuzz(sr, seconds) {
  const noise = seeded(5);
  let prev = 0;
  return normalise(render(seconds, sr, (t) => {
    const x = noise(), crack = x - prev;
    prev = x;
    const saw = 2 * ((t * 100) % 1) - 1;
    const tick = env(t, 0.0005, 0.004) + 0.6 * env(t - 0.07, 0.0005, 0.003) + 0.4 * env(t - 0.12, 0.0005, 0.003);
    return saw * env(t, 0.004, 0.05) * 0.5 + crack * tick * 0.7;
  }), 0.6);
}

// A drip into standing water at a dead end: the same "bloop" as the old drip, with a long tail of repeats
// (the Godot build has no echo effect yet, so the echo is in the file).
function dripEcho(sr, seconds, base) {
  const bloop = (u) => (u < 0 ? 0 : Math.sin(TAU * (base * u + 700 * (u - (1 - Math.exp(-40 * u)) / 40))) * env(u, 0.001, 0.025));
  const taps = [[0, 1], [0.13, 0.42], [0.29, 0.25], [0.5, 0.15], [0.76, 0.08], [1.07, 0.04]];
  const lp = lowpass(0.45);
  return render(seconds, sr, (t) => lp(taps.reduce((s, [at, a]) => s + bloop(t - at) * a, 0)) * 0.7);
}

const def = (seconds, make, loop = false) => ({ seconds, loop, make: (sr) => make(sr, seconds) });

export const CELLAR_ROOM_SOUNDS = {
  pipeHum: def(4, pipeHum, true),
  pipeKnock0: def(1.4, (sr, s) => pipeKnock(sr, s, { base: 190, hits: [[0, 1]], seed: 23 })),
  pipeKnock1: def(1.8, (sr, s) => pipeKnock(sr, s, { base: 240, hits: [[0, 1], [0.28, 0.45]], seed: 41 })),
  bulbBuzz: def(0.22, bulbBuzz),
  dripEcho0: def(1.4, (sr, s) => dripEcho(sr, s, 950)),
  dripEcho1: def(1.4, (sr, s) => dripEcho(sr, s, 680)),
};
