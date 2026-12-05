// Everything one railway worker sounds like. Sounds come from his own body, so they are in 3D:
// you HEAR him (boots on gravel, a cough, a tune) before you see him, the same fairness rule as
// the guards (docs/NPC_RAILWAY_WORKER.md). DRAFT: used by tools/worker-room.html so far.
//
// This only listens to what the worker is doing and never changes it. Call update() every frame,
// say() when he speaks, stop() when you leave the place.
import { attachSound, playBuffer, isAudioReady } from '../../audio/audio.js';
import { WORKER_SOUNDS as S } from '../../data/railWorker.js';
import { raidBuffer } from './raidSounds.js';
import { workerBuffer, workerVoiceBuffer } from './workerRecipes.js';

const between = ([a, b]) => a + Math.random() * (b - a);

export function createWorkerSounds(worker, scene) {
  let src = null; // the sound sources, made on first update (when audio exists)
  const stopSource = (s) => { if (s?.isPlaying) s.stop(); };
  const pitch = () => worker.userData.look?.voicePitch ?? 110;

  let prevState = null;
  let lastStep = null;          // which footfall the walk cycle is on
  let voiceBusy = 0;
  let whistleIn = between(S.whistleEvery);
  let grumbleIn = between(S.grumbleEvery);
  let tapIn = 1.5;
  let peeClock = 0;
  let peeStage = 0;             // 0 zip down, 1 trickle, 2 sigh, 3 zip up, 4 done
  let callIn = -1;              // countdown to "Ochrona!" after the "Hej!"

  function init() {
    if (src) return true;
    if (!isAudioReady()) return false;
    const near = { refDistance: S.refDistance };
    src = {
      step: attachSound(worker, scene, near),
      voice: attachSound(worker, scene, near),
      foley: attachSound(worker, scene, near),      // knocks, zips
      pee: attachSound(worker, scene, near),
      trickle: attachSound(worker, scene, near),
      shout: attachSound(worker, scene, { refDistance: S.shoutRefDistance }),   // carries further
    };
    return true;
  }

  // A line he says. 'hej' and 'ochrona' are shouted; 'alarm' is both, one after the other; anything else is a mutter.
  function say(lineKey) {
    if (!init()) return;
    if (lineKey === 'alarm') {
      playBuffer(src.shout, workerVoiceBuffer('hej', pitch()), { volume: S.shoutVolume });
      callIn = S.callDelay;
    } else if (lineKey === 'hej') {
      playBuffer(src.shout, workerVoiceBuffer('hej', pitch()), { volume: S.shoutVolume });
    } else if (lineKey === 'ochrona') {
      playBuffer(src.shout, workerVoiceBuffer('ochrona', pitch()), { volume: S.callVolume });
    } else {
      playBuffer(src.voice, workerVoiceBuffer('mutter', pitch()), { volume: S.grumbleVolume });
      voiceBusy = 1.4;
    }
  }

  const sigh = (volume) => playBuffer(src.voice, raidBuffer('sigh'), { volume, rate: Math.max(0.85, Math.min(1.5, pitch() / 90)) });

  // Call every frame. me = { state: 'idle' | 'inspect' | 'pee' | 'alarm', moving, hurrying, peeLeft? }.
  // peeLeft (seconds until he is done) lets the sigh and the zip land before he walks off; without it
  // they come the moment the break is over.
  function update(dt, me) {
    if (!init()) return;
    voiceBusy -= dt;
    const { state, moving, hurrying } = me;

    // ---- boots on gravel: a step each time his walk cycle plants a foot (so the pace is his walking speed) ----
    const phase = worker.userData.phase;
    const stepNo = Math.floor((phase - Math.PI / 2) / Math.PI);
    if (moving) {
      if (lastStep !== null && stepNo !== lastStep) {
        playBuffer(src.step, raidBuffer('stepGravel'), { volume: S.stepVolume * (hurrying ? 1.3 : 1), rate: (hurrying ? 0.95 : 0.8) + Math.random() * 0.1 });
      }
      lastStep = stepNo;
    } else {
      lastStep = null;
    }

    // ---- state changes ----
    if (state !== prevState) {
      if (state === 'alarm') say('alarm');
      if (state === 'inspect') tapIn = 1.2;
      if (state === 'pee') { peeClock = 0; peeStage = 0; playBuffer(src.pee, workerBuffer('zipDown'), { volume: S.peeVolume }); }
      if (prevState === 'pee') {                       // break over: finish whatever he did not get to
        stopSource(src.trickle);
        if (peeStage < 2) sigh(S.peeVolume);
        if (peeStage < 3) playBuffer(src.pee, workerBuffer('zipUp'), { volume: S.peeVolume });
        peeStage = 4;
      }
      prevState = state;
    }
    if (callIn >= 0) {
      callIn -= dt;
      if (callIn < 0) playBuffer(src.shout, workerVoiceBuffer('ochrona', pitch()), { volume: S.callVolume });
    }

    // ---- the break: zip, a quiet trickle on leaves, a sigh, zip ----
    if (state === 'pee') {
      peeClock += dt;
      const left = me.peeLeft;
      if (peeStage === 0 && peeClock > 1.1) {
        peeStage = 1;
        playBuffer(src.trickle, workerBuffer('trickle'), { loop: true, volume: S.trickleVolume });
      }
      if (left !== undefined) {
        if (peeStage === 1 && left < 3) { peeStage = 2; stopSource(src.trickle); sigh(S.peeVolume); }
        if (peeStage === 2 && left < 1.1) { peeStage = 3; playBuffer(src.pee, workerBuffer('zipUp'), { volume: S.peeVolume }); }
      }
    }

    // ---- working at the wagons: taps on the axle box, now and then a cough or a sigh, a tuneless whistle ----
    if (state === 'inspect') {
      tapIn -= dt;
      if (tapIn <= 0) { playBuffer(src.foley, workerBuffer('knock'), { volume: S.tapVolume, rate: 0.9 + Math.random() * 0.2 }); tapIn = between(S.tapEvery); }
    }
    if ((state === 'inspect' || state === 'idle') && !moving && voiceBusy <= 0) {
      whistleIn -= dt;
      grumbleIn -= dt;
      if (whistleIn <= 0) {
        const tune = workerBuffer('whistle');
        playBuffer(src.voice, tune, { volume: S.whistleVolume });
        voiceBusy = tune?.duration ?? 2;
        whistleIn = between(S.whistleEvery);
        grumbleIn = Math.max(grumbleIn, 4);
      } else if (grumbleIn <= 0) {
        const r = Math.random();
        if (r < 0.4) playBuffer(src.voice, workerVoiceBuffer('cough', pitch()), { volume: S.grumbleVolume });
        else if (r < 0.7) playBuffer(src.voice, workerVoiceBuffer('throat', pitch()), { volume: S.grumbleVolume });
        else sigh(S.grumbleVolume);
        voiceBusy = 1;
        grumbleIn = between(S.grumbleEvery);
      }
    }
  }

  function stop() {
    if (!src) return;
    for (const s of Object.values(src)) stopSource(s);
    prevState = null;
    lastStep = null;
    callIn = -1;
  }

  return { update, say, stop };
}
