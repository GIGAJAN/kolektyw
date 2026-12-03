// The score: a small generative music engine. Everything is synthesised in code (no audio files).
//
// How it works:
//   - one "music bus" (its own volume, MUSIC.volume) feeds the game's master knob, so M mutes
//     it too, and N mutes only the music;
//   - each mood (cellar, raid, courtyard, ending) has its own gain; changing mood crossfades;
//   - long drones are short seamless loops built once with makeBuffer(); melodies are single
//     note buffers pitched with playbackRate and scheduled a little ahead by a slow timer;
//   - the raid has a hidden "danger" layer (heartbeat + rising hum) that swells with tension.
//
// Public API:
//   setMusicMood('cellar' | 'raid' | 'courtyard' | 'ending')   (views.js does it on entering a place)
//   setTension(0..1)   manual danger level for the raid; usually fed by events instead:
//     'raid:guard'   { id, state }   a guard changed state (guardAI.js)
//     'raid:tension' { source, level } any danger with a 0..1 level (residents meter)
//     'raid:noise'   (existing)      cable cut / fuse box: a short scare
import { audioContext, audioOutput, makeBuffer } from './audio.js';
import { MUSIC } from '../data/music.js';
import { ENDING } from '../data/courtyard.js';

const TAU = Math.PI * 2;
const rnd = ([a, b]) => a + Math.random() * (b - a);
const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];
// Snap a frequency so a whole number of cycles fits the loop: the loop has no click.
const snap = (f, len) => Math.max(1, Math.round(f * len)) / len;
const hz = (semisFromA3) => 220 * Math.pow(2, semisFromA3 / 12);

// ---------- sound building ----------
// A sustained, slightly detuned chord of rich tones. voices: [{ f, a, beat }] (beat = detune in Hz).
// trem / breath: whole cycles per loop of wobble / slow swelling.
function droneBuffer(len, voices, { harm = [1, 0.5, 0.3], trem = 0, tremDepth = 0, breath = 0, breathDepth = 0 } = {}) {
  return makeBuffer(len, (t) => {
    let s = 0;
    for (const v of voices) {
      for (let h = 0; h < harm.length; h++) {
        const f = snap(v.f * (h + 1), len);
        s += v.a * harm[h] * (Math.sin(TAU * f * t) + Math.sin(TAU * (f + snap((v.beat ?? 0.5) * (h + 1), len)) * t)) * 0.5;
      }
    }
    const w = 1 - tremDepth + tremDepth * Math.sin(TAU * trem * t / len);
    const b = 1 - breathDepth + breathDepth * (0.5 + 0.5 * Math.sin(TAU * breath * t / len));
    return s * w * b * 0.35;
  });
}

const cache = {};
const once = (key, make) => (cache[key] ??= make());

// One accordion-ish reed note at A3 (220 Hz); other pitches come from playbackRate. Two detuned
// voices and a wobble, a slow attack.
const reedNote = () => once('reed', () => makeBuffer(3.4, (t) => {
  const e = (1 - Math.exp(-t / 0.07)) * Math.exp(-t / 1.4) * Math.min(1, (3.4 - t) / 0.4);
  const ph = TAU * 220 * t + 0.5 * Math.sin(TAU * 4.6 * t) * Math.min(1, t * 2);
  let s = 0;
  for (let h = 1; h <= 5; h++) s += (Math.sin(h * ph) + Math.sin(h * ph * 1.0045)) / (h * 0.9);
  return s * e * 0.2;
}));
// A soft bell / glass note at A3, for the cold, hopeful moods.
const bellNote = () => once('bell', () => makeBuffer(3, (t) => {
  const e = (1 - Math.exp(-t / 0.012)) * Math.exp(-t / 0.9) * Math.min(1, (3 - t) / 0.3);
  const ph = TAU * 220 * t;
  return (Math.sin(ph) + 0.4 * Math.sin(2.01 * ph) + 0.18 * Math.sin(3.02 * ph)) * e * 0.35;
}));
// A far-off radio between stations: static, a warbly little tone, flutter.
const radioBuf = () => once('radio', () => {
  let lp = 0;
  return makeBuffer(3, (t) => {
    lp += (Math.random() * 2 - 1 - lp) * 0.3;
    const e = Math.sin(Math.PI * t / 3);
    const flutter = 0.6 + 0.4 * Math.sin(TAU * 7 * t) * Math.sin(TAU * 1.3 * t);
    const tone = Math.sin(TAU * (520 + 90 * Math.floor(t * 1.7 % 3)) * t + 4 * Math.sin(TAU * 6 * t));
    return (lp * 0.5 + tone * 0.35 * flutter) * e * e;
  });
});
// Heartbeat: lub-dub every 0.8 s for 4 s (5 beats). Played faster when the danger is higher.
const heartBuf = () => once('heart', () => makeBuffer(4, (t) => {
  const tl = t % 0.8;
  const thump = (at, a) => (tl > at ? Math.exp(-(tl - at) / 0.07) * Math.sin(TAU * 52 * (tl - at)) * a * Math.min(1, (tl - at) / 0.006) : 0);
  return (thump(0, 1) + thump(0.27, 0.65)) * 0.9;
}));

