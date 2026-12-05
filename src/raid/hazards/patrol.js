// Radar base danger: soldiers walking a loop round the bunker (src/raid/patrolAI.js).
// Seen for a moment = caught (failRaid('caught')); no shooting. They also hear
// running and loud work (gate cutting, the grinder) through 'raid:noise'.
import * as THREE from 'three';
import { currentNoise, currentVisibility, currentBodyPoints, currentHidden } from '../stealth.js';
import { createAwarenessMark } from '../guardBubble.js';
import { SPOT } from '../../data/stealth.js';
import { PATROL_TUNING as T } from '../../data/guards.js';
import { attachSound, playBuffer, isAudioReady } from '../../audio/audio.js';
import { raidBuffer } from '../sounds/raidSounds.js';
import { Patrol } from '../patrolAI.js';
import { setWatchers } from '../stealthBars.js';

// route: [{x, z}] loop. colliders: the location's shared list (walls block their sight).
export function createPatrol({ route, colliders, doors = [], scene, camera, hud, failRaid, isPlaying }) {
  let spotted = 0;
  const last = new THREE.Vector3();
  let haveLast = false;
  let caught = false;

  const patrols = Array.from({ length: T.soldiers }, (_, i) => new Patrol({
    scene, route, colliders, doors,
    startIndex: Math.floor((i * route.length) / T.soldiers), // spread round the loop
    onSpot: (level) => { spotted = Math.max(spotted, level); },
    onCaught: () => {
      if (caught) return;
      caught = true;
      hud.say('„Stój!”', 2500);
      failRaid('caught');
    },
  }));

  const onNoise = (e) => {
    if (!isPlaying()) return;
    const radius = T.noiseRadius[e.detail?.kind] * (e.detail?.scale ?? 1); // a pickup carries by its weight
    if (radius) for (const p of patrols) p.hear(camera.position, radius);
  };
  window.addEventListener('raid:noise', onNoise);
  // The HUD bars tick for the nearest soldier (stealthBars.js).
  setWatchers('patrol', () => (isPlaying() && !caught ? patrols.map((p) => p.watcher()) : []));

  return {
    update(dt) {
      if (dt <= 0) return;
      const moved = haveLast ? Math.hypot(camera.position.x - last.x, camera.position.z - last.z) : 0;
      last.copy(camera.position);
      haveLast = true;
      const speed = moved <= T.maxJump ? moved / dt : 0;
      const player = { position: camera.position, moving: speed > 0.3, running: speed > T.runSpeed, noise: currentNoise(), vis: currentVisibility(), hidden: currentHidden(), points: currentBodyPoints() ?? undefined };
      spotted = 0;
      if (isPlaying() && !caught) for (const p of patrols) p.update(dt, player);
      // A ? over a soldier's head while he's making you out, ! when he's nearly sure.
      for (const p of patrols) {
        p.mark ??= createAwarenessMark(p.model);
        p.mark.update(p.spot, p.spot >= 0.7, SPOT.markFrom);
      }

      // Boots, so you can hear them coming.
      if (!isAudioReady()) return;
      for (const p of patrols) {
        if (!p.sound) p.sound = { a: attachSound(p.model, scene, { refDistance: 3, maxDistance: 26 }), left: 0 };
        p.sound.left -= dt;
        if (p.sound.a && p.sound.left <= 0 && p.state) {
          p.sound.left = T.stepEvery;
          playBuffer(p.sound.a, raidBuffer('stepConcrete'), { volume: T.stepVolume });
        }
      }
    },
    stop() {
      window.removeEventListener('raid:noise', onNoise);
      setWatchers('patrol', null);
      for (const p of patrols) { p.sound?.a?.stop?.(); p.dispose(); }
    },
  };
}
