// The live overhead wire as a danger zone (docs/TRACTION.md stage 4): within CATENARY.arcRadius of
// your head an arc ends the raid; within warnRadius it crackles, with small fake sparks near the kill line.
// No real lights (the depot is at its light budget): the sparks are tiny bright boxes.
import * as THREE from 'three';
import { CATENARY as C } from '../data/catenary.js';
import { audioContext, sceneBus } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';
import { playZap } from './sounds/actionSounds.js';
import { DEBUG } from '../debug.js';

const SPARK_COLOR = 0xe8dfc8;   // cream, the moodboard palette
const N_SPARKS = 4;
const _p = new THREE.Vector3(), _ab = new THREE.Vector3(), _ap = new THREE.Vector3(), _q = new THREE.Vector3(), _best = new THREE.Vector3(), _j = new THREE.Vector3();
const rand = ([a, b]) => a + Math.random() * (b - a);

// Closest point on segment from->to to p, written into out; returns the distance.
function nearest(p, from, to, out) {
  _ab.subVectors(to, from);
  _ap.subVectors(p, from);
  const t = Math.max(0, Math.min(1, _ap.dot(_ab) / (_ab.lengthSq() || 1)));
  out.copy(from).addScaledVector(_ab, t);
  return out.distanceTo(p);
}

export function createCatenaryZone({ scene, camera, liveWires, isPlaying, failRaid }) {
  const sparks = [];
  const mat = new THREE.MeshBasicMaterial({ color: SPARK_COLOR, fog: false });
  const geo = new THREE.BoxGeometry(C.sparkSize, C.sparkSize, C.sparkSize);
  for (let i = 0; i < N_SPARKS; i++) {
    const m = new THREE.Mesh(geo, mat);
    m.visible = false;
    m.userData.noMerge = true;
    m.frustumCulled = false;
    scene.add(m);
    sparks.push(m);
  }
  let gainNode = null, src = null, dead = false, sparkIn = 0, sparkOff = 0, next = 0;
  const state = { dist: Infinity, gain: 0 };
  if (DEBUG) window.__catZone = state;

  function startSound() {
    const ctx = audioContext(), buf = raidBuffer('crackle'), bus = ctx && sceneBus(scene);
    if (!ctx || !buf || !bus || ctx.state !== 'running') return;
    src = ctx.createBufferSource();
    src.buffer = buf;
    src.loop = true;
    gainNode = ctx.createGain();
    gainNode.gain.value = 0;
    src.connect(gainNode).connect(bus);
    src.start();
  }
  function stopSound() {
    try { src?.stop(); } catch { /* already stopped */ }
    src?.disconnect(); gainNode?.disconnect();
    src = gainNode = null;
    state.gain = 0;
  }
  function hideSparks() { for (const s of sparks) s.visible = false; sparkIn = 0; }

  function update(dt) {
    if (!isPlaying()) { reset(); return; }
    _p.copy(camera.position); _p.y += C.headUp;
    let best = Infinity;
    for (const w of liveWires) {
      const d = nearest(_p, w.from, w.to, _q);
      if (d < best) { best = d; _best.copy(_q); }
    }
    state.dist = best;
    if (best < C.arcRadius && !dead) { // gloves do not protect the body
      dead = true;
      stopSound(); hideSparks();
      playZap(scene);
      failRaid?.('shock');
      return;
    }
    if (best >= C.warnRadius) { if (src) stopSound(); hideSparks(); return; }
    if (!src) startSound();
    const k = Math.min(1, (C.warnRadius - best) / (C.warnRadius - C.arcRadius)); // 0 at warn, 1 at arc
    state.gain = C.crackleVolume * k * k;
    if (gainNode) {
      gainNode.gain.value = state.gain;
      src.playbackRate.value = C.crackleRate[0] + (C.crackleRate[1] - C.crackleRate[0]) * k;
    }
    // sparks: pop at the nearest point on the wire, a few at a time
    if (best < C.sparkFrom) {
      const near = Math.max(0, Math.min(1, (best - C.arcRadius) / (C.sparkFrom - C.arcRadius)));
      sparkIn -= dt;
      if (sparkIn <= 0) {
        sparkIn = C.sparkEveryNear[0] + (C.sparkEveryNear[1] - C.sparkEveryNear[0]) * near;
        const s = sparks[next++ % N_SPARKS];
        s.position.copy(_best).add(_j.set(Math.random() - 0.5, Math.random() - 0.5, Math.random() - 0.5).multiplyScalar(0.25));
        s.rotation.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);
        s.visible = true;
        s.userData.t = C.sparkSeconds;
      }
    } else sparkIn = 0;
    for (const s of sparks) if (s.visible && (s.userData.t -= dt) <= 0) s.visible = false;
  }

  function reset() { stopSound(); hideSparks(); dead = false; state.dist = Infinity; }
  function dispose() { reset(); for (const s of sparks) scene.remove(s); geo.dispose(); mat.dispose(); }
  return { update, reset, dispose, state };
}