// ---------- the moods ----------
// Each mood: start(ctx, out) builds its sound and returns { stop(), tick(now, ctx) }.
// tick() runs every ~0.4 s and schedules notes slightly ahead of now.
const LOOKAHEAD = 1.5;
function makeKit(ctx, out) {
  const sources = [];
  return {
    sources,
    // a looping buffer
    loop(buf, { gain = 1, rate = 1 } = {}) {
      const s = ctx.createBufferSource();
      s.buffer = buf; s.loop = true; s.playbackRate.value = rate;
      const g = ctx.createGain(); g.gain.value = gain;
      s.connect(g).connect(out); s.start();
      sources.push(s);
      return { s, g };
    },
    // a one-shot pitched note at time `when`
    note(buf, when, { semi = 0, gain = 1, cents = 0, dest = out } = {}) {
      const s = ctx.createBufferSource();
      s.buffer = buf; s.playbackRate.value = Math.pow(2, semi / 12); s.detune.value = cents;
      const g = ctx.createGain(); g.gain.value = gain;
      s.connect(g).connect(dest); s.start(when);
      return s;
    },
    stop() { for (const s of sources) { try { s.stop(); } catch { /* already stopped */ } } sources.length = 0; },
  };
}

// Freygish-like scale (the klezmer / Eastern sound) from D: semitones above A3 (D4 = 5).
const FREYGISH = [0, 1, 4, 5, 7, 8, 10, 12];
const D4 = 5;

