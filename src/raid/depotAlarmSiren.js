// The office alarm's siren as a 3D sound from the loudspeaker horn on the facade (depotOfficeBeacon.js):
// the bell loops while the alarm rings and stops with it. Heard across the yard, muffled by walls like any sound.
import { attachSound, playBuffer, isAudioReady } from '../audio/audio.js';
import { OFFICE_ALARM as A } from '../data/officeAlarm.js';
import { raidBuffer } from './sounds/raidSounds.js';

export function createSiren(hornAt, scene) {
  let sound = null, on = false;
  return {
    /** Call every frame with whether the alarm is ringing. */
    update(ringing) {
      if (ringing === on) return;
      if (ringing) {
        if (!isAudioReady()) return;       // audio starts on the first click: try again next frame
        sound ??= attachSound(hornAt, scene, { refDistance: A.sirenRefDistance, maxDistance: A.sirenMaxDistance, rolloff: 1 });
        playBuffer(sound, raidBuffer('alarmBell'), { loop: true, volume: A.sirenVolume });
      } else if (sound?.isPlaying) sound.stop();
      on = ringing;
    },
    stop() { if (sound?.isPlaying) sound.stop(); on = false; },
  };
}
