// The recipes for every raid sound. All of them are made from noise and simple
// waves in code (no audio files). Each buffer is made once, the first time it
// is asked for, then reused. That also means nothing is made before the audio
// system exists (it starts on the first click).
//
// Ask for a sound with raidBuffer('drip'): it picks one of a few random
// variants so nothing sounds copy-pasted. The guard's voice has its own helper
// (voiceBuffer) because it must match the length of the line on screen.
import { makeBuffer, noise, env, audioContext } from '../../audio/audio.js';

const SR = 22050;      // same rate as makeBuffer() in audio.js
const TAU = Math.PI * 2;
const rand = (a, b) => a + Math.random() * (b - a);

// --- tiny filters (each call makes a filter with its own memory) -------------
const lowpass = (hz) => {
  const a = 1 - Math.exp((-TAU * hz) / SR);
  let y = 0;
  return (x) => (y += a * (x - y));
};
const highpass = (hz) => {
  const lp = lowpass(hz);
  return (x) => x - lp(x);
};
// A resonance: rings at `hz`. Small `damp` = narrow and whistly, big = soft.
const resonator = () => {
  let low = 0;
  let band = 0;
  return (x, hz, damp = 0.2) => {
    const f = 2 * Math.sin((Math.PI * Math.min(hz, 4500)) / SR);
    low += f * band;
    const high = x - low - damp * band;
    band += f * high;
    return band * damp;
  };
};
// A metal "tink": a few inharmonic sine partials that die away.
const tink = (t, freqs, decay) => freqs.reduce((s, f, i) => s + Math.sin(TAU * f * t) * Math.exp(-t / (decay / (1 + i * 0.5))), 0) / freqs.length;
const gate = (t, from, len) => (t >= from && t < from + len ? t - from : -1);

// Makes a buffer that loops without a click: records a little extra and blends
// the extra into the start.
function loopBuffer(seconds, fn, fade = 0.4) {
  const raw = makeBuffer(seconds + fade, fn);
  const ctx = audioContext();
  if (!raw || !ctx) return raw;
  const n = Math.floor(seconds * SR);
  const f = Math.floor(fade * SR);
  const src = raw.getChannelData(0);
  const buffer = ctx.createBuffer(1, n, SR);
  const out = buffer.getChannelData(0);
  for (let i = 0; i < n; i++) out[i] = src[i];
  for (let i = 0; i < f; i++) out[i] = src[i] * (i / f) + src[n + i] * (1 - i / f);
  return buffer;
}

// The helpers the ambience recipes (ambience.js, trains.js) are built from.
export { SR, TAU, rand, lowpass, highpass, resonator, tink, loopBuffer };

// --- footsteps ---------------------------------------------------------------
// concrete: a dull heel + dust. gravel: the same plus a crunch of small stones.
// Steps on other floors (#145): metal grates clank, glass crunches and tinkles, wood creaks,
// puddles splash, sand and dirt are soft.
function footstepOn(kind) {
  const dust = lowpass(kind === 'sand' ? 900 : kind === 'dirt' ? 1200 : 2200);
  const grit = highpass(2600);
  const tinks = kind === 'glass' ? Array.from({ length: 6 }, () => ({ at: rand(0, 0.12), f: [rand(3200, 5200), rand(5600, 7400)] })) : [];
  const clank = kind === 'metal' ? [rand(280, 360), rand(690, 820), rand(1350, 1600)] : null;
  const creak = kind === 'wood' ? { f: rand(170, 240), at: rand(0.02, 0.06) } : null;
  const splash = highpass(900);
  return makeBuffer(kind === 'wood' ? 0.4 : 0.32, (t) => {
    let s = dust(noise()) * env(t, 0.003, kind === 'sand' ? 0.05 : 0.03) * (kind === 'sand' || kind === 'dirt' ? 0.5 : 0.7);
    s += Math.sin(TAU * (kind === 'wood' ? 110 : 80) * t) * env(t, 0.002, 0.05) * 0.6;
    if (clank) s += tink(t, clank, 0.09) * 0.55;
    for (const k of tinks) { const d = t - k.at; if (d > 0) s += tink(d, k.f, 0.03) * 0.35 + grit(noise()) * Math.exp(-d / 0.008) * 0.25; }
    if (creak) { const d = t - creak.at; if (d > 0) s += Math.sin(TAU * creak.f * (1 + 0.4 * d) * d + 3 * Math.sin(TAU * 7 * d)) * Math.exp(-d / 0.12) * 0.22; }
    if (kind === 'puddle') { s += splash(noise()) * env(t, 0.004, 0.08) * 0.6 + Math.sin(TAU * (600 - 900 * t) * t) * env(t, 0.03, 0.06) * 0.2; }
    return s;
  });
}