const MOODS = {
  // Warm and slow: a wobbly harmonium drone on D + A, a sparse melody, an occasional radio.
  cellar(ctx, out) {
    const kit = makeKit(ctx, out);
    const C = MUSIC.cellar;
    const drone = droneBuffer(8, [{ f: hz(-7 - 12), a: 1, beat: 0.5 }, { f: hz(0 - 12), a: 0.6, beat: 0.75 }, { f: hz(5 - 12), a: 0.25, beat: 0.4 }],
      { harm: [1, 0.55, 0.35, 0.2], trem: 36, tremDepth: 0.18, breath: 1, breathDepth: 0.25 });
    kit.loop(drone, { gain: 0.8 });
    let nextPhrase = 0, nextRadio = 0;
    return {
      stop: kit.stop,
      tick(now) {
        if (!nextPhrase) { nextPhrase = now + 3; nextRadio = now + rnd(C.radioEvery) * 0.5; }
        if (now + LOOKAHEAD >= nextPhrase) {
          let idx = pick([0, 2, 4]), t = Math.max(now, nextPhrase);
          const len = 3 + Math.floor(Math.random() * 4);
          for (let i = 0; i < len; i++) {
            idx = Math.max(0, Math.min(FREYGISH.length - 1, idx + pick([-2, -1, -1, 1, 1, 2])));
            kit.note(reedNote(), t, { semi: D4 + FREYGISH[idx], gain: 0.55, cents: (Math.random() - 0.5) * 24 });
            t += rnd(C.noteSeconds) * (i === len - 2 ? 1.5 : 1);
          }
          nextPhrase = t + rnd(C.gapSeconds);
        }
        if (now >= nextRadio) { // a radio tuned between stations, far away, thin
          const f = ctx.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 1400; f.Q.value = 0.7;
          f.connect(out);
          kit.note(radioBuf(), now + 0.2, { gain: C.radioVolume, dest: f, semi: pick([-2, 0, 1]) });
          nextRadio = now + rnd(C.radioEvery);
        }
      },
    };
  },

  // Almost nothing: a low pad that breathes. Plus the danger layer, silent until tension rises.
  raid(ctx, out) {
    const kit = makeKit(ctx, out);
    kit.loop(droneBuffer(8, [{ f: hz(-7 - 24), a: 1, beat: 0.25 }, { f: hz(-2 - 24), a: 0.5, beat: 0.375 }], { harm: [1, 0.4, 0.25], breath: 1, breathDepth: 0.55 }), { gain: 0.9 });
    // A second, longer loop so the two never line up: the pad keeps changing slowly.
    kit.loop(droneBuffer(11, [{ f: hz(-7 - 12), a: 0.5, beat: 0.36 }, { f: hz(-3 - 12), a: 0.3, beat: 0.45 }], { harm: [1, 0.3], breath: 2, breathDepth: 0.8 }), { gain: 0.35 });
    // Danger layer: heartbeat + a dissonant rising hum.
    const T = MUSIC.tension;
    const heart = kit.loop(heartBuf(), { gain: 0, rate: T.heartRate[0] });
    const hum = kit.loop(droneBuffer(6, [{ f: hz(-7 - 12), a: 1, beat: 0.5 }, { f: hz(-1 - 12), a: 0.8, beat: 0.33 }], { harm: [1, 0.7, 0.5, 0.35], breath: 3, breathDepth: 0.3 }), { gain: 0, rate: 1 });
    return {
      stop: kit.stop,
      tick() {},
      tension(level, tc) {
        const t = ctx.currentTime;
        heart.g.gain.setTargetAtTime(level * T.maxGain, t, tc);
        hum.g.gain.setTargetAtTime(level * level * T.maxGain * 0.9, t, tc);
        heart.s.playbackRate.setTargetAtTime(T.heartRate[0] + (T.heartRate[1] - T.heartRate[0]) * level, t, tc);
        hum.s.playbackRate.setTargetAtTime(1 + level * 0.12, t, tc);
      },
    };
  },

  // Open, cold, a little hopeful: airy fifths and now and then the elevator theme, far away.
  courtyard(ctx, out) {
    const kit = makeKit(ctx, out);
    kit.loop(droneBuffer(10, [{ f: hz(-7), a: 0.7, beat: 0.3 }, { f: hz(0), a: 0.6, beat: 0.5 }, { f: hz(9), a: 0.25, beat: 0.4 }], { harm: [1, 0.25, 0.1], trem: 4, tremDepth: 0.15, breath: 1, breathDepth: 0.3 }), { gain: 0.7 });
    setTimeout(chordsBuf, 2500); // pre-build the ending's chords while it is calm
    let next = 0;
    return {
      stop: kit.stop,
      tick(now) {
        if (!next) next = now + 6;
        if (now + LOOKAHEAD < next) return;
        let t = Math.max(now, next);
        for (const semi of ELEVATOR_THEME) { // the theme, then a quiet echo
          kit.note(bellNote(), t, { semi, gain: 0.5 });
          kit.note(bellNote(), t + 0.55, { semi, gain: 0.18 });
          t += 0.9;
        }
        next = t + rnd(MUSIC.courtyard.themeEvery);
      },
    };
  },

  // The launch: the elevator theme climbs while a pad rises an octave; then a bittersweet resolution.
  ending(ctx, out) {
    const kit = makeKit(ctx, out);
    const E = MUSIC.ending, t0 = ctx.currentTime, ride = ENDING.rideSeconds;
    // rising pad
    const rise = kit.loop(droneBuffer(6, [{ f: hz(-7 - 12), a: 1, beat: 0.5 }, { f: hz(0 - 12), a: 0.7, beat: 0.33 }, { f: hz(5 - 12), a: 0.4, beat: 0.5 }], { harm: [1, 0.5, 0.35, 0.2], trem: 24, tremDepth: 0.2 }), { gain: 0, rate: 1 });
    rise.s.playbackRate.setValueAtTime(1, t0);
    rise.s.playbackRate.linearRampToValueAtTime(2, t0 + ride);
    rise.g.gain.setValueAtTime(0, t0);
    rise.g.gain.linearRampToValueAtTime(1, t0 + ride * 0.8);
    rise.g.gain.setTargetAtTime(0, t0 + ride, 1.5);
    // gentle resolution under the credits
    const rest = kit.loop(chordsBuf(), { gain: 0 });
    rest.g.gain.setValueAtTime(0, t0);
    rest.g.gain.setTargetAtTime(1, t0 + ride - 2, E.resolveFade / 3);
    let nextMotif = t0 + 1.5, step = 0, nextRest = 0;
    return {
      stop: kit.stop,
      tick(now) {
        if (now + LOOKAHEAD < (nextRest || nextMotif)) return;
        if (nextMotif < t0 + ride - 3) { // the theme again and again, a step higher each time
          let t = Math.max(now, nextMotif);
          const up = Math.min(7, step * 1.5);
          for (const semi of ELEVATOR_THEME) { kit.note(bellNote(), t, { semi: semi + up, gain: 0.35 + 0.05 * step }); t += 0.7; }
          step++;
          nextMotif = t + 1.6;
        } else { // after the ride: a few slow notes of the theme, with silences
          if (!nextRest) nextRest = Math.max(now, t0 + ride - 1);
          const semi = pick(ELEVATOR_THEME.concat([14 + 2, 12]));
          kit.note(bellNote(), Math.max(now, nextRest), { semi: semi - 12 * (Math.random() < 0.5 ? 1 : 0), gain: 0.4 });
          nextRest += rnd(E.restEvery);
        }
      },
    };
  },
};

