// The recipes for every cellar sound, synthesised in code (no audio files).
// Each recipe is made once, the first time it is asked for, then reused, so
// the CPU cost is a one-off. Numbers to tweak live in src/data/cellarSounds.js.
//
// Moodboard: warm, damp, gritty, never cartoony. Lots of low-pass filtering
// (the "one-pole" filters below) keeps everything soft and a bit muffled.
import { makeBuffer, noise, env } from '../audio/audio.js';
import { CELLAR_SOUNDS as S } from '../data/cellarSounds.js';

const SR = 22050; // same rate as makeBuffer()
const TAU = Math.PI * 2;
const rnd = (a, b) => a + Math.random() * (b - a);

// A one-pole low-pass filter: smaller `a` = darker, more muffled.
const lowpass = (a) => { let y = 0; return (x) => (y += a * (x - y)); };

const cache = new Map();
// Makes a recipe once; null (audio not started yet) is not cached, so we retry.
export function cellarBuffer(name) {
  if (cache.has(name)) return cache.get(name);
  const buffer = RECIPES[name]?.() ?? null;
  if (buffer) cache.set(name, buffer);
  return buffer;
}

// A seamless loop: fill() writes `n + fade` samples, and the extra tail is
// blended into the start so the join can't click.
function loopBuffer(seconds, fill, { muffle = 0, peak = 0.9 } = {}) {
  const n = Math.floor(seconds * SR), fade = Math.floor(SR * 0.25);
  const raw = new Float32Array(n + fade);
  fill(raw);
  if (muffle) { const lp = lowpass(muffle); for (let i = 0; i < raw.length; i++) raw[i] = lp(raw[i]); }
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const w = i < fade ? i / fade : 1;
    out[i] = i < fade ? raw[i] * w + raw[n + i] * (1 - w) : raw[i];
  }
  let max = 1e-6;
  for (let i = 0; i < n; i++) max = Math.max(max, Math.abs(out[i]));
  return makeBuffer(seconds, (t, i) => (out[i] / max) * peak);
}

// Random short crackles added into `arr`: sparks of differentiated noise.
function addPops(arr, perSecond, loud, decay) {
  const count = Math.floor((arr.length / SR) * perSecond);
  for (let k = 0; k < count; k++) {
    const start = Math.floor(Math.random() * (arr.length - SR * 0.1));
    const amp = loud * Math.pow(Math.random(), 2.2);
    const d = decay * rnd(0.5, 1.8);
    let prev = 0;
    for (let j = 0; j < SR * 0.08; j++) {
      const x = noise();
      arr[start + j] += (x - prev) * 0.5 * amp * Math.exp(-j / SR / d);
      prev = x;
    }
  }
}

// Fire: a hush of soft noise plus pops. `roar` = louder and lower, with slow surges.
// `brick` = a deeper, more muffled version for the level-2 brick stove.
// `furnace` = the level-3 smelting furnace: a deep blower rumble under the same fire.
function fireLoop({ roar = false, brick = false, furnace = false, pops = S.fire.popsPerSecond }) {
  const seconds = 4;
  return loopBuffer(seconds, (arr) => {
    const hush = lowpass(furnace ? 0.03 : roar ? 0.05 : 0.14);
    const surgeFreqs = [1 / seconds, 3 / seconds, 7 / seconds]; // whole cycles per loop
    for (let i = 0; i < arr.length; i++) {
      const t = i / SR;
      const surge = roar ? 0.7 + 0.2 * Math.sin(TAU * surgeFreqs[0] * t) + 0.1 * Math.sin(TAU * surgeFreqs[1] * t + 1) + 0.06 * Math.sin(TAU * surgeFreqs[2] * t + 2) : 1;
      arr[i] = hush(noise()) * (roar ? 1.6 : 0.5) * surge;
      if (furnace) arr[i] += Math.sin(TAU * 48 * t) * (roar ? 0.5 : 0.18) * surge; // whole cycles per second: loops cleanly
    }
    addPops(arr, roar ? pops * 1.6 : pops, roar ? 0.9 : 1.2, roar ? 0.006 : 0.004);
  }, { muffle: furnace ? 0.1 : brick ? 0.16 : 0, peak: roar ? 0.9 : 0.7 });
}

// Upstairs sounds: made to sound like they come through a concrete ceiling.
function throughCeiling(a, fn) {
  const lp = lowpass(a), lp2 = lowpass(a);
  return (t, i, sr) => lp2(lp(fn(t, i, sr)));
}

