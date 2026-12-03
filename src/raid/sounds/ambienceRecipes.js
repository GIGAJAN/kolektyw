// The recipes for the quiet things you hear in a raid place (#189): room tones, gusts of
// wind, and the far-off events of each place. All made from noise and simple waves in code.
// Nothing here is loud: they sit far below steps, guards, dogs and doors.
// Where and how often each plays is in src/data/raidSounds.js (`places`).
import { makeBuffer, noise, env } from '../../audio/audio.js';
import { SR, TAU, rand, lowpass, highpass, resonator, tink, loopBuffer } from './raidSounds.js';

const bell = (u) => Math.sin(Math.PI * Math.min(1, Math.max(0, u))) ** 2; // 0 -> 1 -> 0
const pick = (a) => a[Math.floor(Math.random() * a.length)];

// --- room tones (the always-on bed) -------------------------------------------
// Dark and low: a hush, not wind. Inside is a little warmer with a mains hum, a hall hums
// more, outside is airier and thinner. The only "breath" is 8% once per loop, no swell.
export function tone(kind) {
  const dark = lowpass(kind === 'outdoor' ? 240 : 150);
  const sub = lowpass(60);
  const hum = kind === 'hall' ? 0.05 : kind === 'indoor' ? 0.025 : 0;
  return loopBuffer(6, (t) => {
    const breath = 1 + 0.08 * Math.sin((TAU * t) / 6);
    let s = (dark(noise()) * 3.2 + sub(noise()) * 6) * breath;
    s += hum * (Math.sin(TAU * 50 * t) + 0.5 * Math.sin(TAU * 100 * t));
    return s;
  });
}

// --- gusts: a few seconds of wind that comes and goes (never a loop) ----------
// field: over open ground. planks: through the gaps in a barn wall, with a thin whistle.
// whistle: a broken pane, mostly the thin whistle.
export function gust(kind) {
  const len = kind === 'field' ? 9 : kind === 'planks' ? 6 : 4;
  const body = lowpass(kind === 'field' ? 450 : 300);
  const air = lowpass(1500);
  const pane = resonator();
  const pane2 = resonator();
  const f0 = rand(620, 900);
  const phase = rand(0, TAU);
  return makeBuffer(len, (t) => {
    const g = bell(t / len) ** 1.3 * (0.8 + 0.2 * Math.sin(TAU * 0.9 * t + phase));
    const w = kind === 'whistle' ? 0.25 : 1;
    let s = body(noise()) * 3 * g * w + air(noise()) * 0.5 * g * g * w;
    if (kind !== 'field') {
      const n = noise();
      const k = kind === 'whistle' ? 1.2 : 0.55;
      s += (pane(n, f0 * (0.9 + 0.2 * g), 0.05) + 0.5 * pane2(n, f0 * 1.52 * (0.9 + 0.2 * g), 0.06)) * 1.8 * k * g ** 3;
    }
    return s;
  });
}

