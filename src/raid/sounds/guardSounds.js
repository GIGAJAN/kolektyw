// Everything one guard and his dog sound like. Sounds come from the guard's and
// the dog's own bodies, so they are in 3D: you HEAR where he is before you see him
// (the fairness rule in docs/NPC_RAILWAY_GUARD.md).
//
// This only listens to the GuardPost (state, dogMode, lines of dialogue) and never
// changes how he behaves. Call say(line) when a line is shown on the HUD, update()
// every frame, stop() when you leave the depot.
import { attachSound, playBuffer, isAudioReady } from '../../audio/audio.js';
import { RAID_SOUNDS } from '../../data/raidSounds.js';
import { raidBuffer, voiceBuffer } from './raidSounds.js';

const G = RAID_SOUNDS.guard;
const D = RAID_SOUNDS.dog;
const between = ([a, b]) => a + Math.random() * (b - a);
const SHOUTS = ['suspicious', 'summonStart', 'summon', 'summonLate', 'beat', 'release', 'spot', 'aim', 'alarm', 'send', 'cuff'];

export function createGuardSounds(post, scene) {
  let s = null; // the sound sources, made on first update (when audio exists)
  const stopSource = (src) => { if (src?.isPlaying) src.stop(); };

  let prevState = post.state;
  let prevDogMode = post.dogMode;
  let stepTimer = 0.2;
  let badLeg = false;
  let quietMurmur = between(G.quietMurmurEvery);
  let voiceBusy = 0;
  let drinkClock = 0;
  let swallowed = false;
  let sipped = false;
  let sighed = false;
  let wheezeTimer = 0;
  let whineTimer = between(D.whineEvery);
  let barkTimer = 0;
  let crunchesLeft = 0;
  let crunchTimer = 0;
  let ate = false;
  let snoring = false;
  let panting = false;
  let flashed = false;

  function init() {
    if (s) return true;
    if (!isAudioReady()) return false;
    s = {
      keys: attachSound(post.guard, scene, { refDistance: G.refDistance }),
      step: attachSound(post.guard, scene, { refDistance: G.refDistance }),
      voice: attachSound(post.guard, scene, { refDistance: G.refDistance }),
      shot: attachSound(post.guard, scene, { refDistance: 30 }),   // the blank: audible across the whole depot
      breath: attachSound(post.guard, scene, { refDistance: G.refDistance }),
      pant: attachSound(post.dog, scene, { refDistance: D.refDistance }),
      dog: attachSound(post.dog, scene, { refDistance: D.refDistance }),
    };
    return true;
  }

  const variant = () => post.guard.userData?.variant ?? 'kaban';

  // Murmur (or a shout) for a line that just appeared on the HUD, as long as the line.
  function say(line) {
    if (!init()) return;
    const shout = SHOUTS.includes(line.state);
    const seconds = Math.max(0.8, Math.min(3.4, (line.ru?.length ?? 15) * G.secondsPerLetter));
    playBuffer(s.voice, voiceBuffer(variant(), { shout, seconds }), { volume: shout ? G.shoutVolume : G.murmurVolume });
    voiceBusy = seconds;
    quietMurmur = between(G.quietMurmurEvery);
  }

  function update(dt, me) {
    if (!init()) return;
    voiceBusy -= dt;

    // ---- his body ----
    if (post.moving) { // guardAI says when his legs are going (also on a friend's computer)
      const scale = post.state === 'chase' ? 1.8 : 1;
      stepTimer -= dt * scale;
      if (stepTimer <= 0) {
        badLeg = !badLeg;
        stepTimer += badLeg ? G.stepLong : G.stepShort; // long, short: the bad knee
        playBuffer(s.step, raidBuffer(badLeg ? 'guardDrag' : 'guardStep'), { volume: badLeg ? G.dragVolume : G.stepVolume, rate: 0.95 + Math.random() * 0.1 });
        // the keys jingle with every step, a little differently each time
        playBuffer(s.keys, raidBuffer('keys'), {
          volume: G.keysVolume * (post.state === 'chase' ? G.keysChaseBoost : 1) * (badLeg ? 1 : 0.7),
          rate: 0.9 + Math.random() * 0.25,
        });
      }
    } else {
      stepTimer = Math.min(stepTimer, 0.2);
    }

    // ---- state changes ----
    if (post.state !== prevState) {
      if (post.state === 'drink') { drinkClock = 0; swallowed = false; sighed = false; }
      if (post.state === 'chase' || post.state === 'giveup') wheezeTimer = 0.3;
      if (post.state === 'suspicious' && post.dogMode === 'leashed' && Math.random() < D.alertBarkChance) {
        playBuffer(s.dog, raidBuffer('bark'), { volume: D.barkVolume * 0.6 });
      }
      if (post.state === 'shakedown') playBuffer(s.keys, raidBuffer('keys'), { volume: G.keysVolume });
      if (post.state === 'smoke' || post.state === 'bribed') playBuffer(s.breath, raidBuffer('match'), { volume: G.drinkVolume });
      prevState = post.state;
    }

    // ---- drinking: a gulp, then a sigh ----
    if (post.state === 'drink') {
      drinkClock += dt;
      if (!swallowed && drinkClock > 1.2) { swallowed = true; playBuffer(s.breath, raidBuffer('swallow'), { volume: G.drinkVolume }); }
      if (!sighed && drinkClock > 2.4) { sighed = true; playBuffer(s.breath, raidBuffer('sigh'), { volume: G.drinkVolume }); }
    }

    // ---- wheezing: after running, or while he gives up ----
    if (post.state === 'chase' || post.state === 'giveup') {
      wheezeTimer -= dt;
      if (wheezeTimer <= 0) {
        playBuffer(s.breath, raidBuffer('wheeze'), { volume: G.wheezeVolume, rate: post.state === 'chase' ? 1.15 : 0.95 });
        wheezeTimer = post.state === 'chase' ? G.wheezeEveryChase : G.wheezeEveryGiveUp;
      }
    }

    // ---- the revolver (КАПИШОН): one loud bang when the flash starts ----
    if (post.flashT > 0 && !flashed) playBuffer(s.shot, raidBuffer('bang'), { volume: 1 });
    flashed = post.flashT > 0;

    // ---- self-talk with no subtitle (he talks to himself constantly) ----
    if (post.state === 'patrol' && voiceBusy <= 0) {
      quietMurmur -= dt;
      if (quietMurmur <= 0) {
        const seconds = 1 + Math.random() * 2;
        playBuffer(s.voice, voiceBuffer(variant(), { quiet: true, seconds }), { volume: G.quietMurmurVolume });
        voiceBusy = seconds;
        quietMurmur = between(G.quietMurmurEvery);
      }
    }

    // ---- at the table in the hut: a swallow at the top of every glass ----
    const sip = post.guard.userData.sip ?? 0;
    if (post.state === 'vodka' && sip > 0.9 && !sipped) { sipped = true; playBuffer(s.breath, raidBuffer('swallow'), { volume: G.drinkVolume }); }
    if (sip < 0.3) sipped = false;

    // ---- snoring (asleep on the sofa in the hut) ----
    const asleep = post.state === 'asleep';
    if (asleep && !snoring) playBuffer(s.breath, raidBuffer('snore'), { loop: true, volume: G.snoreVolume });
    if (!asleep && snoring) stopSource(s.breath);
    snoring = asleep;

    updateDog(dt, me);
  }

  function updateDog(dt, me) {
    const mode = post.dogMode;
    const dogGroundDist = (p) => Math.hypot(post.dog.position.x - p.x, post.dog.position.z - p.z);
    // A guard without a dog this raid: silence (and stop the panting if it was going).
    if (!post.hasDog) {
      if (panting) s.pant.setVolume(0);
      prevDogMode = mode;
      return;
    }

    // panting is louder when it runs
    if (!panting) { panting = true; playBuffer(s.pant, raidBuffer('pant'), { loop: true, volume: D.pantVolume }); }
    s.pant.setVolume(mode === 'loose' ? D.pantLooseVolume : mode === 'resting' ? D.pantVolume * 0.3 : D.pantVolume);
    // woken up on the hut floor: one hard bark
    if (prevDogMode === 'resting' && mode !== 'resting') playBuffer(s.dog, raidBuffer('bark'), { volume: D.barkVolume });

    // a whine when it smells you and the guard has no idea yet
    if (mode === 'leashed' && post.state !== 'drink' && post.dogSmells(me)) {
      whineTimer -= dt;
      if (whineTimer <= 0) {
        playBuffer(s.dog, raidBuffer('whine'), { volume: D.whineVolume });
        whineTimer = between(D.whineEvery);
      }
    } else {
      whineTimer = Math.min(whineTimer, 1.5);
    }

    // barking when let off the lead, and when it has you
    if (mode === 'loose') {
      barkTimer -= dt;
      if (prevDogMode !== 'loose' || barkTimer <= 0) {
        playBuffer(s.dog, raidBuffer('bark'), { volume: D.barkVolume, rate: 0.95 + Math.random() * 0.15 });
        barkTimer = D.barkEvery;
      }
    } else if (prevDogMode === 'loose' && dogGroundDist(me.position) < 2) {
      playBuffer(s.dog, raidBuffer('bark'), { volume: D.barkVolume, rate: 1.1 });
    }

    // the sausage: it gets there, then crunch crunch
    if (mode === 'distracted' && post.sausage && !ate && dogGroundDist(post.sausage) < 0.5) {
      ate = true;
      crunchesLeft = D.crunchCount;
      crunchTimer = 0;
    }
    if (mode !== 'distracted') ate = false;
    if (crunchesLeft > 0) {
      crunchTimer -= dt;
      if (crunchTimer <= 0) {
        playBuffer(s.dog, raidBuffer('crunch'), { volume: D.crunchVolume, rate: 0.9 + Math.random() * 0.2 });
        crunchesLeft--;
        crunchTimer = D.crunchEvery;
      }
    }
    prevDogMode = mode;
  }

  function stop() {
    if (!s) return;
    for (const src of Object.values(s)) stopSource(src);
    panting = false; // the panting loop starts again with the next update
    snoring = false;
    crunchesLeft = 0;
  }

  return { say, update, stop };
}