// Wading (src/raid/water.js): a dull slosh of low-passed noise, a muffled thud of the boot on the mud
// and a couple of small gurgling bloops. No bright splash: it is a still, murky ditch.
// big: 1 = a step into the water (a short, bigger splash), 0 = a small splash on the way out.
function wadeStep(big = 0.5) {
  const slosh = lowpass(rand(700, 1100));
  const spray = highpass(1500);
  const bloops = Array.from({ length: big > 0.6 ? 3 : 2 }, () => ({ at: rand(0.04, 0.24), f: rand(260, 480) }));
  return makeBuffer(0.4 + big * 0.1, (t) => {
    let s = slosh(noise()) * env(t, 0.03, 0.09 + big * 0.06) * 0.8;
    s += Math.sin(TAU * 70 * t) * env(t, 0.003, 0.05) * 0.5;
    s += spray(noise()) * env(t, 0.01, 0.04) * 0.12 * big;
    for (const b of bloops) { const d = t - b.at; if (d > 0) s += Math.sin(TAU * (b.f + 700 * d) * d) * Math.exp(-d / 0.035) * 0.16; }
    return s;
  });
}

function footstep(kind, power = 1) {
  const dust = lowpass(kind === 'gravel' ? 3200 : 2000);
  const stones = Array.from({ length: kind === 'gravel' ? 10 : 3 }, () => ({ at: rand(0, 0.14), amp: rand(0.3, 1) }));
  const grit = highpass(1800);
  return makeBuffer(0.28, (t) => {
    let s = dust(noise()) * env(t, 0.002, 0.03) * 0.8;
    s += Math.sin(TAU * 85 * t) * env(t, 0.002, 0.045) * 0.7;
    const g = grit(noise());
    for (const st of stones) {
      const d = t - st.at;
      if (d > 0 && d < 0.06) s += g * Math.exp(-d / 0.012) * st.amp * 0.5;
    }
    return s * power;
  });
}

// The guard's boot: heavier and slower than ours. The "drag" is the bad leg scuffing.
function guardStep(drag) {
  const dust = lowpass(1500);
  const scuff = lowpass(1100);
  const grit = highpass(1500);
  const stones = Array.from({ length: 8 }, () => ({ at: rand(0, 0.16), amp: rand(0.3, 1) }));
  return makeBuffer(0.45, (t) => {
    let s = Math.sin(TAU * 62 * t) * env(t, 0.003, drag ? 0.04 : 0.065) * (drag ? 0.5 : 0.9);
    s += dust(noise()) * env(t, 0.002, 0.04) * 0.6;
    if (drag) s += scuff(noise()) * env(t, 0.06, 0.1) * 0.7; // the foot slides on the gravel
    const g = grit(noise());
    for (const st of stones) {
      const d = t - st.at;
      if (d > 0 && d < 0.06) s += g * Math.exp(-d / 0.014) * st.amp * 0.35;
    }
    return s;
  });
}

// --- the guard ---------------------------------------------------------------
// A bunch of keys at his belt: a handful of small metallic ticks close together.
function keys() {
  const hits = Array.from({ length: 8 }, () => ({
    at: rand(0, 0.32),
    amp: rand(0.35, 1),
    freqs: [rand(1800, 2600), rand(2800, 3900), rand(4200, 5200)],
  }));
  return makeBuffer(0.7, (t) => {
    let s = 0;
    for (const h of hits) {
      const d = t - h.at;
      if (d >= 0) s += tink(d, h.freqs, 0.07) * h.amp;
    }
    return s * 0.28;
  });
}

// A voice that says nothing: a buzzing "throat" pushed through two resonances that
// move from syllable to syllable. It sounds like a man talking in the next room.
// `shout`: higher, rougher and cut off hard, like a yell into the dark.
function voice(seconds, { pitch, level, shout = false }) {
  const f1 = resonator();
  const f2 = resonator();
  const syllables = Math.max(1, Math.round(seconds / (shout ? 0.3 : 0.22)));
  const shape = Array.from({ length: syllables }, () => ({ a: rand(350, 800), b: rand(900, 2300), amp: rand(0.45, 1) }));
  let phase = 0;
  return makeBuffer(seconds, (t) => {
    const pos = (t / seconds) * syllables;
    const k = Math.min(syllables - 1, Math.floor(pos));
    const within = pos - k;
    const bump = Math.max(0, Math.sin(Math.PI * Math.min(1, within * 1.08))) ** 0.7;
    phase = (phase + (pitch * (shout ? 1.6 : 1) * (1 + 0.08 * Math.sin(t * 3.1) - (shout ? 0.12 * (t / seconds) : 0))) / SR) % 1;
    const source = (phase * 2 - 1) * 0.7 + noise() * (shout ? 0.5 : 0.25); // raspy
    const y = f1(source, shape[k].a, 0.25) + 0.7 * f2(source, shape[k].b, 0.3);
    const edge = Math.min(1, t / 0.04, (seconds - t) / (shout ? 0.03 : 0.1));
    const out = y * shape[k].amp * bump * edge * level * 2.2;
    return shout ? Math.tanh(out * 2) : out;
  });
}

