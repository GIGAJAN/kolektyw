// From one sweep of feeler rays to a description of the room you're in: how closed-in it is,
// how big, how much each band is soaked up, and how long it rings (RT60: the seconds it
// takes an echo to die away by 60 dB, from the Eyring formula). Values are blended over
// time, so walking through a doorway is a smooth change, not a jump.
import { ACOUSTICS } from '../../data/acoustics.js';
import { MAT_ABS, MAT_NAMES, OPEN } from './materials.js';

const S = ACOUSTICS.space, P = ACOUSTICS.probe;
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const fin = (v, fallback) => (Number.isFinite(v) ? v : fallback);

export function createSpace() {
  const K = S.reflectors;
  const space = {
    enclosure: 0,          // 0 = open field .. 1 = closed room (open sky above counts most)
    outdoor: 1,            // 0 indoors .. 1 outdoors
    volume: 0, area: 0,    // m³, m²
    mfp: 0,                // mean free path (m): how far sound travels between bounces
    absorb: new Float32Array(3),
    rt60: new Float32Array(3), // seconds, low / mid / high
    // The nearest strong surfaces (early reflections), from the latest sweep.
    refl: { count: 0, d: new Float32Array(K), gain: new Float32Array(K), bright: new Float32Array(K), floor: new Uint8Array(K) },
    slap: { on: false, d: 0, strength: 0, bright: 0, miss: 0 }, // a far wall outdoors: a distinct echo
    matArea: new Float32Array(MAT_NAMES.length), // share of each material (debug readout)
    measured: 0,           // sweeps analysed since entering the place
  };
  const raw = { absorb: new Float32Array(3), rt60: new Float32Array(3) };
  const used = new Uint8Array(P.rays);

  // place: sceneAcoustics() of the current scene (outdoor hint).
  space.update = (probe, place) => {
    const n = probe.n, d = probe.dist, dirs = probe.dirs;
    let wSum = 0, wHit = 0, hits = 0, rSum = 0;
    for (let i = 0; i < n; i++) {
      const w = 1 + P.upWeight * Math.max(0, dirs[i * 3 + 1]);
      wSum += w;
      if (d[i] >= 0) { wHit += w; hits++; rSum += d[i]; }
    }
    const enclosure = wSum > 0 ? wHit / wSum : 0;
    // Open rays: a hole the size of the room's typical distance, soaking up everything.
    const rOpen = Math.max(1, hits ? rSum / hits : P.maxDistance);
    const omega = (4 * Math.PI) / n;
    let V = 0, A = 0;
    const ab = raw.absorb; ab[0] = ab[1] = ab[2] = 0;
    space.matArea.fill(0);
    for (let i = 0; i < n; i++) {
      let r, si, m;
      if (d[i] >= 0) { r = Math.max(0.3, d[i]); si = (omega * r * r) / Math.max(0.3, probe.cos[i]); m = probe.mat[i]; }
      else { r = rOpen; si = omega * r * r; m = OPEN; }
      V += (omega * r * r * r) / 3;
      A += si;
      for (let b = 0; b < 3; b++) ab[b] += si * MAT_ABS[m * 3 + b];
      space.matArea[m] += si;
    }
    if (A > 0) { for (let b = 0; b < 3; b++) ab[b] /= A; for (let m = 0; m < space.matArea.length; m++) space.matArea[m] /= A; }
    const mfp = A > 0 ? (4 * V) / A : 0;

    let outdoor = clamp((S.outdoorBelow + 0.15 - enclosure) / 0.3, 0, 1);
    if (place.outdoor === false) outdoor = 0;                 // a cellar: a ray out through a gap isn't sky
    else if (place.outdoor === true) outdoor = clamp(outdoor + 0.25, 0, 1);

    // Eyring: RT60 = 0.161·V / (−S·ln(1−α) + 4·m·V), with a little clutter in every room.
    for (let b = 0; b < 3; b++) {
      const a = clamp(S.clutter + (1 - S.clutter) * ab[b], 0.01, 0.98);
      let t = (0.161 * V) / (-A * Math.log(1 - a) + 4 * S.air[b] * V);
      t = fin(t, S.rt60Min);
      t = Math.min(t, t + (S.outdoorTail - t) * outdoor); // outdoors: short
      raw.rt60[b] = clamp(t, S.rt60Min, S.rt60Max);
    }

    // Blend into the running values (the first sweep in a place counts fully).
    const k = space.measured === 0 ? 1 : 1 - Math.exp(-P.sweepSeconds / S.smoothing);
    const mix = (a, b) => a + (fin(b, a) - a) * k;
    space.enclosure = mix(space.enclosure, enclosure);
    space.outdoor = mix(space.outdoor, outdoor);
    space.volume = Math.exp(mix(Math.log(space.volume || 1), Math.log(Math.max(1, V))));
    space.area = Math.exp(mix(Math.log(space.area || 1), Math.log(Math.max(1, A))));
    space.mfp = mix(space.mfp, mfp);
    for (let b = 0; b < 3; b++) {
      space.absorb[b] = mix(space.absorb[b], ab[b]);
      space.rt60[b] = mix(space.rt60[b], raw.rt60[b]);
    }
    space.measured++;

    pickReflectors(space, probe, used);
    pickSlap(space, probe);
  };
  // A new place: forget the old room, the first sweep counts fully.
  space.reset = () => { space.measured = 0; space.refl.count = 0; space.slap.on = false; space.slap.miss = 0; };
  return space;
}

