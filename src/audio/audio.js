// The shared sound system. Every sound in the game is made in code (no audio
// files): short buffers are synthesised once with makeBuffer(), then played
// at a position in 3D (attachSound) or flat for UI (playUI).
//
// How it fits together:
//   - one THREE.AudioListener rides on the camera, so 3D sounds pan and fade
//     with where you stand and look;
//   - each place (scene) has its own "bus" (a volume knob). Only the place
//     you are in is audible, so the depot's dog can't be heard in the cellar;
//   - browsers only allow sound after a click or key press, so the audio
//     starts on the first one (the "click to play" screen does that anyway);
//   - M mutes / unmutes everything.
//
// Typical use in a place's file:
//   const fire = attachSound(fireMesh, scene, { refDistance: 2 });
//   playBuffer(fire, makeBuffer(2, crackleFn), { loop: true, volume: 0.5 });
import * as THREE from 'three';
import { AUDIO } from '../data/audio.js';
import { initReverb, setReverbScene, sendFromSound, sendFromFlat } from './acoustics/routing.js'; // echo and muffling (#184)

let listener = null;
let master = null;     // everything goes through here (mute, master volume)
let uiBus = null;      // flat UI sounds, audible in every place
const buses = new Map(); // scene -> GainNode
let activeScene = null;
let muted = false;
let masterLevel = AUDIO.masterVolume; // changed by the settings screen (setMasterVolume)
let sfxLevel = 1;

// Call once at start-up with the game camera.
export function initAudio(camera) {
  listener = new THREE.AudioListener();
  camera.add(listener);
  const ctx = listener.context;
  master = ctx.createGain();
  master.gain.value = masterLevel;
  // Re-route the listener's output through our master knob.
  listener.gain.disconnect();
  listener.gain.connect(master);
  master.connect(ctx.destination);
  listener.gain.gain.value = sfxLevel;
  uiBus = ctx.createGain();
  uiBus.connect(master);
  initReverb(listener); // the room's echo, fed by the places' sounds (src/audio/acoustics/)

  const unlock = () => { if (ctx.state !== 'running') ctx.resume(); };
  addEventListener('pointerdown', unlock, true);
  addEventListener('keydown', unlock, true);
  addEventListener('keydown', (e) => {
    if (e.code !== 'KeyM' || e.repeat) return;
    muted = !muted;
    master.gain.setTargetAtTime(muted ? 0 : masterLevel, ctx.currentTime, 0.05);
  });
}

// Settings screen (#91): master volume, and the effects volume (every place's sounds go through the
// listener's gain; the music bus bypasses it, see music.js setMusicVolume). Safe to call before initAudio.
export function setMasterVolume(v) {
  masterLevel = v;
  if (master && !muted) master.gain.setTargetAtTime(v, listener.context.currentTime, 0.05);
}
export function setSfxVolume(v) {
  sfxLevel = v;
  if (listener) listener.gain.gain.setTargetAtTime(v, listener.context.currentTime, 0.05);
}

export const audioContext = () => listener?.context ?? null;
export const audioOutput = () => master; // the master knob (so M mutes the music bus too, src/audio/music.js)
export const isAudioReady = () => !!listener;

// The volume knob for one place. Created on first use; silent unless active.
export function sceneBus(scene) {
  if (!listener) return null;
  let bus = buses.get(scene);
  if (!bus) {
    bus = listener.context.createGain();
    bus.gain.value = scene === activeScene ? 1 : 0;
    bus.connect(listener.getInput());
    buses.set(scene, bus);
  }
  return bus;
}

// Called by views.js when you enter a place: fade that place in, the rest out.
export function setActiveScene(scene) {
  activeScene = scene;
  setReverbScene(scene, AUDIO.placeFade);
  if (!listener) return;
  const t = listener.context.currentTime;
  for (const [s, bus] of buses) bus.gain.setTargetAtTime(s === scene ? 1 : 0, t, AUDIO.placeFade);
}

// Is this the place you are in? (Ambience schedulers ask, so nothing starts for a place you left.)
export const isSceneActive = (scene) => scene === activeScene;

// A 3D sound source stuck to an object (it follows the object around).
// Returns a THREE.PositionalAudio; play things on it with playBuffer().
export function attachSound(object, scene, { refDistance = AUDIO.refDistance, rolloff = AUDIO.rolloff, maxDistance = AUDIO.maxDistance } = {}) {
  if (!listener) return null;
  const sound = new THREE.PositionalAudio(listener);
  sound.setRefDistance(refDistance);
  sound.setRolloffFactor(rolloff);
  sound.setMaxDistance(maxDistance);
  sound.setDistanceModel('inverse');
  sound.panner.panningModel = 'HRTF';
  sound.gain.disconnect(); // through this place's bus, not straight to the listener
  sound.gain.connect(sceneBus(scene));
  sendFromSound(sound, scene); // a copy into the room's echo, and a filter for walls in between
  object.add(sound);
  return sound;
}

// Plays a buffer on a 3D sound. A one-shot restarts the sound; for several
// overlapping one-shots from one spot use more than one attachSound.
export function playBuffer(sound, buffer, { loop = false, volume = 1, rate = 1 } = {}) {
  if (!sound || !buffer) return;
  if (sound.isPlaying) sound.stop();
  sound.setBuffer(buffer);
  sound.setLoop(loop);
  sound.setVolume(volume);
  sound.setPlaybackRate(rate);
  sound.play();
}

// A flat (not 3D) sound, e.g. a UI click or the cellar radio you're standing at.
// scene = null plays it everywhere; otherwise only while you're in that place.
// wet: share sent into the place's echo (your footsteps ring in a warehouse); 0 = dry.
export function playUI(buffer, { volume = 1, rate = 1, scene = null, wet = 1 } = {}) {
  const ctx = audioContext();
  if (!ctx || !buffer || ctx.state !== 'running') return null;
  const src = ctx.createBufferSource();
  src.buffer = buffer;
  src.playbackRate.value = rate;
  const g = ctx.createGain();
  g.gain.value = volume;
  src.connect(g).connect(scene ? sceneBus(scene) : uiBus);
  if (scene) sendFromFlat(g, scene, wet);
  src.start();
  return src;
}

// Synthesise a mono buffer once: fn(t, i, sampleRate) returns a sample in -1..1.
// Keep buffers short (they are generated on the main thread).
const SAMPLE_RATE = 22050; // plenty for gritty, low-fi game sounds, and half the work
export function makeBuffer(seconds, fn) {
  const ctx = audioContext();
  if (!ctx) return null;
  const n = Math.max(1, Math.floor(seconds * SAMPLE_RATE));
  const buffer = ctx.createBuffer(1, n, SAMPLE_RATE);
  const data = buffer.getChannelData(0);
  for (let i = 0; i < n; i++) data[i] = Math.max(-1, Math.min(1, fn(i / SAMPLE_RATE, i, SAMPLE_RATE)));
  return buffer;
}

// Handy building blocks for makeBuffer().
export const noise = () => Math.random() * 2 - 1;
export const env = (t, attack, decay) => (t < attack ? t / attack : Math.exp(-(t - attack) / decay));
