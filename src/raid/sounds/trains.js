// Freight trains rolling past the depot at night (#189). Two 3D sound sources MOVE along a
// far line while a train "runs": the loco's rumble, and the wagons' wheel clacks a bit behind
// it. Both fade in and out at the ends, so a train comes out of the dark and goes back into
// it. Echo and wall muffling work on them like on any 3D sound. Numbers: data/raidSounds.js.
import * as THREE from 'three';
import { attachSound, playBuffer, isSceneActive } from '../../audio/audio.js';
import { CLACK_SPEED } from './trainRecipes.js';

const between = ([a, b]) => a + Math.random() * (b - a);
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const smooth = (x) => x * x * (3 - 2 * x);

// buffer(name) gives a sound buffer (or null while audio isn't ready).
export function createTrains({ scene, cfg, buffer }) {
  let wait = between(cfg.first);
  let train = null;
  let parts = null; // made once, when audio is running

  const makeParts = () => {
    const opts = { refDistance: cfg.refDistance, maxDistance: cfg.maxDistance };
    const locoAnchor = new THREE.Object3D();
    const wagonAnchor = new THREE.Object3D();
    scene.add(locoAnchor, wagonAnchor);
    return {
      locoAnchor, wagonAnchor,
      rumble: attachSound(locoAnchor, scene, opts),
      horn: attachSound(locoAnchor, scene, opts),
      clack: attachSound(wagonAnchor, scene, opts),
    };
  };

  function begin() {
    parts ??= makeParts();
    if (!isSceneActive(scene)) return; // never start a train for a place you're not in
    const rumbleBuf = buffer('trainRumble');
    if (!parts.rumble || !rumbleBuf) return;
    const line = cfg.lines[Math.floor(Math.random() * cfg.lines.length)];
    const quick = Math.random() < cfg.fastChance;
    const dur = between(quick ? cfg.fastDuration : cfg.duration);
    const dir = Math.random() < 0.5 ? 1 : -1;
    const from = dir > 0 ? line.z0 : line.z1;
    const to = dir > 0 ? line.z1 : line.z0;
    const speed = Math.abs(to - from) / dur;
    const fast = speed > cfg.fastSpeed;
    const clackName = fast ? 'trainClackFast' : 'trainClack';
    // The wheel rhythm follows the speed, but only a little (a full pitch change sounds silly,
    // and a slow freight must stay a calm "ta-dam ... ta-dam").
    const clackRate = clamp((speed / (fast ? CLACK_SPEED.fast : CLACK_SPEED.slow)) ** 0.8, 0.8, 1.25);
    playBuffer(parts.rumble, rumbleBuf, { loop: true, volume: 0, rate: 0.85 + (Math.min(speed, 30) / 30) * 0.5 });
    playBuffer(parts.clack, buffer(clackName), { loop: true, volume: 0, rate: clackRate });
    train = { t: 0, dur, dir, from, to, x: line.x, hornAt: Math.random() < cfg.hornChance ? between([0.35, 0.65]) : 2 };
  }

  function end() {
    for (const s of [parts?.rumble, parts?.clack]) if (s?.isPlaying) s.stop();
    train = null;
    wait = between(cfg.every);
  }

  function update(dt) {
    if (!train) {
      wait -= dt;
      if (wait <= 0) {
        begin();
        if (!train) wait = 1; // audio not ready yet: try again in a second
      }
      return;
    }
    train.t += dt;
    const u = train.t / train.dur;
    if (u >= 1) { end(); return; }
    const z = train.from + (train.to - train.from) * u;
    parts.locoAnchor.position.set(train.x, 1.5, z);
    parts.wagonAnchor.position.set(train.x, 1, z - train.dir * cfg.wagonLag); // the wagons trail the loco
    const fade = smooth(clamp(Math.min(u / cfg.fadeEnds, (1 - u) / cfg.fadeEnds), 0, 1));
    parts.rumble.setVolume(cfg.rumbleVolume * fade);
    parts.clack.setVolume(cfg.clackVolume * fade);
    if (u >= train.hornAt) { // a toot from the loco, once
      train.hornAt = 2;
      playBuffer(parts.horn, buffer('horn'), { volume: cfg.hornVolume });
    }
  }

  // Leaving the place: silence everything (a new train comes after the wait).
  function stop() {
    for (const s of [parts?.rumble, parts?.clack, parts?.horn]) if (s?.isPlaying) s.stop();
    train = null;
    wait = between(cfg.first);
  }

  return { update, stop, running: () => !!train };
}