// Brightness of a surface's bounce: hard tiles stay bright, fabric and soil go dull.
const brightness = (m) => clamp((1 - MAT_ABS[m * 3 + 2]) / Math.max(0.05, 1 - MAT_ABS[m * 3]), 0, 1);

// The strongest nearby surfaces, not two from the same direction.
function pickReflectors(space, probe, used) {
  const R = space.refl, n = probe.n, dirs = probe.dirs;
  used.fill(0);
  R.count = 0;
  while (R.count < R.d.length) {
    let best = -1, score = 0;
    for (let i = 0; i < n; i++) {
      if (used[i] || probe.dist[i] < 0) continue;
      const m = probe.mat[i];
      const s = (Math.sqrt(1 - MAT_ABS[m * 3 + 1]) * Math.sqrt(probe.cos[i])) / Math.max(0.5, probe.dist[i]);
      if (s > score) { score = s; best = i; }
    }
    if (best < 0) break;
    used[best] = 1;
    // Block rays close in direction to this one.
    for (let i = 0; i < n; i++) {
      const dot = dirs[i * 3] * dirs[best * 3] + dirs[i * 3 + 1] * dirs[best * 3 + 1] + dirs[i * 3 + 2] * dirs[best * 3 + 2];
      if (dot > 0.85) used[i] = 1;
    }
    const m = probe.mat[best], k = R.count++;
    R.d[k] = probe.dist[best];
    R.gain[k] = Math.sqrt(1 - MAT_ABS[m * 3 + 1]) * Math.sqrt(probe.cos[best]);
    R.bright[k] = brightness(m);
    R.floor[k] = dirs[best * 3 + 1] < -0.7 ? 1 : 0;
  }
}

// Outdoors: one far, big, hard surface (a building, a treeline) gives a distinct slap-back.
// Held for a few sweeps, so a wall caught by only some rays doesn't flicker on and off.
function pickSlap(space, probe) {
  const sl = space.slap;
  let best = -1, score = 0;
  if (space.outdoor > 0.3) {
    for (let i = 0; i < probe.n; i++) {
      const d = probe.dist[i];
      if (d < S.slapMinDistance) continue;
      const m = probe.mat[i];
      const s = (1 - MAT_ABS[m * 3 + 1]) * Math.sqrt(probe.cos[i]) * (S.slapMinDistance / d);
      if (s > score) { score = s; best = i; }
    }
  }
  if (best >= 0 && score > 0.2) {
    const d = probe.dist[best];
    if (sl.on && Math.abs(d - sl.d) < sl.d * 0.2) sl.d += (d - sl.d) * 0.3; // the same wall: settle on it
    else { sl.d = d; }
    sl.strength = score;
    sl.bright = brightness(probe.mat[best]);
    sl.on = true;
    sl.miss = 0;
  } else if (sl.on && ++sl.miss > 3) sl.on = false;
  if (space.outdoor <= 0.3) sl.on = false;
}
