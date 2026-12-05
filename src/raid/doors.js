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
import { createKeyhole } from './keyhole.js';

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

// others(): friends' feet positions in this place, as [{ x, y, z }] (y = feet), so a door never shuts round them.
// sync: { mirroring(), request(i, want, quiet), announce(i, want, quiet) } (doorSync.js), or null when offline:
// the host decides, a friend only asks (a friend who is alone in the depot just uses his own doors).
export function createDoors({ camera, player, isPlaying, others = null, sync = null }) {
  let doors = [];
  let leaves = [];   // the leaf meshes, listed once (the aim check runs every frame)
  let aimed = null;
  let shown = '';    // the prompt text on screen
  let hold = null;   // F is down, crouched at a shut door: { door, timer } (tap = open, hold = peek, #263)
  const keyhole = createKeyhole({ camera, player });
  const MAX_WANT = Math.PI / 2 * 0.95;

  function setAim(next) {
    const text = !next || keyhole.active ? '' : `[${CONTROLS.use.label}] ${next.open ? 'Zamknij drzwi' : player.isCrouching?.() ? 'Otwórz drzwi · przytrzymaj: zajrzyj' : 'Otwórz drzwi'}`;
    if (next === aimed && text === shown) return;
    showPrompt(text);
    shown = text;
    aimed = next;
  }

  // Is a body (feet at fy, x, z) standing in the doorway?
  function inDoorway(c, x, fy, z) {
    const r = 0.4;
    return x + r > c.min.x && x - r < c.max.x && z + r > c.min.z && z - r < c.max.z && fy + 1.7 > c.min.y && fy < c.max.y;
  }
  // Me (the camera is at eye height, 1.7 m above the feet) or any friend here.
  function occupied(c) {
    const p = camera.position;
    if (inDoorway(c, p.x, p.y - 1.7, p.z)) return true;
    const list = others?.();   // (only asked when a door is about to shut: the list is built then, not every frame)
    if (list) for (const f of list) if (inDoorway(c, f.x, f.y, f.z)) return true;
    return false;
  }

  // Which way the leaf swings, away from whoever stands at (x, z).
  // (a door of a turned building, like the depot office, is judged in the building's own frame: door.frame, officeFrame.js)
  function swingFor(door, x, z) {
    const me = door.frame ? door.frame.toLocal(x, z) : { x, z };
    const at = door.frame ? door.frame.toLocal(door.at.x, door.at.z) : door.at;
    const mySide = door.alongX ? Math.sign(me.z - at.z) : Math.sign(me.x - at.x);
    const sign = (door.alongX ? (mySide > 0 ? 1 : -1) : (mySide > 0 ? -1 : 1)) * (door.flip ? -1 : 1);   // (hinged on the other side: the other way round)
    return sign * MAX_WANT;
  }

  // World direction from my side of a shut door to its far side (door.frame: turned buildings, see swingFor).
  function farDir(door, x, z) {
    const me = door.frame ? door.frame.toLocal(x, z) : { x, z };
    const at = door.frame ? door.frame.toLocal(door.at.x, door.at.z) : door.at;
    const side = (door.alongX ? Math.sign(me.z - at.z) : Math.sign(me.x - at.x)) || 1;
    const lx = door.alongX ? 0 : -side, lz = door.alongX ? -side : 0;
    if (!door.frame) return { x: lx, z: lz };
    const o = door.frame.toWorld(0, 0), p = door.frame.toWorld(lx, lz);
    return { x: p.x - o.x, z: p.z - o.z };
  }
  function cancelHold() { if (hold) { clearTimeout(hold.timer); hold = null; } }

  // Put a door where it should go: want 0 = shut, else the signed angle it swings to.
  // sound: the creak for me; noise: the soldiers hear it (only the host's guards run).
  function setDoor(door, want, quiet, sound, noise) {
    if (want !== 0 && keyhole.door === door) keyhole.end();   // opened under your eye (a guard, a friend): the peek is over
    door.open = want !== 0;
    door.want = want;
    if (door.open) door.collider.makeEmpty(); // passable as soon as it moves
    door.speed = quiet ? DOORS.slowSpeed : DOORS.speed;
    if (sound) playUI(raidBuffer(door.steel ? 'doorCreakSteel' : 'doorCreak'), { volume: quiet ? 0.25 : 0.7, rate: quiet ? 0.7 : 1 });
    if (noise && !quiet) window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'door', at: door.at.clone() } }));
  }

  function toggle(door) {
    const quiet = !!player.isCrouching?.();
    let want;
    if (door.open) {
      // Not onto yourself: step out of the doorway first (a friend in it is waited for, see update).
      const p = camera.position;
      if (inDoorway(door.closed, p.x, p.y - 1.7, p.z)) return;
      want = 0;
    } else {
      want = swingFor(door, camera.position.x, camera.position.z);
    }
    const i = doors.indexOf(door);
    if (sync?.mirroring() && i >= 0) sync.request(i, want, quiet);   // a friend: the host decides, his answer comes back to everyone
    else { setDoor(door, want, quiet, true, true); if (i >= 0) sync?.announce(i, want, quiet); }
    door.onUse?.(door);
    window.dispatchEvent(new CustomEvent('player:door')); // the left hand reaches for the handle (#264)
  }

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !aimed || !isPlaying() || keyhole.active) return;
    if (player.isCrouching?.() && !aimed.open && !hold) {
      // Crouched at a shut door: a tap opens it (on release), a hold looks through the keyhole.
      const door = aimed;
      hold = { door, timer: setTimeout(() => {
        hold = null;
        if (!door.open && isPlaying()) { keyhole.begin(door, farDir(door, camera.position.x, camera.position.z)); setAim(null); }
      }, DOORS.peekHold * 1000) };
      return;
    }
    toggle(aimed);
    setAim(null);
  });
  window.addEventListener('keyup', (e) => {
    if (e.code !== CONTROLS.use.code) return;
    if (keyhole.active) { keyhole.end(); return; }
    if (hold) { const { door } = hold; cancelHold(); if (isPlaying()) { toggle(door); setAim(null); } }
  });
  window.addEventListener('blur', () => { cancelHold(); keyhole.end(); });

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
      cancelHold(); keyhole.end();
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
          if (occupied(d.closed)) { d.angle = 0.02; continue; }   // (a hair open: tried again next frame)
          d.collider.copy(d.closed);
          playUI(raidBuffer(d.steel ? 'doorShutSteel' : 'doorShut'), { volume: d.speed < DOORS.speed ? 0.2 : 0.6 });
        }
      }
      keyhole.update();
      if (!isPlaying()) { cancelHold(); keyhole.end(); }
      if (!isPlaying() || keyhole.active || player.isClimbing?.() || player.isVaulting?.() || !doors.length) return setAim(null);
      ray.setFromCamera(CENTER, camera);
      ray.far = 2;
      const hits = ray.intersectObjects(leaves, false);
      setAim(hits.length ? doors.find((d) => d.leaf === hits[0].object) : null);
    },
    reset() { cancelHold(); keyhole.end(); setAim(null); },
    /**
     * A guard opens a shut door, swinging away from him (x, z: where he stands), the way a player's F does: the same creak
     * (if I am near), the same sync to friends, sight opens up. No onUse (the office alarm: guards have the key) and no
     * door noise (he must not hear himself). Only the host's guards run, so a friend's computer never calls this.
     */
    guardOpen(door, x, z) {
      if (door.open || sync?.mirroring()) return;
      const want = swingFor(door, x, z);
      const i = doors.indexOf(door);
      const near = isPlaying() && Math.hypot(camera.position.x - door.at.x, camera.position.z - door.at.z) < 25;
      setDoor(door, want, false, near, false);
      if (i >= 0) sync?.announce(i, want, false);
    },
    /** The host's order for door i (or, on the host, a friend's request): everyone ends up the same. */
    remote(i, want, quiet, asHost) {
      const d = doors[i];
      want = Number(want);
      if (!d || !Number.isFinite(want) || Math.abs(want) > MAX_WANT + 1e-6 || want === d.want) return;
      setDoor(d, want, !!quiet, isPlaying(), asHost);
      if (asHost) { sync?.announce(i, want, !!quiet); d.onUse?.(d); }   // a friend opening the office door sets the alarm off on the host
    },
    /** Every door's target, to ride along with the host's snapshot (also how a restore reaches friends). */
    net() { return doors.map((d) => d.want); },
    /** instant: jump straight to the host's state (no swing, no creak), e.g. the first snapshot after arriving. */
    applyNet(list, instant = false) {
      if (!Array.isArray(list)) return;
      for (let i = 0; i < doors.length && i < list.length; i++) {
        const w = Number(list[i]);
        if (Number.isFinite(w) && Math.abs(w) <= MAX_WANT + 1e-6 && w !== doors[i].want) {
          const d = doors[i];
          setDoor(d, w, false, false, false);
          if (instant) {   // same end state as restore(), just with the host's angle
            d.angle = w; d.speed = 1;
            d.group.rotation.y = d.group.userData.baseY + w;
            if (w === 0) d.collider.copy(d.closed); else d.collider.makeEmpty();
          }
        }
      }
    },
  };
}
