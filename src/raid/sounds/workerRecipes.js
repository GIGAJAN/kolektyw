// The railway worker's own sounds, made in code like every other sound in the game
// (see raidSounds.js). Boots on gravel are borrowed from there; what is new here is
// the whistling, coughs, a knuckle on metal, a zip, a trickle on leaves, and his voice
// (pitched per man, so the five of them do not all shout with one throat).
// Each buffer is made once on first use and reused.
import { makeBuffer, noise, env, audioContext } from '../../audio/audio.js';
import { SR, TAU, rand, lowpass, highpass, resonator, tink, loopBuffer } from './raidSounds.js';

// A little tune with no tune in it: 6-9 notes wandering about, a soft vibrato, some breath.
function whistle() {
  const notes = Array.from({ length: 6 + Math.floor(Math.random() * 4) }, () => ({ f: rand(850, 1500), len: rand(0.14, 0.34) }));
  const total = notes.reduce((s, n) => s + n.len + 0.04, 0);
  const breath = highpass(2500);
  let phase = 0;
  return makeBuffer(total, (t) => {
    let at = 0;
    for (const n of notes) {
      const d = t - at;
      at += n.len + 0.04;
      if (d < 0 || d >= n.len) continue;
      const glide = 1 + 0.03 * Math.sin(TAU * 5.5 * d) + 0.05 * (1 - d / n.len) * (n.f > 1200 ? -1 : 1);
      phase += (n.f * glide) / SR;
      const a = Math.min(1, d / 0.03, (n.len - d) / 0.05);
      return (Math.sin(TAU * phase) * 0.8 + breath(noise()) * 0.12) * a * 0.5;
    }
    return 0;
  });
}

// A low chesty cough: two short bursts of voiced noise through a chest resonance.
function cough(pitch) {
  const chest = resonator();
  const rasp = resonator();
  let phase = 0;
  return makeBuffer(0.65, (t) => {
    let s = 0;
    for (const at of [0.04, 0.3]) {
      const d = t - at;
      if (d < 0 || d > 0.2) continue;
      phase += (pitch * (1.3 - d * 2)) / SR;
      const a = Math.sin((Math.PI * d) / 0.2) ** 0.8;
      const n = noise();
      s += (chest(n * 0.8 + Math.sin(TAU * phase) * 0.4, 700, 0.3) * 1.8 + rasp(n, 1500, 0.35) * 1.2) * a;
    }
    return s * 0.7;
  });
}

// "Ahem": a rising rough hum with a rasp over it.
function throatClear(pitch) {
  const rasp = resonator();
  const body = resonator();
  let phase = 0;
  return makeBuffer(0.8, (t) => {
    const a = Math.sin((Math.PI * Math.min(1, t / 0.8)) ** 1.0) * env(t, 0.02, 1);
    phase += (pitch * 1.1 * (1 + 0.5 * t)) / SR;
    const n = noise();
    return (body((phase % 1) * 2 - 1 + n * 0.5, 600 + 300 * t, 0.3) * 1.6 + rasp(n, 1700, 0.4) * 1.4 * (t < 0.15 ? 1 : 0.4)) * a * 0.7;
  });
}

// A knuckle (or a glove) on the axle box: two or three dull "tok"s, a little ring in the iron.
function knock() {
  const hits = [0, rand(0.16, 0.24), rand(0.4, 0.55)].slice(0, 2 + Math.floor(Math.random() * 2));
  const dust = lowpass(1800);
  const f = [rand(240, 320), rand(520, 700), rand(1100, 1500)];
  return makeBuffer(0.8, (t) => {
    let s = 0;
    for (const at of hits) {
      const d = t - at;
      if (d < 0) continue;
      s += tink(d, f, 0.07) * 0.6 + dust(noise()) * Math.exp(-d / 0.008) * 0.5;
    }
    return s * 0.6;
  });
}

// A zip: a quick ratchet of tiny clicks. Up = closing (rising), down = opening (falling).
function zip(up) {
  const dur = 0.55;
  const click = highpass(2800);
  let phase = 0;
  let sinceClick = 1;
  return makeBuffer(dur, (t) => {
    const x = t / dur;
    const rate = up ? 50 + 60 * x : 110 - 60 * x;           // clicks per second
    const before = Math.floor(phase);
    phase += rate / SR;
    sinceClick = Math.floor(phase) !== before ? 0 : sinceClick + 1 / SR;
    return click(noise()) * Math.exp(-sinceClick / 0.0016) * Math.min(1, x * 10, (1 - x) * 10) * 0.6;
  });
}