// Old lungs: a rasp in, a rasp out, with a thin whistle in the middle of it.
function wheeze() {
  const rasp = resonator();
  const whistle = resonator();
  return makeBuffer(1.1, (t) => {
    const inhale = t < 0.5 ? Math.sin((Math.PI * t) / 0.5) : 0;
    const exhale = t >= 0.55 ? Math.sin((Math.PI * (t - 0.55)) / 0.5) * 0.8 : 0;
    const a = inhale + exhale;
    const n = noise();
    return (rasp(n, 1400, 0.5) * 2.2 + whistle(n, 2100 - 150 * inhale, 0.05) * 1.5) * a * 0.55;
  });
}

// Gulp-gulp of a drink going down.
function swallow() {
  const wet = lowpass(500);
  let phase = 0;
  return makeBuffer(0.6, (t) => {
    let s = 0;
    for (const at of [0.08, 0.3]) {
      const d = t - at;
      if (d < 0 || d > 0.2) continue;
      phase += (210 * Math.exp(-d * 9)) / SR;
      s += (Math.sin(TAU * phase) * 0.7 + wet(noise()) * 0.6) * Math.sin((Math.PI * d) / 0.2);
    }
    return s * 0.7;
  });
}

// Breath out after the drink: "aaah".
function sigh() {
  const air = resonator();
  const base = voice(0.9, { pitch: 80, level: 0.18 });
  const data = base.getChannelData(0);
  return makeBuffer(1.0, (t, i) => (data[i] ?? 0) + air(noise(), 800, 0.35) * 0.9 * Math.sin((Math.PI * Math.min(1, t / 1.0)) ** 1.0) * 0.5);
}

// Striking a match for a smoke: a dry scratch, the flare's hiss, then a slow breath out.
function match() {
  const edge = highpass(1800);
  const air = resonator();
  return makeBuffer(1.6, (t) => {
    let s = 0;
    if (t < 0.12) s += edge(noise()) * Math.sin((Math.PI * t) / 0.12) * 0.8;           // scratch
    if (t > 0.1 && t < 0.7) s += edge(noise()) * Math.exp(-(t - 0.1) / 0.18) * 0.35;  // flare
    if (t > 0.8) s += air(noise(), 600, 0.3) * Math.sin((Math.PI * (t - 0.8)) / 0.8) * 0.5; // first drag out
    return s;
  });
}

// Passed out in the hut: a rattling breath in, a lower one out.
function snore() {
  const throat = resonator();
  return makeBuffer(2.8, (t) => {
    let a = 0;
    let f = 320;
    if (t < 1.1) a = Math.sin((Math.PI * t) / 1.1);
    else if (t > 1.3 && t < 2.6) { a = Math.sin((Math.PI * (t - 1.3)) / 1.3) * 0.7; f = 220; }
    const flutter = 0.5 + 0.5 * Math.sin(TAU * 26 * t);
    return throat(noise(), f, 0.3) * 2.4 * a * (0.4 + 0.6 * flutter);
  });
}

// --- the dog -----------------------------------------------------------------
// Tongue-out panting, about four pants a second. The loop is 1.6 s = exactly 6 pants.
function pant() {
  const air = resonator();
  return loopBuffer(1.6, (t) => {
    const a = (0.5 - 0.5 * Math.cos(TAU * 3.75 * t)) ** 2;
    return air(noise(), 1500, 0.45) * 2.4 * a;
  }, 0.2);
}

