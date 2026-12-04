// Real doors (#151): look at one and press F to open or close it. A closed door
// blocks you and the soldiers' eyes; an open one doesn't. Hinges creak (a noise
// residents and soldiers hear); crouching (C) you open it slowly and quietly.
// A soldier who saw a door shut and now sees it open comes over to check
// (patrolAI.js reads `door.open` and `door.at`).
import * as THREE from 'three';
import { CONTROLS } from '../data/controls.js';
import { DOORS } from '../data/stealth.js';
import { showPrompt } from '../interact.js';
import { playUI } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';

const ray = new THREE.Raycaster();
const CENTER = new THREE.Vector2(0, 0);

// One door leaf in a doorway. alongX: the wall runs along x. mid: the doorway's centre
// along the wall, fixed: the wall line. Returns a door { group, collider, closed, open, ... }.
// Optional: flip = hinged on the far (higher) side of the doorway; lift = the leaf starts this high above the floor
// (a toilet cubicle); ajar = start open by this many radians (signed, see toggle) instead of shut or wide open;
// onUse(door) = called whenever someone opens or closes it (the depot office alarm listens at its front door).
export function makeDoor({ alongX, mid, fixed, width, height, T, mat, steel = false, open = false, flip = false, lift = 0, ajar = 0, onUse = null }) {
  const w = width - 0.06, thick = 0.05, hh = height - 0.04 - lift;
  const dir = flip ? -1 : 1;                     // the leaf runs from its hinge towards +1 (or -1 when flipped)
  const pivot = new THREE.Group(); // turns about the hinge at one side of the doorway
  const hinge = flip ? mid + width / 2 - 0.03 : mid - width / 2 + 0.03;
  if (alongX) pivot.position.set(hinge, 0, fixed);
  else { pivot.position.set(fixed, 0, hinge); pivot.rotation.y = -Math.PI / 2; }
  const leaf = new THREE.Mesh(new THREE.BoxGeometry(w, hh, thick), mat);
  leaf.position.set(dir * w / 2, lift + hh / 2, 0);
  leaf.castShadow = true;
  pivot.add(leaf);
  // A handle, so it reads as a door and not a board.
  const handle = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.03, 0.06), new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 0.6 }));
  handle.position.set(dir * (w - 0.1), Math.max(1.0, lift + 0.6), 0);
  pivot.add(handle);
  const closed = alongX
    ? new THREE.Box3(new THREE.Vector3(mid - width / 2, lift, fixed - T / 2), new THREE.Vector3(mid + width / 2, height, fixed + T / 2))
    : new THREE.Box3(new THREE.Vector3(fixed - T / 2, lift, mid - width / 2), new THREE.Vector3(fixed + T / 2, height, mid + width / 2));
  const start = ajar || (open ? dir * Math.PI / 2 * 0.95 : 0);
  const door = {
    group: pivot, leaf, closed, steel, alongX, flip, onUse,
    collider: start ? new THREE.Box3().makeEmpty() : closed.clone(),
    open: start !== 0,
    angle: start, // how far it's swung now
    want: start,  // ...and where it's going (+ or - picks the side)
    speed: 1,
    at: new THREE.Vector3(),              // the doorway's centre in the world (set on start)
  };
  pivot.rotation.order = 'YXZ';
  pivot.userData.baseY = pivot.rotation.y;
  pivot.rotation.y = pivot.userData.baseY + door.angle;
  return door;
}