// --- murmur: voices that say nothing ------------------------------------------
// Phrases of syllables (a buzzing throat through two moving resonances, like guardSounds'
// voices) with pauses, then muffled. `pitches`: who talks, taking turns (a man, a woman).
// `radio`: thin and boxy, with static and a squelch click at the end.
function murmur(seconds, { pitches, lp, radio = false, level = 0.5 }) {
  const f1 = resonator();
  const f2 = resonator();
  const mute = lowpass(lp);
  const mute2 = lowpass(lp);
  const cut = highpass(radio ? 500 : 80);
  const hiss = lowpass(radio ? 3200 : 1800);
  const segs = [];
  let at = rand(0.1, 0.4);
  let who = 0;
  while (at < seconds - 0.4) {
    const pitch = pitches[who % pitches.length] * rand(0.95, 1.05);
    const n = 3 + Math.floor(Math.random() * 5);
    for (let i = 0; i < n && at < seconds - 0.3; i++) {
      const len = rand(0.11, 0.26);
      segs.push({ at, len, a: rand(350, 800), b: rand(900, 2300), amp: rand(0.5, 1), pitch });
      at += len + rand(0, 0.04);
    }
    at += rand(0.3, 0.9);
    if (Math.random() < 0.7) who++;
  }
  let k = 0;
  let phase = 0;
  return makeBuffer(seconds, (t) => {
    while (k < segs.length && t >= segs[k].at + segs[k].len) k++;
    const seg = segs[k];
    const on = seg && t >= seg.at;
    const bump = on ? Math.sin((Math.PI * (t - seg.at)) / seg.len) ** 0.7 : 0;
    if (on) phase = (phase + (seg.pitch * (1 + 0.08 * Math.sin(t * 3.1))) / SR) % 1;
    const src = on ? (phase * 2 - 1) * 0.7 + noise() * 0.25 : 0;
    const y = f1(src, seg?.a ?? 500, 0.25) + 0.7 * f2(src, seg?.b ?? 1500, 0.3);
    let o = mute2(mute(cut(y * (on ? seg.amp : 0) * bump * level * 2.2)));
    if (radio) {
      o += hiss(noise()) * 0.1;
      const q = t - (seconds - 0.2); // the squelch: a short burst of noise as the key is released
      if (q > 0 && q < 0.1) o += hiss(noise()) * 0.5 * Math.exp(-q / 0.03);
      if (t < 0.03) o += noise() * 0.3;
    }
    return o * Math.min(1, t / 0.05, (seconds - t) / 0.1);
  });
}
// A TV or two people talking in the next flat; a soldier's radio.
export const tvMurmur = () => murmur(6, { pitches: pick([[105, 200], [110], [195, 108]]), lp: 900 });
export const radioCrackle = () => murmur(4.2, { pitches: [118], lp: 2800, radio: true, level: 0.55 });

// --- panel block --------------------------------------------------------------
// Water pipes: a gurgle in the riser, then a few dull knocks (water hammer) that fade.
export function pipeKnock() {
  const gurgle = lowpass(500);
  const thump = lowpass(400);
  const pitch = rand(150, 230);
  const bubble = rand(8, 10);
  const knocks = [];
  let at = 0.95;
  for (let i = 0, n = 3 + Math.floor(Math.random() * 3); i < n; i++) { knocks.push({ at, amp: 1 - i * 0.17 }); at += rand(0.25, 0.5); }
  return makeBuffer(at + 0.8, (t) => {
    let s = gurgle(noise()) * 1.5 * bell(t / 0.95) * (0.5 + 0.5 * Math.sin(TAU * bubble * t)) * (t < 0.95 ? 1 : 0);
    for (const k of knocks) {
      const d = t - k.at;
      if (d >= 0 && d < 0.5) s += (tink(d, [pitch, pitch * 2.4, pitch * 3.9], 0.11) * 1.2 + thump(noise()) * Math.exp(-d / 0.012) * 0.8) * k.amp;
    }
    return s * 0.7;
  });
}

// A lift in its shaft: a relay clack, the motor spinning up to a steady whirr with the
// cable sheave rattling, then spinning down and a dull clunk as it stops.
export function liftMotor() {
  const len = 6.5;
  const whirr = lowpass(1100);
  const rattle = lowpass(350);
  let phase = 0;
  return makeBuffer(len, (t) => {
    const up = Math.min(1, Math.max(0, (t - 0.25) / 0.8));
    const down = Math.min(1, Math.max(0, (len - 0.7 - t) / 0.8));
    const run = Math.min(up, down);
    phase = (phase + (40 + 70 * run) / SR) % 1;
    let s = whirr((phase * 2 - 1) * 0.6 + Math.sin(TAU * phase * 2) * 0.25) * run * 1.4;
    s += rattle(noise()) * run * 0.7 * (0.6 + 0.4 * Math.sin(TAU * 6 * t));
    if (t < 0.15) s += tink(t, [900, 2100], 0.01) * 0.5; // the contactor
    const d = t - (len - 0.7);
    if (d > 0) s += tink(d, [120, 310], 0.09) * 0.6; // the car settles
    return s * 0.55;
  });
}