// One bark. Made as a function so the far-away dog can reuse it.
function barkVoice(pitch) {
  const f1 = resonator();
  const f2 = resonator();
  let phase = 0;
  return (d) => {
    phase = (phase + (pitch * (1.25 - d * 2.2)) / SR) % 1;
    const src = (phase * 2 - 1) * 0.8 + noise() * 0.35;
    const a = env(d, 0.006, 0.09);
    return Math.tanh((f1(src, 700, 0.3) + 0.8 * f2(src, 1500, 0.35)) * a * 4.5);
  };
}
const bark = () => {
  const b = barkVoice(rand(380, 460));
  return makeBuffer(0.4, (t) => b(t));
};
const farDog = () => {
  const b1 = barkVoice(400);
  const b2 = barkVoice(380);
  const muffle = lowpass(700);
  return makeBuffer(1.6, (t) => muffle((t < 0.3 ? b1(t) : 0) + (t > 0.7 && t < 1.1 ? b2(t - 0.7) : 0)) * 0.9);
};

// A thin whine, rising and wobbling.
function whine() {
  let phase = 0;
  return makeBuffer(0.9, (t) => {
    const f = 620 + 450 * Math.sin((Math.PI * t) / 0.9) + 25 * Math.sin(TAU * 7 * t);
    phase += f / SR;
    return Math.sin(TAU * phase) * Math.sin((Math.PI * t) / 0.9) ** 0.8 * 0.4;
  });
}

// Wolfing down a sausage.
function crunch() {
  const flesh = lowpass(1800);
  return makeBuffer(0.6, (t) => {
    let s = 0;
    for (const at of [0, 0.14, 0.3, 0.42]) {
      const d = t - at;
      if (d >= 0) s += flesh(noise()) * Math.exp(-d / 0.03) * 0.9 * (d < 0.12 ? 1 : 0);
    }
    return s;
  });
}

// --- the places --------------------------------------------------------------
// (The constant wind loop is gone, #189: room tones, gusts and far-off events are in ambience.js and trains.js.)

// A drip somewhere in the dark: a quick rising "plip" and a small echo.
function drip() {
  const f0 = rand(1100, 1500);
  return makeBuffer(0.5, (t) => {
    const plip = Math.sin(TAU * (f0 + 1800 * t) * t) * Math.exp(-t / 0.025);
    const e = t - 0.13;
    const echo = e > 0 ? Math.sin(TAU * (f0 * 0.9 + 1600 * e) * e) * Math.exp(-e / 0.04) * 0.25 : 0;
    return (plip + echo) * 0.6;
  });
}

// Loose metal flexing in the wind: a slow stick-slip groan.
function creak() {
  const body = resonator();
  let phase = 0;
  let wander = 0;
  return makeBuffer(1.8, (t) => {
    wander += (noise() - wander) * 0.0008;
    phase += (170 * (1 + 0.3 * Math.sin(t * 4.5)) + 900 * wander) / SR;
    const saw = (phase % 1) * 2 - 1;
    const stick = 0.55 + 0.45 * Math.sin(TAU * 23 * t);
    return body(saw, 900 + 200 * Math.sin(t * 2), 0.3) * 2.2 * stick * env(t, 0.35, 0.55) * 0.9;
  });
}

// A door on dry hinges (#151): a rising stick-slip squeal. steel: a heavier, lower groan.
function doorCreak(steel = false) {
  const body = resonator();
  let phase = 0;
  const base = steel ? rand(150, 190) : rand(320, 420), len = rand(0.55, 0.8);
  return makeBuffer(len + 0.1, (t) => {
    phase += base * (1 + 0.8 * t / len + 0.08 * Math.sin(TAU * 9 * t)) / SR;
    const saw = (phase % 1) * 2 - 1;
    const stick = 0.5 + 0.5 * Math.max(0, Math.sin(TAU * (steel ? 14 : 31) * t)); // the hinge catching and slipping
    return body(saw, steel ? 700 : 1500, 0.25) * 1.8 * stick * env(t, 0.05, len * 0.5) * 0.8;
  });
}

// The door closing: a dull wooden thud and the latch (steel: a ringing clang).
function doorShut(steel = false) {
  const thud = lowpass(steel ? 900 : 500);
  const ring = steel ? [rand(180, 220), rand(470, 530), rand(1100, 1250)] : null;
  return makeBuffer(steel ? 0.9 : 0.4, (t) => {
    let s = thud(noise()) * env(t, 0.002, 0.06) * 1.2 + Math.sin(TAU * (steel ? 70 : 95) * t) * env(t, 0.002, 0.09) * 0.8;
    const latch = t - 0.05;
    if (latch > 0) s += tink(latch, [2400, 3900], 0.02) * 0.3;
    if (ring) s += tink(t, ring, 0.35) * 0.5;
    return s;
  });
}

