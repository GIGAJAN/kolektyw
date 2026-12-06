// Panel block danger: residents behind their doors. Running (and cutting cable
// ends) near a resident door raises their unease (no bar: you hear it, see the lines below). At the first mark someone
// shouts; at the top they "call the militia" and you have a few seconds to go
// quiet before you are caught. Data: src/data/hazards.js
import * as THREE from 'three';
import { currentNoise } from '../stealth.js';
import { HAZARDS } from '../../data/hazards.js';
import { playUI } from '../../audio/audio.js';
import { raidBuffer } from '../sounds/raidSounds.js';

const H = HAZARDS.residents;

// doors: [{x, z}] world positions of resident doors. Returns { update(dt), stop() }.
export function createResidents({ doors, camera, scene, hud, failRaid, isPlaying }) {
  let noise = 0;
  let warned = false;
  let countdown = null; // seconds left once the militia is called
  const last = new THREE.Vector3();
  let haveLast = false;

  // 1 right at a door, 0 beyond the hearing radius.
  const closeness = () => {
    let best = 0;
    for (const d of doors) best = Math.max(best, 1 - Math.hypot(d.x - camera.position.x, d.z - camera.position.z) / H.hearRadius);
    return Math.max(0, best);
  };

  // pickup.js tells us when you cut a cable end; live.js when the fuse box is thrown.
  const onNoise = (e) => {
    if (!isPlaying()) return;
    if (e.detail?.kind === 'cut') noise = Math.min(1.2, noise + H.cutGain * closeness());
    else if (e.detail?.kind === 'grinder') noise = Math.min(1.2, noise + H.grinderGain * closeness());
    else if (e.detail?.kind === 'tear') noise = Math.min(1.2, noise + H.tearGain * closeness());
    else if (e.detail?.kind === 'door') noise = Math.min(1.2, noise + H.doorGain * closeness());
    else if (e.detail?.kind === 'gate') noise = Math.min(1.2, noise + H.gateGain * closeness());
    // The fuse box clunk (hazards/live.js) is heard through the whole block.
    else if (e.detail?.kind === 'breaker') noise = Math.min(1.2, noise + H.breakerGain);
  };
  window.addEventListener('raid:noise', onNoise);

  return {
    update(dt) {
      if (dt <= 0) return;
      const moved = haveLast ? Math.hypot(camera.position.x - last.x, camera.position.z - last.z) : 0;
      last.copy(camera.position);
      haveLast = true;
      if (!isPlaying()) return;

      const speed = moved <= H.maxJump ? moved / dt : 0;
      // Running, or the thump of landing a jump, carries through the doors; sneaking doesn't.
      const loud = Math.max(speed > H.runSpeed ? 1 : 0, currentNoise() > 0.6 ? currentNoise() : 0);
      if (loud > 0) noise += H.runGain * loud * closeness() * dt;
      noise = Math.max(0, Math.min(1.2, noise - H.decay * dt));
      window.dispatchEvent(new CustomEvent('raid:tension', { detail: { source: 'residents', level: Math.min(1, noise) } })); // the score listens

      if (countdown === null) {
        if (noise >= H.alarmAt) {
          countdown = H.countdown;
          playUI(raidBuffer('creak'), { volume: 0.6, scene });
          hud.say('Zza drzwi: „Dzwonię na milicję!”', 0);
        } else if (noise >= H.warnAt && !warned) {
          warned = true;
          hud.say('Zza drzwi: „Kto tam łazi?! Cicho!”');
        } else if (noise < H.calmBelow) warned = false;
      } else if (noise < H.calmBelow) {
        countdown = null;
        hud.say('Cisza za drzwiami.', 2200);
      } else {
        countdown -= dt;
        if (countdown <= 0) { countdown = null; hud.say(''); failRaid('residents'); }
      }
    },
    stop() {
      window.removeEventListener('raid:noise', onNoise);
    },
  };
}