// Someone climbing the stairs above: slow, heavy, dull steps, and a door at the top.
export function stairSteps() {
  const dull = lowpass(500);
  const steps = Array.from({ length: 7 }, (_, i) => ({ at: 0.2 + i * 0.62 + rand(-0.04, 0.04), amp: rand(0.7, 1) }));
  const doorAt = 0.2 + 7 * 0.62 + 0.5;
  const slam = lowpass(260);
  return makeBuffer(doorAt + 0.6, (t) => {
    let s = 0;
    for (const st of steps) {
      const d = t - st.at;
      if (d >= 0 && d < 0.2) s += (dull(noise()) * Math.exp(-d / 0.04) * 0.9 + Math.sin(TAU * 75 * d) * Math.exp(-d / 0.06)) * st.amp;
    }
    const d = t - doorAt;
    if (d >= 0) s += slam(noise()) * Math.exp(-d / 0.15) * 1.2 + Math.sin(TAU * 55 * d) * Math.exp(-d / 0.12);
    return s * 0.7;
  });
}

// A car going past outside: an engine note that rises and falls, tyres hissing on wet road.
export function carPass() {
  const len = 7;
  const body = resonator();
  const tyre = lowpass(1800);
  let phase = 0;
  const base = rand(62, 80);
  return makeBuffer(len, (t) => {
    const u = t / len;
    const a = bell(u) ** 1.4;
    phase = (phase + (base * (1.18 - 0.36 * u)) / SR) % 1; // Doppler: the pitch drops as it passes
    const saw = (phase * 2 - 1) * (0.75 + 0.25 * Math.sin(TAU * 24 * t));
    return (body(saw, 190 + 80 * a, 0.3) * 2.2 + tyre(noise()) * 0.5 * a) * a;
  });
}

// --- telephone exchange -------------------------------------------------------
// Relays clicking in a burst: a rack of electromechanical switches working through a call.
export function relayBurst() {
  const edge = highpass(1500);
  const thud = lowpass(700);
  const clicks = [];
  let at = 0.05;
  for (let i = 0, n = 10 + Math.floor(Math.random() * 20); i < n; i++) {
    clicks.push({ at, amp: rand(0.3, 1), f: [rand(1800, 2600), rand(3500, 4800)] });
    at += Math.random() < 0.15 ? rand(0.15, 0.3) : rand(0.02, 0.09);
  }
  return makeBuffer(at + 0.2, (t) => {
    let imp = 0;
    let ring = 0;
    for (const c of clicks) {
      const d = t - c.at;
      if (d < 0 || d > 0.05) continue;
      imp += c.amp * Math.exp(-d / 0.003);
      if (d < 0.03) ring += tink(d, c.f, 0.006) * c.amp;
    }
    return (edge(noise()) * imp * 0.6 + thud(noise()) * imp * 0.5 + ring * 0.5) * 0.7;
  });
}

// A tired fluorescent tube: flickers on with ballast ticks, buzzes at 100 Hz, fades out.
export function tubeBuzz() {
  const len = 4;
  const hiss = lowpass(2500);
  const flick = rand(11, 15);
  return makeBuffer(len, (t) => {
    const on = t < 0.5 ? (Math.sin(TAU * flick * t) > 0.2 ? 1 : 0.15) : 1;
    let s = Math.sin(TAU * 100 * t) * 0.5 + Math.sin(TAU * 200 * t) * 0.3 + Math.sin(TAU * 300 * t) * 0.18;
    s += hiss(noise()) * 0.1 * (0.6 + 0.4 * Math.sin(TAU * 7 * t));
    if (t < 0.04) s += tink(t, [1600, 3100], 0.008) * 0.8;
    return s * on * 0.45 * Math.min(1, t / 0.03, (len - t) / 1.2);
  });
}