// A diesel horn far away: two low notes, dulled by distance, swelling and fading.
function horn() {
  const muffle = lowpass(650);
  let p1 = 0;
  let p2 = 0;
  const dur = 3.2;
  return makeBuffer(dur, (t) => {
    const droop = 1 - 0.02 * Math.max(0, t - 2.4);
    p1 = (p1 + (233 * droop) / SR) % 1;
    p2 = (p2 + (311 * droop) / SR) % 1;
    const wave = (p1 * 2 - 1) + (p2 * 2 - 1) * 0.9;
    return muffle(wave) * Math.min(1, t / 0.5, (dur - t) / 1.1) * 0.9;
  });
}

// Wagons knocking together far off: three metal thuds and a rattle.
function railClank() {
  const ring = resonator();
  const ring2 = resonator();
  const muffle = lowpass(1800);
  return makeBuffer(1.6, (t) => {
    let s = 0;
    for (const [at, amp] of [[0, 1], [0.27, 0.8], [0.62, 0.55]]) {
      const d = t - at;
      if (d < 0) continue;
      const n = noise();
      s += (ring(n, 430, 0.1) + ring2(n, 1150, 0.12)) * Math.exp(-d / 0.16) * amp * 3 + Math.sin(TAU * 150 * d) * Math.exp(-d / 0.05) * 0.5 * amp;
    }
    return muffle(s) * 0.6;
  });
}

// --- UI-style action sounds ----------------------------------------------------
// Picking a cable up: a rustle, then the bright "tink" of copper on concrete.
function pickup() {
  const rustle = resonator();
  const bursts = Array.from({ length: 7 }, () => ({ at: rand(0, 0.22), len: rand(0.02, 0.05), amp: rand(0.4, 1) }));
  const freqs = [rand(1650, 1850), rand(2500, 2750), rand(3800, 4100)];
  return makeBuffer(0.7, (t) => {
    let s = 0;
    const n = rustle(noise(), 2800, 0.35);
    for (const b of bursts) {
      const d = gate(t, b.at, b.len);
      if (d >= 0) s += n * 2 * b.amp * Math.sin((Math.PI * d) / b.len);
    }
    const c = t - 0.2;
    if (c >= 0) s += tink(c, freqs, 0.14) * 0.6;
    return s * 0.7;
  });
}

// The flashlight switch: a dry plastic click, a tiny second click as it settles.
function click() {
  const edge = highpass(2000);
  return makeBuffer(0.1, (t) => {
    let s = edge(noise()) * Math.exp(-t / 0.003);
    s += Math.sin(TAU * 3100 * t) * Math.exp(-t / 0.006) * 0.3;
    const d = t - 0.035;
    if (d > 0) s += edge(noise()) * Math.exp(-d / 0.004) * 0.4;
    return s * 0.7;
  });
}

// Cutting the end of a cable: one sharp snip and the crunch of strands.
function snip() {
  const edge = highpass(2500);
  const strands = lowpass(3500);
  return makeBuffer(0.3, (t) => {
    let s = edge(noise()) * Math.exp(-t / 0.006) * 1.0;
    s += Math.sin(TAU * 2300 * t) * Math.exp(-t / 0.02) * 0.5;
    const d = t - 0.04;
    if (d > 0) s += strands(noise()) * Math.exp(-d / 0.03) * 0.5;
    return s * 0.8;
  });
}

// Angle grinder through a thick cable: a rasping whine with a sputter of sparks.
function grind() {
  const rasp = highpass(1800);
  const body = lowpass(900);
  return makeBuffer(0.9, (t) => {
    const fade = env(t, 0.03, 0.25);
    let s = rasp(noise()) * 0.45 * (0.6 + 0.4 * Math.sin(TAU * 95 * t));
    s += Math.sin(TAU * (520 + 30 * Math.sin(TAU * 6 * t)) * t) * 0.18;
    s += body(noise()) * 0.3;
    return s * fade * 0.8;
  });
}

// A cable torn off a wall (#288): plaster cracking and wire scraping out of its brackets, a sharp snap, then the
// loose end clanking against the wall. Short and loud on purpose: the game makes it loud for the guards too.
function tear() {
  const grit = highpass(900);
  const rip = lowpass(2600);
  const body = lowpass(400);
  const snap = highpass(1800);
  return makeBuffer(0.85, (t) => {
    // plaster: a rough crackle of little bursts while the wire drags out
    const drag = t < 0.3 ? env(t, 0.01, 0.18) : 0;
    let s = rip(grit(noise())) * drag * (0.5 + 0.5 * Math.sin(TAU * 38 * t)) * 0.8;
    // the snap when it lets go
    const d = t - 0.3;
    if (d > 0) s += snap(noise()) * Math.exp(-d / 0.012) * 1.0 + Math.sin(TAU * 1500 * d) * Math.exp(-d / 0.02) * 0.4;
    // the loose end swinging back into the wall: a dull knock and a tinny rattle
    const k = t - 0.42;
    if (k > 0) s += body(noise()) * Math.exp(-k / 0.05) * 0.9 + Math.sin(TAU * 2600 * k) * Math.exp(-k / 0.05) * 0.2;
    return s * 0.85;
  });
}

