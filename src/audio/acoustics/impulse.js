// Building the echo (an "impulse response": the sound of one clap in this room) in code.
//   - a short gap (pre-delay) from the mean free path: big rooms answer later;
//   - early reflections: one short click per nearby strong surface (floor, a near wall),
//     delayed by the distance there and back, duller for soft or far surfaces;
//   - a tail of hiss split into low / mid / high, each dying away at its own RT60;
//   - outdoors: a far wall or treeline gives one distinct slap-back echo.
// Everything is generated a chunk per frame (generator functions) so no frame stutters.
import { ACOUSTICS } from '../../data/acoustics.js';

const IR = ACOUSTICS.ir;
const FS = IR.sampleRate;
const LEN = Math.ceil(IR.maxSeconds * FS);
const SOUND = 343; // m/s

let tables = null;            // band-split stereo noise: [lowL, midL, highL, lowR, midR, highR]
const work = [new Float32Array(LEN), new Float32Array(LEN)];
let out = null;               // the same at the audio context's rate

export const noiseReady = () => !!tables && tables.ready;

// Make the band-split noise once (a few frames' worth of work at start-up).
export function* buildNoise() {
  const t = [0, 1, 2, 3, 4, 5].map(() => new Float32Array(LEN));
  const aL = 1 - Math.exp((-2 * Math.PI * 350) / FS);   // low band below ~350 Hz
  const aH = 1 - Math.exp((-2 * Math.PI * 2500) / FS);  // high band above ~2.5 kHz
  for (let ch = 0; ch < 2; ch++) {
    const low = t[ch * 3], mid = t[ch * 3 + 1], high = t[ch * 3 + 2];
    let l1 = 0, l2 = 0, h1 = 0, h2 = 0;
    const sum = [0, 0, 0];
    for (let n = 0; n < LEN; n++) {
      const x = Math.random() * 2 - 1;
      l1 += aL * (x - l1); l2 += aL * (l1 - l2);
      h1 += aH * (x - h1); h2 += aH * (h1 - h2);
      low[n] = l2; mid[n] = h2 - l2; high[n] = x - h2;
      sum[0] += l2 * l2; sum[1] += mid[n] * mid[n]; sum[2] += high[n] * high[n];
      if (n % IR.chunk === 0) yield;
    }
    // Each band at the same loudness (unit RMS); the tail's colour is set by IR.bands.
    for (let b = 0; b < 3; b++) {
      const arr = t[ch * 3 + b], g = 1 / Math.sqrt(sum[b] / LEN || 1);
      for (let n = 0; n < LEN; n++) arr[n] *= g;
      yield;
    }
  }
  tables = t;
  tables.ready = true;
}

const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

// A short dull click: a one-pole smear, so soft surfaces sound duller than hard ones.
function tap(buf, at, gain, dull, len) {
  let g = gain * (1 - dull);
  for (let j = 0; j < 32 && at + j < len; j++) { buf[at + j] += g; g *= dull; }
}