// A rat running along a cable tray: runs of tiny scratchy ticks, sometimes a squeak.
export function ratScuttle() {
  const tick = highpass(2500);
  const pat = lowpass(900);
  const runs = [];
  let at = 0.05;
  for (let i = 0, n = 2 + Math.floor(Math.random() * 2); i < n; i++) {
    const len = rand(0.25, 0.5);
    const ticks = [];
    for (let x = at; x < at + len; x += rand(0.035, 0.06)) ticks.push({ at: x, amp: rand(0.4, 1) });
    runs.push(...ticks);
    at += len + rand(0.15, 0.3);
  }
  const squeak = Math.random() < 0.5 ? at - 0.1 : -1;
  return makeBuffer(at + 0.3, (t) => {
    let imp = 0;
    for (const k of runs) {
      const d = t - k.at;
      if (d >= 0 && d < 0.03) imp += k.amp * Math.exp(-d / 0.004);
    }
    let s = tick(noise()) * imp * 0.7 + pat(noise()) * imp * 0.3;
    const q = t - squeak;
    if (squeak > 0 && q > 0 && q < 0.09) s += Math.sin(TAU * (4200 + 1500 * q / 0.09) * q) * Math.sin((Math.PI * q) / 0.09) * 0.12;
    return s;
  });
}

// --- kolkhoz barn -------------------------------------------------------------
// An old roof beam working in the cold: a low, slow stick-slip groan.
export function beamCreak() {
  const len = rand(1.8, 2.8);
  const body = resonator();
  const f0 = rand(70, 110);
  const slip = rand(10, 11);
  const formant = rand(255, 265);
  let phase = 0;
  let wander = 0;
  return makeBuffer(len, (t) => {
    wander += (noise() - wander) * 0.0008;
    phase = (phase + (f0 * (1 + 0.3 * Math.sin(t * 3.5)) + 500 * wander) / SR) % 1;
    const stick = 0.3 + 0.7 * Math.max(0, Math.sin(TAU * slip * t)) ** 2;
    return body((phase * 2 - 1), formant + 150 * bell(t / len), 0.3) * 2.2 * stick * bell(t / len) * 0.8;
  });
}

// A crow: two to four harsh falling "kaah" calls, dulled by distance.
export function crow() {
  const f1 = resonator();
  const f2 = resonator();
  const far = lowpass(2200);
  const calls = [];
  let at = 0.05;
  for (let i = 0, n = 2 + Math.floor(Math.random() * 3); i < n; i++) { calls.push({ at, f: rand(460, 560) }); at += rand(0.45, 0.6); }
  let phase = 0;
  return makeBuffer(at + 0.2, (t) => {
    let s = 0;
    for (const c of calls) {
      const d = t - c.at;
      if (d < 0 || d > 0.34) continue;
      phase = (phase + (c.f * (1.1 - 0.9 * d)) / SR) % 1;
      const src = (phase * 2 - 1) * (1 + 0.5 * Math.sin(TAU * 70 * d)) * 0.6 + noise() * 0.4;
      s += (f1(src, 900, 0.3) + 0.7 * f2(src, 1800, 0.3)) * env(d, 0.02, 0.15) * 2;
    }
    return far(s) * 0.9;
  });
}

// --- radar base ---------------------------------------------------------------
// A slack antenna cable flicking a mast in the wind: a few thin metallic pings.
export function cablePing() {
  const f0 = rand(380, 620);
  const taps = [];
  let at = 0.1;
  for (let i = 0, n = 3 + Math.floor(Math.random() * 4); i < n; i++) { taps.push({ at, amp: rand(0.4, 1) }); at += rand(0.25, 0.9); }
  return makeBuffer(at + 1.2, (t) => {
    let s = 0;
    for (const k of taps) {
      const d = t - k.at;
      if (d >= 0) s += tink(d, [f0, f0 * 2.76, f0 * 5.4], 0.35) * k.amp;
    }
    return s * 1.2;
  });
}

// A diesel generator far off: a slow heavy chug, 4 a second, with a deep note under it.
// A 4 s loop with whole numbers of chugs and hum cycles, so it joins up.
export function dieselThump() {
  const clatter = lowpass(400);
  const body = lowpass(180);
  const mix = [0.8, 1, 0.9, 1];
  return makeBuffer(4, (t) => {
    const k = Math.floor(t * 4);
    const d = t - k / 4;
    const amp = mix[k % 4];
    let s = (Math.sin(TAU * 52 * d) * Math.exp(-d / 0.06) + body(noise()) * Math.exp(-d / 0.04) * 2) * amp;
    s += clatter(noise()) * (0.15 + 0.5 * Math.exp(-d / 0.08)) * 0.3;
    s += Math.sin(TAU * 50 * t) * 0.1;
    return s * 0.6;
  });
}