function steps() {
  const dur = 3.6;
  const times = Array.from({ length: 7 }, (_, k) => 0.2 + k * 0.4 + rnd(-0.04, 0.04));
  const pitches = times.map(() => rnd(80, 115));
  return makeBuffer(dur, throughCeiling(0.18, (t) => {
    let s = 0;
    times.forEach((t0, k) => {
      const u = t - t0;
      if (u < 0 || u > 0.3) return;
      s += (Math.sin(TAU * pitches[k] * u) * 0.9 + noise() * 0.5) * env(u, 0.003, 0.05);
    });
    return s * Math.pow(Math.sin(Math.PI * t / dur), 0.6) * 1.8; // walks up, then away
  }));
}

function doorSlam() {
  const hit = (u) => {
    if (u < 0) return 0;
    const phase = TAU * (38 * u + (60 / 7) * (1 - Math.exp(-7 * u)));
    return (Math.sin(phase) * 1.0 + noise() * 0.5) * env(u, 0.002, 0.07);
  };
  return makeBuffer(1.2, throughCeiling(0.2, (t) => (hit(t) + 0.3 * hit(t - 0.24)) * 1.8));
}

// A TV or an argument through the wall: a voice-like buzz in short "syllables". Not words.
function murmur() {
  const dur = 4.5;
  const syl = [];
  for (let t = 0.2; t < dur - 0.3;) {
    const len = rnd(0.1, 0.32), gap = Math.random() < 0.25 ? rnd(0.2, 0.5) : rnd(0.02, 0.08);
    syl.push({ t0: t, len, amp: rnd(0.5, 1), pitch: Math.random() < 0.5 ? rnd(95, 125) : rnd(150, 200) });
    t += len + gap;
  }
  let phase = 0;
  const lp = lowpass(0.1);
  return makeBuffer(dur, throughCeiling(0.1, (t, i, sr) => {
    const s = syl.find((x) => t >= x.t0 && t < x.t0 + x.len);
    if (!s) return 0;
    const u = (t - s.t0) / s.len;
    phase += (s.pitch * (1 + 0.15 * Math.sin(u * 3))) / sr;
    const saw = 2 * (phase % 1) - 1;
    return lp(saw + noise() * 0.15) * Math.sin(Math.PI * u) * s.amp * 2.2;
  }));
}

// A far-off train or tram: rumble, rail clicks, and once in a while a horn that never gets closer.
function train() {
  const dur = 8;
  const horn = Math.random() < 0.5;
  const rumble = lowpass(0.04);
  const clack = lowpass(0.25); // dull: the clicks come through brick and earth
  return makeBuffer(dur, (t) => {
    const swell = Math.pow(Math.sin(Math.PI * t / dur), 2);
    let s = rumble(noise()) * 3.2;
    // A slow freight over a rail joint, heard through the walls: the rear bogie of one wagon and
    // the front bogie of the next ("ta-dam ... ta-dam"), then a long gap; about one wagon per 1.9 s.
    const w = t % 1.9;
    let k = 0;
    for (const at of [0, 0.17, 0.62, 0.79]) if (w >= at) k += env(w - at, 0.003, 0.05) * (at % 0.62 ? 0.7 : 1);
    s += clack(noise() * k) * 0.9;
    if (horn && t > 2 && t < 3.4) {
      const h = Math.sin(Math.PI * (t - 2) / 1.4);
      s += (Math.sin(TAU * 311 * t) + Math.sin(TAU * 392 * t)) * 0.18 * h;
    }
    return s * swell * 0.9;
  });
}

// A drip landing in a puddle: a little rising "bloop" and a faint echo.
function drip(base) {
  const bloop = (u) => (u < 0 ? 0 : Math.sin(TAU * (base * u + 700 * (u - (1 - Math.exp(-40 * u)) / 40))) * env(u, 0.001, 0.025));
  return makeBuffer(0.7, (t) => (bloop(t) + 0.3 * bloop(t - 0.11) + 0.1 * bloop(t - 0.23)) * 0.6);
}

// Metal lid on the stove hatch: a short noisy knock over ringing, rusty partials.
function hatch() {
  const tones = [[160, 0.18, 0.5], [330, 0.12, 0.35], [610, 0.08, 0.25], [1130, 0.05, 0.12]];
  const lp = lowpass(0.5);
  const clank = (u) => {
    if (u < 0) return 0;
    let s = lp(noise()) * env(u, 0.001, 0.012);
    for (const [f, d, a] of tones) s += Math.sin(TAU * f * u) * a * env(u, 0.001, d);
    return s;
  };
  return makeBuffer(0.8, (t) => (clank(t) + 0.35 * clank(t - 0.09)) * 0.7);
}

