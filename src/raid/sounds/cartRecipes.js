// The scrap cart's rattle (#360), procedural like every raid sound. Two 1.6 s loops:
// 'roll' = hard wheels on concrete (a low rumble that pulses with the wheel turning, a gritty scrape);
// 'clatter' = loose sheet metal and scrap clinking on the bed. The clatter is played louder the more you carry.
import { noise } from '../../audio/audio.js';
import { TAU, rand, lowpass, highpass, tink, loopBuffer } from './raidSounds.js';

const LOOP = 1.6;

export function cartRoll() {
  const rumble = lowpass(380);
  const grit = highpass(1800);
  return loopBuffer(LOOP, (t) => {
    const turn = 0.65 + 0.35 * Math.sin(TAU * 5 * t); // 8 wheel turns per loop, whole number so it joins up
    return (rumble(noise()) * 2.2 * turn + grit(noise()) * 0.1 * turn + Math.sin(TAU * 62 * t) * 0.08) * 0.55;
  });
}

export function cartClatter() {
  const hits = Array.from({ length: 11 }, () => ({ at: rand(0, LOOP - 0.15), f: [rand(420, 900), rand(1200, 2300), rand(2800, 4200)], gain: rand(0.35, 1) }));
  const dull = lowpass(1500);
  return loopBuffer(LOOP, (t) => {
    let s = 0;
    for (const h of hits) { const d = t - h.at; if (d > 0 && d < 0.16) s += (tink(d, h.f, 0.04) * 0.5 + dull(noise()) * Math.exp(-d / 0.01) * 0.3) * h.gain; }
    return s * 0.7;
  });
}