// The elevator theme: a rising D major figure D4 A4 D5 E5 F#5 (semitones above A3).
const ELEVATOR_THEME = [5, 12, 17, 19, 21];

// Bittersweet: Gm - Bb - A - D(major), each chord crossfading with the next, 12 s seamless loop.
function chordsBuf() {
  return once('chords', () => {
    const len = 12, chords = [[-14, -7, 1], [-11, -4, 2], [-12, -5, 4], [-7, -3, 0]];
    // semitones from A3: Gm (G2 D3 Bb3), Bb (Bb2 F3 D4), A with a bright C#4, then D major (D3 F#3 A3)
    return makeBuffer(len, (t) => {
      let s = 0;
      for (let c = 0; c < chords.length; c++) {
        let d = Math.abs(t - c * 3); d = Math.min(d, len - d); // circular distance to this chord's centre
        if (d >= 3.5) continue;
        const w = Math.cos(Math.PI * d / 7) ** 2;
        for (const semi of chords[c]) {
          const f = snap(hz(semi), len);
          s += w * (Math.sin(TAU * f * t) + 0.4 * Math.sin(TAU * 2 * f * t) + Math.sin(TAU * (f + 0.25) * t) * 0.5);
        }
      }
      return s * 0.12;
    });
  });
}

// ---------- the engine ----------
let ctx = null, bus = null;
let wanted = null;            // the mood we should be in
const live = new Map();       // name -> { g, mood, dying }
let timer = null;
let musicOn = true;
let musicLevel = MUSIC.volume; // changed by the settings screen (setMusicVolume)
let manualTension = 0, bump = 0, bumpAt = 0;
const guardLevels = new Map(); // guard -> 0..1
const sourceLevels = new Map(); // 'residents' -> 0..1

try { if (localStorage.getItem(MUSIC.storageKey) === 'off') musicOn = false; } catch { /* no storage: fine */ }

