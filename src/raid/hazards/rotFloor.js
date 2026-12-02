// Telephone exchange danger: rotten floor patches (dark squares, see assemble.js).
// Walking onto one makes the boards give way: you fall, drop part of the bag
// and are sent home (failRaid('floor')). A creak warns you when you get close.
// The patch is only deadly well inside its edge, so a near miss is a fair miss.
import { HAZARDS } from '../../data/hazards.js';
import { playUI } from '../../audio/audio.js';
import { raidBuffer } from '../sounds/raidSounds.js';

const H = HAZARDS.rotFloor;

// patches: [{x0, x1, z0, z1}]. Returns { update(dt), stop() }.
export function createRotFloor({ patches, camera, scene, failRaid, isPlaying }) {
  let cooldown = 0;
  let fallen = false;
  return {
    update(dt) {
      if (!isPlaying() || fallen) return;
      cooldown -= dt;
      const { x, z } = camera.position;
      for (const p of patches) {
        if (x > p.x0 + H.edgeInset && x < p.x1 - H.edgeInset && z > p.z0 + H.edgeInset && z < p.z1 - H.edgeInset) {
          fallen = true;
          playUI(raidBuffer('creak'), { volume: 0.9, rate: 0.7, scene });
          failRaid('floor');
          return;
        }
        const dx = Math.max(p.x0 - x, 0, x - p.x1), dz = Math.max(p.z0 - z, 0, z - p.z1);
        if (cooldown <= 0 && Math.hypot(dx, dz) < H.creakDistance) {
          cooldown = H.creakEvery;
          playUI(raidBuffer('creak'), { volume: H.creakVolume, scene });
        }
      }
    },
    stop() {},
  };
}