// A knife scraping along cable: two rough strokes of high-passed noise.
function scrape() {
  const lp = lowpass(0.35);
  return makeBuffer(0.95, (t) => {
    const x = noise();
    const grit = x - lp(x); // high-passed
    let amp = 0;
    for (const [a, b] of [[0.06, 0.42], [0.5, 0.88]]) {
      if (t > a && t < b) amp = Math.sin(Math.PI * (t - a) / (b - a));
    }
    const tick = env(t, 0.001, 0.015) * 0.8;
    return (grit * amp * (0.7 + 0.3 * Math.sin(TAU * 63 * t)) * 0.9 + noise() * tick) * 0.8;
  });
}

// Paper catalogue: a handful of dry, soft crinkles.
function paper() {
  const bursts = Array.from({ length: 10 }, () => ({ t: rnd(0, 0.38), a: rnd(0.3, 1), d: rnd(0.008, 0.025) }));
  const lp = lowpass(0.3);
  return makeBuffer(0.55, (t) => {
    const x = noise();
    const g = x - lp(x);
    let amp = 0;
    for (const b of bursts) if (t > b.t) amp += b.a * env(t - b.t, 0.002, b.d);
    return g * amp * 0.7;
  });
}

// Buying: a low clunk of a drawer or a cash box, then coins.
function buy() {
  const pings = [[0.1, 2300], [0.16, 2900], [0.22, 3400], [0.3, 2650]];
  const lp = lowpass(0.25);
  return makeBuffer(1.0, (t) => {
    let s = (Math.sin(TAU * (55 * t + (40 / 14) * (1 - Math.exp(-14 * t)))) + lp(noise()) * 0.8) * env(t, 0.002, 0.08);
    for (const [t0, f] of pings) {
      const u = t - t0;
      if (u < 0) continue;
      s += (Math.sin(TAU * f * u) + 0.4 * Math.sin(TAU * f * 2.76 * u)) * 0.22 * env(u, 0.001, 0.1);
    }
    return s * 0.8;
  });
}

// Not enough money: one low, dull thud.
function thud() {
  const lp = lowpass(0.08);
  return makeBuffer(0.45, (t) => {
    const phase = TAU * (42 * t + (28 / 14) * (1 - Math.exp(-14 * t)));
    return (Math.sin(phase) + lp(noise()) * 1.2) * env(t, 0.003, 0.09) * 0.9;
  });
}

// A faint electrical hum: 50 Hz mains and its overtones. One second = whole
// cycles of every part, so it loops without a click.
function hum() {
  return makeBuffer(1, (t) => (Math.sin(TAU * 50 * t) * 0.6 + Math.sin(TAU * 100 * t) * 0.3 + Math.sin(TAU * 150 * t) * 0.1));
}

// Generator loop, one second of whole engine strokes so it joins without a click. Petrol is a
// light two-stroke put-put (~14 per second); diesel is a slow, heavy chug (~7 per second) with more rumble.
function generatorLoop(strokes, rumble) {
  const lp = lowpass(0.12);
  return makeBuffer(1, (t) => {
    const u = (t * strokes) % 1;
    const thump = Math.sin(TAU * (strokes * 6) * t) * Math.pow(1 - u, 3) * 0.7;
    return (thump + lp(noise()) * 0.5 * (1 - u) + Math.sin(TAU * 50 * t) * rumble) * 0.8;
  });
}

const RECIPES = {
  fire: () => fireLoop({}),
  stoveIdle: () => fireLoop({ pops: 4 }),
  stoveRoar: () => fireLoop({ roar: true }),
  stoveIdleBrick: () => fireLoop({ pops: 3, brick: true }),
  stoveRoarBrick: () => fireLoop({ roar: true, brick: true }),
  stoveIdleFurnace: () => fireLoop({ pops: 3, brick: true, furnace: true }),
  stoveRoarFurnace: () => fireLoop({ roar: true, brick: true, furnace: true }),
  genPetrol: () => generatorLoop(14, 0.15),
  genDiesel: () => generatorLoop(7, 0.3),
  hum,
  dripHigh: () => drip(1100),
  dripLow: () => drip(780),
  hatch, scrape, paper, buy, thud,
  upstairsDoor: doorSlam,
  upstairsSteps: steps,
  upstairsMurmur: murmur,
  upstairsTrain: train,
};
