// What the guards' hut sounds like from outside and in: the koza crackling, a radio
// playing a far-off station, and — while the two of them are drinking — the TV talking
// to nobody and glasses clinking. All generated in code, all in 3D from the hut's things.
//
// Call update(dt, mood) every frame while in the depot, stop() when leaving.
// mood: { someone: anyone sitting inside, vodka: the two of them drinking }
import { attachSound, playBuffer, makeBuffer, noise, env, isAudioReady } from '../../audio/audio.js';
import { RAID_SOUNDS } from '../../data/raidSounds.js';

const S = RAID_SOUNDS.hut;
const TAU = Math.PI * 2;
const between = ([a, b]) => a + Math.random() * (b - a);

// A slow, sad little tune on a reedy "accordion", wobbling like shortwave, over static.
// Made-up notes (A minor-ish), so it's nobody's real song.
function radioBuffer() {
  const tune = [220, 261.6, 246.9, 220, 196, 220, 164.8, 174.6, 196, 220, 246.9, 220];
  const each = 0.75, len = tune.length * each;
  let ph = 0, ph2 = 0, lp = 0, pop = 0;
  return makeBuffer(len, (t) => {
    const k = Math.min(tune.length - 1, Math.floor(t / each));
    const tn = t - k * each;
    const wob = 1 + 0.008 * Math.sin(TAU * 4.8 * t) + 0.004 * Math.sin(TAU * 0.3 * t);
    ph += (TAU * tune[k] * wob) / 22050;
    ph2 += (TAU * tune[k] * 1.5 * wob) / 22050;   // a fifth above, like the second reed
    const reed = Math.sign(Math.sin(ph)) * 0.25 + Math.sin(ph) * 0.5 + Math.sin(ph2) * 0.15;
    const note = reed * (env(tn, 0.06, 0.9) * 0.6 + 0.15);
    lp += 0.2 * (noise() - lp);
    if (Math.random() < 0.0004) pop = 0.5 * (Math.random() < 0.5 ? 1 : -1);
    pop *= 0.9;
    const fade = 0.7 + 0.3 * Math.sin(TAU * 0.4 * t);   // the signal drifts in and out
    return (note * 0.32 * fade + lp * 0.18 + pop) * Math.min(1, t / 0.05, (len - t) / 0.05);
  });
}

// Wood burning in a small iron stove: low roar with dry snaps.
function stoveBuffer() {
  let lp = 0, snap = 0;
  return makeBuffer(4, (t) => {
    lp += 0.04 * (noise() - lp);
    if (Math.random() < 0.0012) snap = 0.7 * Math.random();
    snap *= 0.93;
    return (lp * 0.9 + snap * noise()) * Math.min(1, t / 0.05, (4 - t) / 0.05);
  });
}

// The TV from across the room: a murmuring voice through a cheap speaker, never words.
function tvBuffer() {
  const len = 5;
  let ph = 0, lp = 0, bp = 0;
  return makeBuffer(len, (t) => {
    const syl = Math.max(0, Math.sin(TAU * 3.1 * t) * Math.sin(TAU * 0.7 * t + 1));
    ph += (TAU * (110 + 25 * Math.sin(TAU * 0.5 * t))) / 22050;
    const buzz = ((ph / TAU) % 1) * 2 - 1;
    lp += 0.1 * (buzz - lp);
    bp += 0.3 * (noise() - bp);
    return (lp * syl * 0.8 + bp * 0.06) * Math.min(1, t / 0.05, (len - t) / 0.05);
  });
}

// Two thick glasses meeting.
function clinkBuffer() {
  return makeBuffer(0.5, (t) => (Math.sin(TAU * 2350 * t) + 0.6 * Math.sin(TAU * 3720 * t)) * env(t, 0.002, 0.08) * 0.5);
}

export function createHutSounds(hut, scene) {
  let s = null, b = null;
  let radioOn = false, tvOn = false, stoveOn = false;
  let clinkTimer = between(S.clinkEvery);

  function init() {
    if (s) return true;
    if (!isAudioReady()) return false;
    const at = (obj) => attachSound(obj, scene, { refDistance: S.refDistance });
    s = { radio: at(hut.radio), stove: at(hut.stove), tv: at(hut.tv), clink: at(hut.radio) };
    b = { radio: radioBuffer(), stove: stoveBuffer(), tv: tvBuffer(), clink: clinkBuffer() };
    return true;
  }
  const stopSrc = (src) => { if (src?.isPlaying) src.stop(); };

  function update(dt, { someone = false, vodka = false } = {}) {
    if (!init()) return;
    // The stove is always lit (somebody comes back to it every night); the radio plays
    // whenever someone is in; the TV only goes on for a drinking session.
    if (!stoveOn) { playBuffer(s.stove, b.stove, { loop: true, volume: S.stoveVolume }); stoveOn = true; }
    if (someone && !radioOn) { playBuffer(s.radio, b.radio, { loop: true, volume: S.radioVolume }); radioOn = true; }
    if (!someone && radioOn) { stopSrc(s.radio); radioOn = false; }
    if (vodka && !tvOn) { playBuffer(s.tv, b.tv, { loop: true, volume: S.tvVolume }); tvOn = true; }
    if (!vodka && tvOn) { stopSrc(s.tv); tvOn = false; }
    if (vodka) {
      clinkTimer -= dt;
      if (clinkTimer <= 0) { playBuffer(s.clink, b.clink, { volume: S.clinkVolume, rate: 0.95 + Math.random() * 0.1 }); clinkTimer = between(S.clinkEvery); }
    }
  }

  function stop() {
    if (!s) return;
    for (const src of Object.values(s)) stopSrc(src);
    radioOn = tvOn = stoveOn = false;
  }

  return { update, stop };
}