export function createDoors({ camera, player, isPlaying }) {
  let doors = [];
  let leaves = [];   // the leaf meshes, listed once (the aim check runs every frame)
  let aimed = null;

  function setAim(next) {
    if (next === aimed) return;
    showPrompt(next ? `[${CONTROLS.use.label}] ${next.open ? 'Zamknij drzwi' : 'Otwórz drzwi'}` : '');
    aimed = next;
  }

  function toggle(door) {
    const quiet = player.isCrouching?.();
    if (door.open) {
      // Not onto yourself: step out of the doorway first.
      const c = door.closed, p = camera.position, r = 0.4;
      if (p.x + r > c.min.x && p.x - r < c.max.x && p.z + r > c.min.z && p.z - r < c.max.z) return;
      door.open = false;
      door.want = 0;
    } else {
      // Swing away from you: which side of the wall are you on?
      // (a door of a turned building, like the depot office, is judged in the building's own frame: door.frame, officeFrame.js)
      const me = door.frame ? door.frame.toLocal(camera.position.x, camera.position.z) : { x: camera.position.x, z: camera.position.z };
      const at = door.frame ? door.frame.toLocal(door.at.x, door.at.z) : door.at;
      const mySide = door.alongX ? Math.sign(me.z - at.z) : Math.sign(me.x - at.x);
      const sign = (door.alongX ? (mySide > 0 ? 1 : -1) : (mySide > 0 ? -1 : 1)) * (door.flip ? -1 : 1);   // (hinged on the other side: the other way round)
      door.open = true;
      door.want = sign * Math.PI / 2 * 0.95;
      door.collider.makeEmpty(); // passable as soon as it moves
    }
    door.speed = quiet ? DOORS.slowSpeed : DOORS.speed;
    playUI(raidBuffer(door.steel ? 'doorCreakSteel' : 'doorCreak'), { volume: quiet ? 0.25 : 0.7, rate: quiet ? 0.7 : 1 });
    if (!quiet) window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'door', at: door.at.clone() } }));
    door.onUse?.(door);
  }

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !aimed || !isPlaying()) return;
    toggle(aimed);
    setAim(null);
  });

  return {
    get list() { return doors; },
    setItems(list) {
      doors = list ?? [];
      leaves = doors.map((d) => d.leaf);
      for (const d of doors) {
        d.group.updateMatrixWorld(true); d.at.copy(d.closed.getCenter(new THREE.Vector3())).setY(0);
        d.startAngle = d.angle;   // remembered for restore(): how the door stood when the place was built
      }
      setAim(null);
    },
    /** A new raid: every door back to how it was built (shut, or ajar), so nothing stays open from the last one. */
    restore() {
      for (const d of doors) {
        const a = d.startAngle ?? 0;
        d.open = a !== 0; d.angle = d.want = a; d.speed = 1;
        d.group.rotation.y = d.group.userData.baseY + a;
        if (a === 0) d.collider.copy(d.closed); else d.collider.makeEmpty();
      }
      setAim(null);
    },
    update(dt) {
      for (const d of doors) {
        if (d.angle === d.want) continue;
        const step = d.speed * dt;
        d.angle = Math.abs(d.want - d.angle) <= step ? d.want : d.angle + Math.sign(d.want - d.angle) * step;
        d.group.rotation.y = d.group.userData.baseY + d.angle;
        if (d.angle === 0 && !d.open) { // shut: solid again, and the thud
          // ...but not round somebody who walked into the doorway while it swung shut: wait till he is out (else he is stuck in the wall).
          const c = d.closed, p = camera.position, r = 0.4;
          if (p.x + r > c.min.x && p.x - r < c.max.x && p.z + r > c.min.z && p.z - r < c.max.z && p.y > c.min.y && p.y - 1.7 < c.max.y) { d.angle = 0.02; continue; }   // (a hair open: tried again next frame)
          d.collider.copy(d.closed);
          playUI(raidBuffer(d.steel ? 'doorShutSteel' : 'doorShut'), { volume: d.speed < DOORS.speed ? 0.2 : 0.6 });
        }
      }
      if (!isPlaying() || player.isClimbing?.() || player.isVaulting?.() || !doors.length) return setAim(null);
      ray.setFromCamera(CENTER, camera);
      ray.far = 2;
      const hits = ray.intersectObjects(leaves, false);
      setAim(hits.length ? doors.find((d) => d.leaf === hits[0].object) : null);
    },
    reset() { setAim(null); },
  };
}
