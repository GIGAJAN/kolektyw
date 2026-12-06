// Wires the depot office's alarm to the rest of the depot: what rings, flashes, jumps on the HAŁAS bar,
// where the guards go, and how friends take part (the host decides; a friend only sends "I opened the door" /
// "I cut wire 3" and is shown the host's picture, which rides along with the guards' snapshot).
// The state itself is officeAlarm.js; the guards' behaviour is GuardPost's 'cordon' state (guardAI.js).
import * as THREE from 'three';
import { send, onMessage, myRole } from '../net/net.js';
import { createSiren } from './depotAlarmSiren.js';
import { setNoteWire } from './officeWireNote.js';
import { ringPoints, assignRing } from './officeCordon.js';

/**
 * yard: the fence's inner rectangle (the guards' ring stays inside it). office: from createOffice().place(); substation: from createSubstation(); alarm: createOfficeAlarm().
 * here(): am I in the depot now. mirroring(): am I a friend following the host.
 */
export function createDepotAlarm({ scene, camera, office, substation, alarm, posts, navBoxes, ownNavBox, yard, here, mirroring, isPlaying, shock = () => {} }) {
  const siren = createSiren(office.beacon.hornAt, scene);

  const bang = () => {   // a gunshot-sized noise for everyone who is in the depot
    if (!here()) return;
    // The siren is not the player's noise: no HAŁAS bump, and its own kind ('siren') that only the music reacts to
    // (guards, the railway worker, bribes and soldiers all ignore it), so the alarm changes no detection value.
    window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'siren', amount: 1 } }));
  };

  // --- the guards: a ring round the office while the siren rings (and a few seconds after) ---
  function startCordon() {
    const pts = ringPoints(posts.length, navBoxes, ownNavBox, yard);
    const pick = assignRing(posts.map((p) => p.guard.position), pts);
    const door = office.entrance;   // the front door, wherever the building faces
    const nearest = posts.reduce((a, b) => (a.guard.position.distanceTo(door) <= b.guard.position.distanceTo(door) ? a : b));
    // The one nearest the door also goes in to search the rooms (the middle of the ground floor is where he starts looking).
    const mid = office.frame.toWorld(-1, 1);
    const inside = new THREE.Vector3(mid.x, 1.0, mid.z);
    posts.forEach((p, i) => p.startCordon(pts[pick[i]].point, pts[pick[i]].face, p === nearest, p === nearest ? inside : null));
  }
  alarm.on('ring', () => { bang(); if (!mirroring()) startCordon(); });
  alarm.on('release', () => { if (!mirroring()) posts.forEach((p) => p.endCordon()); });
  // a new raid (or a friend's host rolled one): the note and the tags follow the alarm's wire
  alarm.on('reroll', () => { setNoteWire(alarm.wire); substation.reset(alarm); });
  setNoteWire(alarm.wire);
  substation.reset(alarm);

  // --- what the player does ---
  const trigger = () => {
    if (mirroring()) { if (!trigger.sentAt || performance.now() - trigger.sentAt > 1000) { trigger.sentAt = performance.now(); send({ t: 'galarm' }); } return; }
    alarm.trigger('me');
  };
  // A wrong wire shocks only the one who cuts it (the bang and flash are for everyone, see update()).
  const cutWire = (i) => { if (i !== alarm.wire && !alarm.cut[i]) shock(); if (mirroring()) send({ t: 'gwire', i }); else alarm.cutWire(i); };
  office.hooks.entrance = trigger;    // F on the front door while armed
  onMessage('galarm', () => { if (myRole() === 'host') alarm.trigger('friend'); });
  onMessage('gwire', (msg) => { if (myRole() === 'host') alarm.cutWire(Number(msg.i)); });

  return {
    cutWire, trigger,
    /** Host / solo: the timers, while somebody is in the depot. */
    simulate(dt) { alarm.update(dt); },
    /** Sent with the guards' snapshot (host); applied by a friend. */
    net: () => alarm.net(),
    apply: (n) => alarm.applyNet(n),
    /** Every frame while I'm in the depot. */
    update(dt) {
      office.beacon.update(dt, alarm.ringing);
      siren.update(alarm.ringing);
      substation.update(dt, alarm, isPlaying(), () => { bang(); office.flicker(); });
      if (alarm.armed && office.zone.containsPoint(camera.position)) trigger();   // got in by some other way than the door
    },
    /** A new raid: armed again (the note and tags re-roll through the 'reroll' event). */
    reset() { siren.stop(); alarm.reset(); },
    stop() { siren.stop(); substation.clearAim(); },
  };
}
