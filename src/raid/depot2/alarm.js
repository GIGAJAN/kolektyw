// The works office's burglar alarm in the new depot (#314), without guards (those come in 3b).
// It is the old depot's alarm (officeAlarm.js: the state, depotOfficeBeacon.js: flasher, depotAlarmSiren.js: siren,
// depotSubstation.js: the cabinet with the wires) wired up the way depotAlarm.js does it, minus the guards' cordon.
//
// Entering the office (the front door, or any other way in) sets it off; cutting the right wire in the substation first
// switches it off for the rest of the raid, a wrong wire sets it off.
//
// 3b (guards): plug them in here, on the API this returns --
//   place.alarm.onRing((who) => ...)      the siren started: send the guards to the office (the old startCordon in depotAlarm.js)
//   place.alarm.onRelease(() => ...)      the siren stopped and the cordon time is over: guards back to their rounds
//   place.alarm.cordon / .ringing         read these in the guards' update
//   place.alarm.entrance                  the front door's doorstep (world), where the first guard goes
import { createOfficeAlarm } from '../officeAlarm.js';
import { createSiren } from '../depotAlarmSiren.js';
import { setNoteWire } from '../officeWireNote.js';

// isPlaying(): false while a menu is open. here(): the player is in this place (update ran lately).
export function createDepot2Alarm({ scene, camera, office, substation, isPlaying, here }) {
  const alarm = createOfficeAlarm();
  const siren = createSiren(office.beacon.hornAt, scene);

  // The siren is not the player's noise: only the music reacts to kind 'siren' (see depotAlarm.js).
  const bang = () => { if (here()) window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'siren', amount: 1 } })); };
  alarm.on('ring', bang);
  // A new raid: the wiring note and the wire tags follow the alarm's (new) wire.
  alarm.on('reroll', () => { setNoteWire(alarm.wire); substation.reset(alarm); });
  setNoteWire(alarm.wire);
  substation.reset(alarm);
  office.hooks.entrance = () => alarm.trigger('me');   // F on the front door while armed

  return {
    state: alarm,   // the whole officeAlarm.js object, for tests
    onRing: (fn) => alarm.on('ring', fn),
    onQuiet: (fn) => alarm.on('quiet', fn),
    onRelease: (fn) => alarm.on('release', fn),
    isRinging: () => alarm.ringing,
    isArmed: () => alarm.armed,
    get cordon() { return alarm.cordon; },
    get ringing() { return alarm.ringing; },
    get entrance() { return office.entrance; },
    cutWire: (i) => alarm.cutWire(i),
    trigger: (who) => alarm.trigger(who),
    /** Every frame while the player is in this place. */
    update(dt) {
      alarm.update(dt);
      office.beacon.update(dt, alarm.ringing);
      siren.update(alarm.ringing);
      substation.update(dt, alarm, isPlaying(), () => { bang(); office.flicker(); });
      if (alarm.armed && office.zone.containsPoint(camera.position)) alarm.trigger('me');   // got in some other way than the door
    },
    /** A new raid: armed again, new wire, nothing cut (the reroll event redraws the note and the tags). */
    reset() { siren.stop(); alarm.reset(); },
    stop() { siren.stop(); substation.clearAim(); },
  };
}