// A mine going off: a flat crack, a deep thump and a rumble of earth. Loud, short, no gore.
function boom() {
  const crack = highpass(1200);
  const rumble = lowpass(260);
  return makeBuffer(1.6, (t) => {
    let s = crack(noise()) * Math.exp(-t / 0.03) * 0.9;
    s += Math.sin(TAU * (90 - 55 * Math.min(t, 0.6)) * t) * Math.exp(-t / 0.35) * 1.0;
    s += rumble(noise()) * Math.exp(-t / 0.5) * 0.9;
    return Math.max(-1, Math.min(1, s * 0.9));
  });
}

// One click of a dosimeter.
function geiger() {
  const tick = highpass(3000);
  return makeBuffer(0.05, (t) => tick(noise()) * Math.exp(-t / 0.004) * 0.8 + Math.sin(TAU * 4200 * t) * Math.exp(-t / 0.002) * 0.3);
}

// Bag full: a dull thud and a rattle of the stuff inside.
function bagFull() {
  const dull = lowpass(500);
  const rattle = highpass(1500);
  return makeBuffer(0.55, (t) => {
    let s = Math.sin(TAU * (75 - 25 * t) * t) * env(t, 0.004, 0.09) * 0.9;
    s += dull(noise()) * env(t, 0.003, 0.05) * 0.7;
    const d = t - 0.1;
    if (d > 0) s += rattle(noise()) * Math.exp(-d / 0.05) * 0.25 * (0.5 + 0.5 * Math.sin(TAU * 40 * d));
    return s;
  });
}

// Getting in the car: the door, the starter grinding, the engine catching and idling off.
function driveHome() {
  const dull = lowpass(700);
  const latch = highpass(2000);
  const motor = lowpass(450);
  const rumble = lowpass(180);
  const dur = 5;
  let phase = 0;
  let crank = 0;
  return makeBuffer(dur, (t) => {
    let s = 0;
    // the door: a heavy thump, then the latch
    s += (Math.sin(TAU * 60 * t) * env(t, 0.003, 0.08) + dull(noise()) * env(t, 0.003, 0.05) * 0.8) * 0.9;
    const l = t - 0.13;
    if (l > 0) s += latch(noise()) * Math.exp(-l / 0.01) * 0.5;
    // the starter: rr-rr-rr
    const c = t - 0.6;
    if (c > 0 && c < 1.0) {
      crank += (80 + 30 * Math.sin(TAU * 6 * c)) / SR;
      const on = Math.sin(TAU * 6.5 * c) > -0.3 ? 1 : 0.15;
      s += motor(((crank % 1) * 2 - 1) + noise() * 0.3) * on * 1.4;
    }
    // the engine catches, a blip of revs, then a lazy idle fading as he pulls away
    const e = t - 1.6;
    if (e > 0) {
      const rpm = 21 + 17 * Math.exp(-((e - 0.35) ** 2) / 0.05) - 0.5 * Math.max(0, e - 2);
      phase = (phase + rpm / SR) % 1;
      const fire = Math.exp(-phase * 7) * (0.7 + 0.3 * Math.sin(e * 9)); // uneven, a tired engine
      s += (motor(fire * 2 - 0.5 + noise() * 0.2) * 1.8 + rumble(noise()) * 1.5) * Math.min(1, e / 0.1) * Math.min(1, (dur - t) / 1.6);
    }
    return s * 0.7;
  });
}

// --- live wires and the fuse box ------------------------------------------------
// A faint 50 Hz mains buzz with harmonics, loops cleanly (whole number of cycles).
function buzz() {
  const hiss = lowpass(2500);
  return loopBuffer(1, (t) => {
    let s = Math.sin(TAU * 100 * t) * 0.5 + Math.sin(TAU * 200 * t) * 0.3 + Math.sin(TAU * 300 * t) * 0.18;
    s += hiss(noise()) * 0.12 * (0.6 + 0.4 * Math.sin(TAU * 7 * t));
    return s * 0.5;
  }, 0.2);
}

