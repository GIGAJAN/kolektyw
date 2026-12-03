// Recipes for the depot's night sounds (#189): a freight train's rumble and wheel clacks,
// couplings banging, the hum of the overhead wire. Played by trains.js and ambience.js.
import { makeBuffer, noise } from '../../audio/audio.js';
import { TAU, rand, lowpass, highpass, tink, loopBuffer } from './raidSounds.js';

// A diesel loco and wagons rolling: a deep engine pulse, a growl and wheel rumble.
// 3 s loop; the pulses repeat a whole number of times so it joins up.
export function trainRumble() {
  const growl = lowpass(170);
  const wheels = lowpass(900);
  return loopBuffer(3, (t) => {
    let s = growl(noise()) * 2.4;
    s += Math.sin(TAU * 26 * t) * 0.25 + Math.sin(TAU * 52 * t) * 0.15;
    s += wheels(noise()) * 0.5 * (0.7 + 0.3 * Math.sin(TAU * 8 * t));
    return s * 0.6;
  });
}

// Wheels over rail joints: a calm, heavy "ta-dam ... ta-dam". The two axles of a bogie hit a
// joint a moment apart (the "ta-dam"), then comes a long gap to the next wagon's bogie. The loop
// is one wagon long, so it holds a single pair of hits and loops every ~2 s at a slow freight's
// speed. It was made for `speed` m/s; trains.js changes the playback rate to follow the real
// speed (CLACK_SPEED), but only a little, so it never turns frantic.
export const CLACK_SPEED = { slow: 8.5, fast: 15 }; // m/s (about 30 and 54 km/h)
const WAGON = 17;  // metres of train per bogie pair passing (wagon plus coupling)
const AXLES = 1.85; // metres between the two axles of a bogie
function clackLoop(speed) {
  const period = WAGON / speed;
  const gap = AXLES / speed;
  const hits = [0, gap].map((at, i) => ({ at: at + 0.02, amp: [1, 0.75][i] * rand(0.9, 1), f: [rand(430, 500), 1150] }));
  const edge = highpass(1200);
  const far = lowpass(2400);
  return makeBuffer(period, (t) => {
    let s = 0;
    for (const h of hits) {
      const d = t - h.at;
      if (d < 0 || d > 0.4) continue;
      s += (edge(noise()) * Math.exp(-d / 0.007) * 0.7 + tink(d, h.f, 0.06) * 0.9 + Math.sin(TAU * 70 * d) * Math.exp(-d / 0.08) * 0.8) * h.amp;
    }
    return far(s) * 0.8;
  });
}
export const trainClack = () => clackLoop(CLACK_SPEED.slow);
export const trainClackFast = () => clackLoop(CLACK_SPEED.fast);

// A shunted wagon hits the string of wagons: one heavy bang, then a run of clanks down the
// couplings that thin out and quieten as the shock travels away.
export function couplingBang() {
  const thud = lowpass(500);
  const far = lowpass(2600);
  const hits = [{ at: 0, amp: 1, f: [190, 520, 1250, 2300], heavy: true }];
  let at = 0.35;
  let gap = 0.26;
  for (let i = 0; i < 7; i++) {
    hits.push({ at, amp: 0.7 * 0.8 ** i, f: [rand(260, 420), rand(700, 1000), rand(1500, 2100)] });
    at += gap;
    gap *= 0.82;
  }
  return makeBuffer(3.2, (t) => {
    let s = 0;
    for (const h of hits) {
      const d = t - h.at;
      if (d < 0) continue;
      s += tink(d, h.f, h.heavy ? 0.22 : 0.12) * h.amp * 1.6;
      if (d < 0.1) s += thud(noise()) * Math.exp(-d / 0.02) * h.amp * (h.heavy ? 1.5 : 0.8);
    }
    return far(s) * 0.7;
  });
}

// The overhead wire: a low mains hum with its harmonics, slowly beating, and a faint
// sizzle. 4 s loop of whole cycles, so it joins up.
export function wireHum() {
  const sizzle = lowpass(3000);
  return makeBuffer(4, (t) => {
    let s = Math.sin(TAU * 100 * t) * 0.5 + Math.sin(TAU * 100.5 * t) * 0.3 + Math.sin(TAU * 200 * t) * 0.25
      + Math.sin(TAU * 300 * t) * 0.12 + Math.sin(TAU * 50 * t) * 0.15;
    s += sizzle(noise()) * 0.05;
    return s * 0.5;
  });
}
