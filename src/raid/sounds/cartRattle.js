// Plays the scrap cart's rattle (#360) while it is pushed and moving. The sound is the "face" of the noise
// the guards hear (stealth.js CART_NOISE): louder with speed and load, gone ~0.2 s after you stop or let go.
import { attachSound, playBuffer, audioContext } from '../../audio/audio.js';
import { cartRoll, cartClatter } from './cartRecipes.js';

const FADE_S = 0.2;        // how fast it dies away on stop / release
const MAX_SPEED = 3;       // m/s that counts as "full speed" (pushing is 0.6 x walking, ~2.5 m/s)

export function createCartRattle({ model, scene }) {
  let roll = null, clatter = null, bufs = null;
  let level = 0;           // current 0..1 loudness, eased
  let playing = false;

  const start = () => {
    if (playing) return;
    if (!audioContext()) return; // audio starts on the first click
    roll ??= attachSound(model, scene, { refDistance: 3 });
    clatter ??= attachSound(model, scene, { refDistance: 3 });
    if (!roll || !clatter) return;
    bufs ??= { roll: cartRoll(), clatter: cartClatter() };
    playBuffer(roll, bufs.roll, { loop: true, volume: 0 });
    playBuffer(clatter, bufs.clatter, { loop: true, volume: 0 });
    playing = true;
  };
  const halt = () => {
    for (const s of [roll, clatter]) if (s?.isPlaying) s.stop();
    playing = false;
    level = 0;
  };

  return {
    // speed: m/s of the cart this frame (0 = standing or blocked); load: 0..1 how full (Alt slows you, so speed already makes it quieter).
    update(dt, { pushing, speed, load }) {
      const target = pushing ? Math.min(1, speed / MAX_SPEED) : 0;
      if (target > 0.02) start();
      level += (target - level) * Math.min(1, dt / (FADE_S / 3)); // ~95% there after FADE_S
      if (!playing) return;
      if (level < 0.01 && target === 0) { halt(); return; }
      roll.setVolume(0.5 * level);
      clatter.setVolume(level * (0.12 + 0.6 * load));
      const rate = 0.85 + 0.3 * level; // faster wheels, higher pitch
      roll.setPlaybackRate(rate); clatter.setPlaybackRate(rate);
    },
    stop: halt,
    // for tests: the volume the cart's roll layer has right now (0 when silent)
    get level() { return playing ? level : 0; },
  };
}
