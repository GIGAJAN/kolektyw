// Radar base danger: a hot room. A dosimeter ticks faster the closer you get to
// the room and the longer you stay in it; a full dose = failRaid('radiation').
// The dose falls again once you are out. Data: src/data/hazards.js
import { HAZARDS } from '../../data/hazards.js';
import { playUI } from '../../audio/audio.js';
import { raidBuffer } from '../sounds/raidSounds.js';

const H = HAZARDS.radiation;

// rooms: [{x0, x1, z0, z1}]. Returns { update(dt), stop() }.
export function createRadiation({ rooms, camera, scene, hud, failRaid, isPlaying }) {
  let dose = 0;
  let warned = false;
  let over = false;
  hud.dose(0);
  return {
    update(dt) {
      if (over || dt <= 0 || !isPlaying()) return;
      const { x, z } = camera.position;
      let away = Infinity;
      for (const r of rooms) away = Math.min(away, Math.hypot(Math.max(r.x0 - x, 0, x - r.x1), Math.max(r.z0 - z, 0, z - r.z1)));
      const inside = away === 0;
      dose = Math.max(0, Math.min(1, dose + (inside ? dt / H.doseSeconds : -dt / H.decaySeconds)));
      hud.dose(dose);

      // Clicks: random (like the real thing), more of them the hotter it is.
      const rate = inside ? H.ticksInside[0] + (H.ticksInside[1] - H.ticksInside[0]) * dose
        : away < H.nearRange ? H.ticksNear * (1 - away / H.nearRange) : 0;
      if (Math.random() < rate * dt) playUI(raidBuffer('geiger'), { volume: H.tickVolume, scene });

      if (dose >= H.warnAt && !warned) { warned = true; hud.say('Dozymetr trzeszczy jak szalony. Wynoś się z tego pokoju!'); }
      else if (dose < H.warnAt * 0.5) warned = false;
      if (dose >= 1) { over = true; hud.say(''); failRaid('radiation'); }
    },
    stop() { hud.dose(null); },
  };
}