function ensureGraph() {
  if (bus) return true;
  const c = audioContext(), out = audioOutput();
  if (!c || !out) return false; // sound not set up yet; the timer retries
  ctx = c;
  bus = ctx.createGain();
  bus.gain.value = musicOn ? musicLevel : 0;
  bus.connect(out);
  return true;
}

function apply() {
  if (!wanted || !ensureGraph()) return;
  const now = ctx.currentTime, tc = MUSIC.fade / 3;
  let entry = live.get(wanted);
  if (!entry) {
    const g = ctx.createGain();
    g.gain.value = 0;
    g.connect(bus);
    entry = { g, mood: MOODS[wanted](ctx, g), dying: false };
    live.set(wanted, entry);
  }
  entry.dying = false;
  entry.g.gain.setTargetAtTime(MUSIC.levels[wanted] ?? 0.5, now, tc);
  for (const [name, e] of live) {
    if (name === wanted || e.dying) continue;
    e.dying = true;
    e.g.gain.setTargetAtTime(0, now, tc);
    setTimeout(() => { if (e.dying) { e.mood.stop(); e.g.disconnect(); live.delete(name); } }, MUSIC.fade * 1000 + 1500);
  }
  updateTension();
  if (!timer) timer = setInterval(tick, 400);
}

function tick() {
  if (!ctx) { apply(); return; }
  if (ctx.state !== 'running') return; // browsers keep sound off until a click
  const now = ctx.currentTime;
  for (const e of live.values()) if (!e.dying) e.mood.tick?.(now);
  updateTension();
}

// The danger level: the worst of any alerted guard, the residents meter, a manual value, a short scare.
function updateTension() {
  const raid = live.get('raid');
  if (!raid || !ctx) return;
  const T = MUSIC.tension;
  let level = manualTension;
  for (const v of guardLevels.values()) level = Math.max(level, v);
  for (const v of sourceLevels.values()) level = Math.max(level, v);
  const sinceBump = ctx.currentTime - bumpAt;
  level = Math.max(level, bump * Math.max(0, 1 - sinceBump / T.bumpDecay));
  level = Math.min(1, level);
  raid.mood.tension(raid.dying ? 0 : level, level > (raid.last ?? 0) ? T.riseTime : T.fallTime);
  raid.last = level;
}

export function setMusicMood(name) {
  if (!MOODS[name]) return;
  if (name === 'raid' || wanted === 'raid') { guardLevels.clear(); sourceLevels.clear(); manualTension = 0; bump = 0; } // a new raid starts calm
  wanted = name;
  apply();
}

export function setTension(level) { manualTension = Math.max(0, Math.min(1, level)); updateTension(); }

export function setMusicOn(on) {
  musicOn = on;
  try { localStorage.setItem(MUSIC.storageKey, on ? 'on' : 'off'); } catch { /* fine */ }
  if (bus) bus.gain.setTargetAtTime(on ? musicLevel : 0, ctx.currentTime, 0.2);
}

// Settings screen (#91): the music bus level (0..1). Safe to call before the music starts.
export function setMusicVolume(v) {
  musicLevel = v;
  if (bus && musicOn) bus.gain.setTargetAtTime(v, ctx.currentTime, 0.1);
}

// ---- listening for the raid ----
addEventListener('raid:guard', (e) => {
  const { id, state } = e.detail ?? {};
  if (id) guardLevels.set(id, MUSIC.tension.guardStates[state] ?? 0);
  updateTension();
});
addEventListener('raid:tension', (e) => {
  const { source = 'x', level = 0 } = e.detail ?? {};
  sourceLevels.set(source, level);
});
addEventListener('raid:noise', () => {
  if (!ctx) return;
  bump = MUSIC.tension.bumpSize; bumpAt = ctx.currentTime;
});
// N: music only (M, in audio.js, mutes everything). Bubble phase, so the "Odlatujesz?" question,
// which uses N for "not yet", swallows it first.
addEventListener('keydown', (e) => {
  if (e.code === 'KeyN' && !e.repeat) setMusicOn(!musicOn);
});
