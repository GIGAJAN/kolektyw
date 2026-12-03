// Walls between a sound and you: each 3D sound is checked a few times a second (a few sounds
// per frame, in turn). A ray from the sound to your head counts the walls it crosses; each
// wall's material muffles it (fewer high tones, quieter). The echo part is cut less: the
// sound still leaks around through the room. Also sets how much echo a sound gets by distance.
import * as THREE from 'three';
import { ACOUSTICS } from '../../data/acoustics.js';
import { sources } from './routing.js';
import { castSegment, segment } from './sceneCache.js';

const O = ACOUSTICS.occlusion, SEND = ACOUSTICS.send;
const _p = new THREE.Vector3();
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

export function createOcclusion() {
  let rr = 0;

  // cache: the place's sceneCache (or null while it's being built). at: listener position.
  function update(cache, scene, at, audioTime, deadline) {
    const now = performance.now() / 1000;
    let done = 0;
    for (let looked = 0; looked < sources.length && done < O.perFrame && performance.now() < deadline; looked++) {
      if (rr >= sources.length) rr = 0;
      const s = sources[rr];
      const sound = s.sound;
      if (!sound.parent) { // thrown away: forget it
        sources[rr] = sources[sources.length - 1];
        sources.pop();
        continue;
      }
      rr++;
      if (s.scene !== scene || now < s.next || !sound.buffer) continue; // never played yet: nothing to do
      // Silent between one-shots (a guard's steps): still checked, but less often, so the next
      // step doesn't start with an old wall.
      s.next = now + O.interval * (0.75 + Math.random() * 0.5) * (sound.isPlaying ? 1 : 3);
      done++;

      sound.getWorldPosition(_p);
      const d = _p.distanceTo(at);
      const maxD = sound.getMaxDistance();
      if (!Number.isFinite(d) || d > maxD) continue;

      // Echo by distance: the direct sound fades as ref / (ref + rolloff·(d − ref)); the echo
      // fades slower (distanceExponent), so far sounds are "wetter".
      const ref = Math.max(0.01, sound.getRefDistance());
      const gDry = ref / (ref + sound.getRolloffFactor() * (clamp(d, ref, maxD) - ref));
      const boost = Math.min(SEND.maxBoost, Math.pow(Math.max(1e-4, gDry), SEND.distanceExponent - 1));

      let tl = 0, walls = 0;
      const len = d - O.skipNearListener;
      if (cache?.ready && len > O.skipNearSource) {
        const ix = (at.x - _p.x) / d, iy = (at.y - _p.y) / d, iz = (at.z - _p.z) / d;
        castSegment(cache, _p.x, _p.y, _p.z, ix, iy, iz, O.skipNearSource, len, O.maxWalls);
        tl = segment.tl; walls = segment.walls;
      }
      const wallDry = Math.max(O.minDry, Math.pow(10, (-tl * O.dryFactor) / 20));
      const wallWet = Math.pow(10, (-tl * O.wetFactor) / 20);
      const cutoff = clamp(O.lowpassMax * Math.exp(-tl * O.lowpassPerDb), O.lowpassMin, O.lowpassMax);
      s.walls = walls; s.wallDry = wallDry; s.wallWet = wallWet;
      s.lp.frequency.setTargetAtTime(cutoff, audioTime, O.smooth);
      s.dry.gain.setTargetAtTime(wallDry, audioTime, O.smooth);
      // The send is taken after the dry knob, so undo the wall's dry cut and apply the wet one.
      s.send.gain.setTargetAtTime(SEND.source * boost * (wallWet / wallDry), audioTime, O.smooth);
    }
  }

  // How many sounds in this place are behind a wall right now (debug readout).
  const occluded = (scene) => {
    let n = 0;
    for (const s of sources) if (s.scene === scene && s.walls > 0 && s.sound.isPlaying) n++;
    return n;
  };
  return { update, occluded };
}