// A soft trickle on dry leaves: low-passed hiss, a few random wet plips, a faint rustle. Loops.
function trickle() {
  const hiss = lowpass(1800);
  const hiss2 = highpass(600);
  const rustle = highpass(3500);
  const drops = Array.from({ length: 14 }, () => ({ at: rand(0, 2.6), f: rand(500, 900) }));
  return loopBuffer(2.6, (t) => {
    let s = hiss2(hiss(noise())) * (0.55 + 0.25 * Math.sin(TAU * 1.7 * t)) * 0.5;
    for (const d of drops) { const x = t - d.at; if (x > 0 && x < 0.08) s += Math.sin(TAU * (d.f + 900 * x) * x) * Math.exp(-x / 0.02) * 0.14; }
    s += rustle(noise()) * 0.07 * Math.max(0, Math.sin(TAU * 3.1 * t) * Math.sin(TAU * 0.7 * t));
    return s * 0.6;
  });
}

// His voice: vowel shapes for a short word, pitched per man. Same recipe as the guards' voice
// (a buzz through two resonances), but with the syllables written out.
const VOWEL = { e: [520, 1900], o: [450, 850], a: [750, 1250], i: [300, 2200], u: [330, 900], h: [900, 1700] };
const WORDS = {
  // "Hej!": a sharp breathy h, then e-i, pitched up and cracking
  hej: { dur: 0.6, shout: true, syl: [['h', 0.12, 0.5], ['e', 0.26, 1], ['i', 0.22, 0.8]] },
  // "Ochrona!": o-khro-na, shouted and hurried
  ochrona: { dur: 1.15, shout: true, syl: [['o', 0.2, 0.9], ['h', 0.2, 0.7], ['o', 0.24, 1], ['a', 0.38, 0.85]] },
  // a grumble to himself, no real words
  mutter: { dur: 1.4, shout: false, syl: [['u', 0.22, 0.6], ['o', 0.25, 0.8], ['e', 0.2, 0.6], ['a', 0.3, 0.7], ['o', 0.3, 0.5]] },
};
function voice(word, pitch) {
  const W = WORDS[word];
  const f1 = resonator();
  const f2 = resonator();
  const total = W.syl.reduce((s, x) => s + x[1], 0);
  let phase = 0;
  return makeBuffer(total + 0.05, (t) => {
    let at = 0;
    let k = W.syl.length - 1;
    for (let i = 0; i < W.syl.length; i++) { if (t < at + W.syl[i][1]) { k = i; break; } at += W.syl[i][1]; }
    const [v, len, amp] = W.syl[k];
    const within = Math.min(1, Math.max(0, (t - at) / len));
    const bump = Math.sin(Math.PI * within) ** 0.6;
    const lift = W.shout ? 1.5 - 0.35 * (t / total) : 1;
    phase = (phase + (pitch * lift * (1 + 0.06 * Math.sin(t * 3.3))) / SR) % 1;
    const breathy = v === 'h' ? 0.9 : W.shout ? 0.45 : 0.25;
    const src = (phase * 2 - 1) * (v === 'h' ? 0.3 : 0.7) + noise() * breathy;
    const y = f1(src, VOWEL[v][0], 0.25) + 0.7 * f2(src, VOWEL[v][1], 0.3);
    const edge = Math.min(1, t / 0.02, (total - t) / 0.05);
    const out = y * amp * bump * edge * (W.shout ? 2.6 : 1.8);
    return W.shout ? Math.tanh(out * 2) * 0.8 : out * 0.7;
  });
}

const RECIPES = {
  whistle: { variants: 4, make: whistle },
  knock: { variants: 3, make: knock },
  zipDown: { variants: 1, make: () => zip(false) },
  zipUp: { variants: 1, make: () => zip(true) },
  trickle: { variants: 1, make: trickle },
};

const cache = new Map();
function cached(key, make) {
  let b = cache.get(key);
  if (!b) {
    b = make();
    if (b) cache.set(key, b); // null while audio is not ready: try again later
  }
  return b;
}

// A (random variant of a) worker sound by name, or null if audio is not ready.
export function workerBuffer(name) {
  const r = RECIPES[name];
  if (!r || !audioContext()) return null;
  const v = Math.floor(Math.random() * r.variants);
  return cached(`${name}${v}`, r.make);
}

// Sounds with his own pitch in them: 'hej' | 'ochrona' | 'mutter' | 'cough' | 'throat'.
// Pitch is rounded to 5 Hz so each man makes (and caches) only a few buffers.
export function workerVoiceBuffer(kind, pitch) {
  if (!audioContext()) return null;
  const p = Math.round(pitch / 5) * 5;
  if (kind === 'cough') return cached(`cough${p}`, () => cough(p));
  if (kind === 'throat') return cached(`throat${p}`, () => throatClear(p));
  return cached(`${kind}${p}`, () => voice(kind, p));
}