// A little electric spark: a dry crackle of a few snaps.
function spark() {
  const edge = highpass(2000);
  const snaps = [0, 0.03, 0.055, 0.1].map((at) => ({ at: at + rand(0, 0.01), amp: rand(0.5, 1) }));
  return makeBuffer(0.25, (t) => {
    let s = 0;
    for (const sn of snaps) {
      const d = t - sn.at;
      if (d > 0) s += edge(noise()) * Math.exp(-d / 0.004) * sn.amp;
    }
    return s * 0.8;
  });
}

// The shock: a hard crackle and a thump in the chest.
function zap() {
  const edge = highpass(1500);
  return makeBuffer(0.7, (t) => {
    let s = edge(noise()) * Math.exp(-t / 0.12) * (0.5 + 0.5 * Math.sign(Math.sin(TAU * 60 * t)));
    s += Math.sin(TAU * (90 - 40 * t) * t) * env(t, 0.003, 0.15) * 0.9;
    return s * 0.9;
  });
}

// The main breaker thrown: a heavy metal clunk, then the hum dying away.
function breaker() {
  const dull = lowpass(700);
  return makeBuffer(1.1, (t) => {
    let s = Math.sin(TAU * 55 * t) * env(t, 0.003, 0.12) * 1.0;
    s += dull(noise()) * env(t, 0.002, 0.04) * 0.8;
    s += tink(t, [310, 770, 1330], 0.09) * Math.exp(-t / 0.15) * 0.5;
    const d = t - 0.16;
    if (d > 0) s += Math.sin(TAU * 70 * d) * env(d, 0.003, 0.07) * 0.5; // the second, softer clack
    const e = t - 0.3;
    if (e > 0) s += Math.sin(TAU * 100 * t) * Math.exp(-e / 0.22) * 0.25; // hum running down
    return s * 0.85;
  });
}

// A blank cartridge fired into the air: a sharp crack and a short echo off the sheds.
function bang() {
  const hp = highpass(200);
  const tail = lowpass(900);
  return makeBuffer(1.6, (t) => {
    const crack = hp(noise()) * Math.exp(-t * 55) * 1.6;
    const thump = Math.sin(TAU * 90 * t) * Math.exp(-t * 18) * 0.9;
    const echo = t > 0.18 ? tail(noise()) * Math.exp(-(t - 0.18) * 5) * 0.35 : 0;
    return Math.tanh((crack + thump + echo) * 1.6);
  });
}

// The depot office's burglar alarm: a Soviet loud electric bell ("gromkiy zvonok"). A motor-driven hammer
// rattles on a big dented gong, ~17 strikes a second, sour and out of tune (two close partials beat against
// each other), with the mains buzz of the coil under it and a hard clip. Rings 1.5 s, a short gap, again.
function alarmBell() {
  const edge = highpass(1800);
  const buzz = lowpass(700);
  const PARTS = [[1180, 1], [1241, 0.8], [1890, 0.55], [2710, 0.4], [3560, 0.25]];   // the dented gong
  const RATE = 17, RING = 1.55, TOTAL = 2.3;
  return loopBuffer(TOTAL, (t) => {
    if (t > RING + 0.35) return 0;
    const open = t < RING ? Math.min(1, t / 0.03, (RING - t) / 0.04) : 0;      // the motor starts and stops quickly
    const since = ((t * RATE) % 1) / RATE;                                      // s since this strike
    let s = 0;
    for (const [f, a] of PARTS) s += Math.sin(TAU * f * t) * a * Math.exp(-since / (0.045 / (1 + f / 3000)));
    s += edge(noise()) * Math.exp(-since / 0.004) * 0.9;                        // the hammer's click
    s += buzz(Math.sign(Math.sin(TAU * 100 * t)) * 0.5 + noise() * 0.1) * 0.35; // coil buzz at twice the mains
    const tail = t >= RING ? Math.exp(-(t - RING) / 0.12) * Math.sin(TAU * 1180 * t) * 0.35 : 0;   // the gong rings on a moment
    return Math.tanh((s * open * 0.8 + tail) * 1.9) * 0.95;
  }, 0.1);
}

// Handcuffs closing (the cuffing scene, src/raid/cuffScene.js): a short, dry ratchet "zzzt" of the
// pawl running over the teeth, then the hard steel click as the lock bites. No ring, no echo.
function cuffClick() {
  const edge = highpass(2500);
  return makeBuffer(0.28, (t) => {
    let s = 0;
    for (let i = 0; i < 4; i++) { const d = t - i * 0.022; if (d > 0) s += edge(noise()) * Math.exp(-d / 0.0025) * 0.5; }   // the teeth
    const k = t - 0.1;
    if (k > 0) s += tink(k, [2300, 3400, 5200], 0.012) * 0.9 + edge(noise()) * Math.exp(-k / 0.003);                      // the lock
    return Math.tanh(s * 1.4) * 0.75;
  });
}

