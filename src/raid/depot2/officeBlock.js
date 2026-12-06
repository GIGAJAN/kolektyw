// The works office and the substation of the new depot (#314): the old depot's real kantor (two floors, rooms, doors,
// roof ladder, flasher) and its transformer hut with the alarm's wires, placed at P.office / P.substation.
// Everything is baked into a few meshes and switched off when you are further than PERF.zoneRange from it.
import * as THREE from 'three';
import { createOffice } from '../depotOffice.js';
import { createSubstation } from '../depotSubstation.js';
import { createDoors } from '../doors.js';
import { createLadders } from '../ladders.js';
import { mergeStatic } from '../mergeStatic.js';
import { createDepot2Alarm } from './alarm.js';
import { PLACES as P, PERF } from '../../data/depot2.js';

// The office's entrance (its local +z) faces east, towards the works road at x -45; a quarter turn about y (officeFrame.js).
const OFFICE_TURN = Math.PI / 2;

export function createOfficeBlock({ scene, colliders, camera, player, isPlaying, here }) {
  const holder = new THREE.Group();
  holder.name = 'officeBlock';
  scene.add(holder);

  const office = createOffice().place(P.office.x, P.office.z, OFFICE_TURN);
  holder.add(office.group);
  colliders.push(...office.colliders);

  // The hut stands where the plan puts it; no cable to the office wall (the office is 14 m away here, see depotSubstation.js).
  let alarm = null;
  const substation = createSubstation({ camera, scene, isPlaying, at: P.substation, cable: false, onCut: (i) => alarm.cutWire(i) });
  holder.add(substation.group);
  colliders.push(...substation.colliders);

  alarm = createDepot2Alarm({ scene, camera, office, substation, isPlaying, here });

  // Real doors (F): the office's front door and rooms, the substation's steel door. Offline only for now (no friends' sync).
  const doors = createDoors({ camera, player, isPlaying });
  const allDoors = [...office.doors, ...substation.doors];
  doors.setItems(allDoors);
  colliders.push(...allDoors.map((d) => d.collider));

  const ladders = createLadders({ camera, player, ladders: office.ladders });

  holder.updateMatrixWorld(true);
  mergeStatic(holder, [], { cell: PERF.chunk, noCastBelow: PERF.noCastBelow });

  // The hut is a few metres from the office's south side: one switch-off rectangle for both.
  const r = { x0: P.office.x - 10, x1: P.office.x + 10, z0: P.substation.z - 4, z1: P.office.z + 8 };
  let near = true;

  return {
    group: holder, office, substation, alarm, doors, rect: r,
    /** Every frame while the player is in the depot. */
    update(dt, px, pz) {
      const dx = Math.max(r.x0 - px, 0, px - r.x1), dz = Math.max(r.z0 - pz, 0, pz - r.z1);
      near = Math.hypot(dx, dz) < PERF.zoneRange;
      holder.visible = near;
      alarm.update(dt);   // the timers and the siren run wherever you are (the siren is heard across the yard)
      if (!near) { doors.reset(); ladders.reset(); return; }
      office.update(dt);
      if (isPlaying()) { doors.update(dt); ladders.update(); } else { doors.reset(); ladders.reset(); }
    },
    reset() { alarm.reset(); doors.reset(); ladders.reset(); },
    stop() { alarm.stop(); doors.reset(); ladders.reset(); },
  };
}