// space: the snapshot from space.js. ctx: the AudioContext (its rate is what the convolver needs).
// Yields between chunks; returns the finished stereo AudioBuffer.
export function* synthIR(space, ctx) {
  // Copy what we need: space keeps changing while we build.
  const rt = [space.rt60[0], space.rt60[1], space.rt60[2]];
  const mfp = space.mfp, outdoor = space.outdoor;
  const R = space.refl;
  const refl = [];
  for (let k = 0; k < R.count; k++) refl.push({ d: R.d[k], gain: R.gain[k], bright: R.bright[k], floor: R.floor[k] });
  const slap = space.slap.on ? { d: space.slap.d, strength: space.slap.strength, bright: space.slap.bright } : null;

  const pre = clamp(mfp / SOUND, 0.003, 0.06);
  const tMax = Math.max(rt[0], rt[1], rt[2]);
  let len = Math.ceil((pre + tMax + 0.05) * FS);
  if (slap) len = Math.max(len, Math.ceil(((2 * slap.d) / SOUND + 0.2) * FS));
  len = clamp(len, 64, LEN);
  const [L, Rr] = work;
  L.fill(0, 0, len); Rr.fill(0, 0, len);

  // The tail.
  const s0 = Math.round(pre * FS);
  const ramp = Math.max(1, Math.round(clamp(0.005 + (0.5 * mfp) / SOUND, 0.005, 0.03) * FS)); // echo builds up, no hard start
  const k = rt.map((t) => Math.exp(-6.908 / (Math.max(0.05, t) * FS))); // amplitude falls 60 dB over RT60
  const e = [IR.bands[0], IR.bands[1], IR.bands[2]];
  const [lowL, midL, highL, lowR, midR, highR] = tables;
  let energy = 0;
  for (let n = s0; n < len; n++) {
    const r = n - s0;
    const f = r < ramp ? r / ramp : 1;
    const l = f * (e[0] * lowL[r] + e[1] * midL[r] + e[2] * highL[r]);
    const rr = f * (e[0] * lowR[r] + e[1] * midR[r] + e[2] * highR[r]);
    L[n] = l; Rr[n] = rr;
    energy += l * l + rr * rr;
    e[0] *= k[0]; e[1] *= k[1]; e[2] *= k[2];
    if (r % IR.chunk === IR.chunk - 1) yield;
  }

  // Scale the tail to its loudness: longer rings are louder (more energy stays in the room), outdoors quiet.
  const level = IR.tailLevel * clamp(Math.sqrt(rt[1] / 2), 0, 1.3) * (1 + (IR.outdoorTailLevel - 1) * outdoor);
  const g = energy > 0 ? level / Math.sqrt(energy / 2) : 0;
  const fadeN = Math.min(len, Math.round(0.05 * FS));
  for (let n = s0; n < len; n++) {
    const f = n > len - fadeN ? (len - n) / fadeN : 1;
    L[n] *= g * f; Rr[n] *= g * f;
  }
  yield;

  // Early reflections: the sound goes to the surface and back (the source is assumed near you).
  // Not panned to a side (you turn your head faster than we rebuild), only spread a little L/R.
  refl.forEach((r, i) => {
    const at = Math.round(((2 * r.d) / SOUND) * FS);
    if (at < 0.003 * FS || at >= len) return;
    const gain = IR.earlyGain * r.gain / (1 + r.d / 3) * (r.floor ? IR.floorTap : 1);
    const dull = clamp(0.15 + 0.6 * (1 - r.bright) + r.d / 200, 0, 0.9);
    const p = ((i * 0.618) % 1) * 1.4 - 0.7;
    tap(L, at, gain * Math.sqrt(0.5 * (1 + p)), dull, len);
    tap(Rr, at + (i % 3) * 4, gain * Math.sqrt(0.5 * (1 - p)), dull, len);
  });

  // Slap-back: one clear echo from far away, then a few smeared bits of it.
  if (slap) {
    const at = Math.round(((2 * slap.d) / SOUND) * FS);
    const gain = IR.slapGain * Math.sqrt(clamp(slap.strength, 0, 1));
    const dull = clamp(0.5 + 0.3 * (1 - slap.bright) + slap.d / 400, 0, 0.93);
    tap(L, at, gain, dull, len);
    tap(Rr, at + 7, gain * 0.85, dull, len);
    [0.5, 0.35, 0.25, 0.15].forEach((s, j) => {
      const off = Math.round((0.006 + j * 0.006) * FS);
      tap(j % 2 ? Rr : L, at + off, gain * s, dull, len);
    });
  }
  yield;

  // To the audio context's rate (a ConvolverNode only takes buffers at that rate). The ratio
  // keeps the same loudness: more samples per second, each one smaller.
  const rate = ctx.sampleRate;
  const step = FS / rate;
  const outLen = Math.max(1, Math.floor((len - 1) / step));
  if (!out || out[0].length < outLen) out = [new Float32Array(outLen), new Float32Array(outLen)];
  const scale = step;
  for (let i = 0; i < outLen; i++) {
    const x = i * step, n = Math.floor(x), f = x - n;
    out[0][i] = (L[n] + (L[n + 1] - L[n]) * f) * scale;
    out[1][i] = (Rr[n] + (Rr[n + 1] - Rr[n]) * f) * scale;
    if (i % (IR.chunk * 2) === IR.chunk * 2 - 1) yield;
  }
  const buffer = ctx.createBuffer(2, outLen, rate);
  buffer.copyToChannel(out[0].subarray(0, outLen), 0);
  buffer.copyToChannel(out[1].subarray(0, outLen), 1);
  return buffer;
}