// --- the catalogue -------------------------------------------------------------
// name -> { variants: how many random versions, make(variant) }
const RECIPES = {
  stepConcrete: { variants: 3, make: () => footstep('concrete') },
  stepGravel: { variants: 3, make: () => footstep('gravel') },
  stepMetal: { variants: 3, make: () => footstepOn('metal') },
  stepGlass: { variants: 3, make: () => footstepOn('glass') },
  stepWood: { variants: 3, make: () => footstepOn('wood') },
  stepPuddle: { variants: 3, make: () => footstepOn('puddle') },
  stepWater: { variants: 3, make: () => wadeStep(0.5) },
  splashIn: { variants: 2, make: () => wadeStep(1) },
  splashOut: { variants: 2, make: () => wadeStep(0.2) },
  stepSand: { variants: 3, make: () => footstepOn('sand') },
  stepDirt: { variants: 3, make: () => footstepOn('dirt') },
  guardStep: { variants: 2, make: () => guardStep(false) },
  guardDrag: { variants: 2, make: () => guardStep(true) },
  keys: { variants: 3, make: keys },
  bang: { variants: 1, make: bang },
  wheeze: { variants: 1, make: wheeze },
  swallow: { variants: 1, make: swallow },
  sigh: { variants: 1, make: sigh },
  snore: { variants: 1, make: snore },
  match: { variants: 1, make: match },
  pant: { variants: 1, make: pant },
  bark: { variants: 3, make: bark },
  whine: { variants: 1, make: whine },
  crunch: { variants: 1, make: crunch },
  drip: { variants: 3, make: drip },
  creak: { variants: 2, make: creak },
  doorCreak: { variants: 2, make: () => doorCreak(false) },
  doorCreakSteel: { variants: 2, make: () => doorCreak(true) },
  doorShut: { variants: 2, make: () => doorShut(false) },
  doorShutSteel: { variants: 1, make: () => doorShut(true) },
  horn: { variants: 1, make: horn },
  railClank: { variants: 2, make: railClank },
  farDog: { variants: 2, make: farDog },
  pickup: { variants: 3, make: pickup },
  snip: { variants: 2, make: snip },
  click: { variants: 1, make: click },
  grind: { variants: 1, make: grind },
  tear: { variants: 2, make: tear },
  boom: { variants: 1, make: boom },
  geiger: { variants: 3, make: geiger },
  bagFull: { variants: 1, make: bagFull },
  driveHome: { variants: 1, make: driveHome },
  buzz: { variants: 1, make: buzz },
  spark: { variants: 2, make: spark },
  zap: { variants: 1, make: zap },
  breaker: { variants: 1, make: breaker },
  alarmBell: { variants: 1, make: alarmBell },
  cuffClick: { variants: 1, make: cuffClick },
};

const cache = new Map();
function cached(key, make) {
  let b = cache.get(key);
  if (!b) {
    b = make();
    if (b) cache.set(key, b); // null while the audio system is not ready yet: try again later
  }
  return b;
}

// A (random variant of a) sound by name, or null if audio isn't ready.
export function raidBuffer(name, variant) { // variant: a fixed one (used by tools/export_sounds.html), else random
  const r = RECIPES[name];
  if (!r || !audioContext()) return null;
  const v = variant ?? Math.floor(Math.random() * r.variants);
  return cached(`${name}${v}`, r.make);
}

// The guard's voice for a line that lasts about `seconds`. Two men, two throats.
const VOICES = { kaban: 82, suchar: 112, kapiszon: 150, musor: 68 };
const LENGTHS = [0.9, 1.6, 2.5, 3.4];
export function voiceBuffer(variant, { shout = false, quiet = false, seconds = 1.5 } = {}) {
  if (!audioContext()) return null;
  const length = LENGTHS.reduce((best, l) => (Math.abs(l - seconds) < Math.abs(best - seconds) ? l : best), LENGTHS[0]);
  const pitch = VOICES[variant] ?? 95;
  const kind = shout ? 'shout' : quiet ? 'quiet' : 'mutter';
  const level = shout ? 0.8 : quiet ? 0.35 : 0.5;
  return cached(`voice_${variant}_${kind}_${length}`, () => voice(length, { pitch, level, shout }));
}
