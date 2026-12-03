// The sound wiring for echo and muffling (called from src/audio/audio.js, so nothing else
// has to change):
//   - every place has a "wet" bus next to its normal bus; both fade in only while you're there;
//   - every 3D sound sends a copy into it, more for far sounds (far away you hear more of the
//     room than of the thing itself), and gets a muffling filter for walls in between;
//   - flat place sounds (your own footsteps, breathing) send a copy too;
//   - the wet buses feed one echo (a ConvolverNode playing the room's impulse response).
//     A new echo fades in over the old one, so changing rooms never clicks.
// UI sounds without a place and the music never come here: they stay dry.
import { ACOUSTICS } from '../../data/acoustics.js';

const O = ACOUSTICS.occlusion, SEND = ACOUSTICS.send;

let listener = null;
let ctx = null;
let reverbIn = null;   // all wet buses -> here -> the convolvers
let reverbOut = null;  // master echo level -> the listener (so effects volume and M apply)
let current = null;    // { conv, gain } now playing
let activeScene = null;
const wet = new Map(); // scene -> { bus, flat }
export const sources = []; // { sound, scene, lp, dry, send, wallDry, wallWet, walls, next }

export const reverbContext = () => ctx;
export const reverbListener = () => listener;
export const reverbScene = () => activeScene;

export function initReverb(l) {
  listener = l;
  ctx = l.context;
  reverbIn = ctx.createGain();
  reverbOut = ctx.createGain();
  reverbOut.gain.value = ACOUSTICS.wetLevel;
  reverbOut.connect(listener.getInput());
}

// The wet bus of a place (made on first use).
function wetFor(scene) {
  let w = wet.get(scene);
  if (!w) {
    const bus = ctx.createGain();
    bus.gain.value = scene === activeScene ? 1 : 0;
    bus.connect(reverbIn);
    const flat = ctx.createGain();
    flat.gain.value = SEND.flat;
    flat.connect(bus);
    w = { bus, flat };
    wet.set(scene, w);
  }
  return w;
}

// Follows setActiveScene: only the place you're in feeds the echo.
export function setReverbScene(scene, fade) {
  activeScene = scene;
  if (!ctx) return;
  const t = ctx.currentTime;
  for (const [s, w] of wet) w.bus.gain.setTargetAtTime(s === scene ? 1 : 0, t, fade);
}

// A new 3D sound (attachSound): muffling filter + gain before the panner, and a send
// from after its volume/distance knob into the place's wet bus.
export function sendFromSound(sound, scene) {
  if (!ctx || !sound) return;
  const lp = ctx.createBiquadFilter();
  lp.type = 'lowpass';
  lp.frequency.value = O.lowpassMax;
  lp.Q.value = 0.5; // no resonant bump
  const dry = ctx.createGain();
  sound.setFilters([lp, dry]);
  const send = ctx.createGain();
  send.gain.value = SEND.source;
  sound.gain.connect(send);
  send.connect(wetFor(scene).bus);
  sources.push({ sound, scene, lp, dry, send, wallDry: 1, wallWet: 1, walls: 0, next: 0 });
}

// A flat sound in a place (playUI with a scene): its volume node also feeds the echo.
// level: share sent (default from data); 0 = keep it dry.
export function sendFromFlat(node, scene, level = 1) {
  if (!ctx || !node || !scene || level <= 0) return;
  if (level === 1) { node.connect(wetFor(scene).flat); return; }
  const g = ctx.createGain(); // a one-off level for this sound; garbage-collected with it
  g.gain.value = level;
  node.connect(g).connect(wetFor(scene).flat);
}

// Swap in a new impulse response with a crossfade (two convolvers live for a moment).
export function setImpulse(buffer) {
  if (!ctx || !buffer) return;
  const conv = ctx.createConvolver();
  conv.normalize = false; // loudness is set when the impulse is built (space.js / impulse.js)
  conv.buffer = buffer;
  const gain = ctx.createGain();
  gain.gain.value = 0;
  reverbIn.connect(conv);
  conv.connect(gain).connect(reverbOut);
  const t = ctx.currentTime, x = ACOUSTICS.ir.crossfade;
  gain.gain.setValueAtTime(0, t);
  gain.gain.linearRampToValueAtTime(1, t + x);
  const old = current;
  current = { conv, gain };
  if (old) {
    old.gain.gain.cancelScheduledValues(t);
    old.gain.gain.setValueAtTime(old.gain.gain.value, t);
    old.gain.gain.linearRampToValueAtTime(0, t + x);
    // Let its tail ring out a bit, then free it (a convolver costs CPU while connected).
    setTimeout(() => {
      try { reverbIn.disconnect(old.conv); } catch { /* already gone */ }
      old.conv.disconnect();
      old.gain.disconnect();
    }, (x + 0.3) * 1000);
  }
}
