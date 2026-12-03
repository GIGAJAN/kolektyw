// Radar base danger: mines half-buried in the field (small dark discs, see
// generator/radarYard.js). Stepping within a mine's trigger radius = a bang and
// a flash, and you are sent home (failRaid('mine')). Data: src/data/hazards.js
import { HAZARDS } from '../../data/hazards.js';
import { playUI } from '../../audio/audio.js';
import { raidBuffer } from '../sounds/raidSounds.js';

const H = HAZARDS.mines;

// mines: [{x, z}]. Returns { update(dt), stop() }.
export function createMines({ mines, camera, scene, hud, failRaid, isPlaying }) {
  let done = false;
  return {
    update() {
      if (done || !isPlaying()) return;
      const { x, z } = camera.position;
      if (!mines.some((m) => Math.hypot(m.x - x, m.z - z) < H.triggerRadius)) return;
      done = true;
      playUI(raidBuffer('boom'), { volume: H.boomVolume, scene });
      hud.flash();
      failRaid('mine');
    },
    stop() {},
  };
}
