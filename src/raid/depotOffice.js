// The depot's administration office ("kontora"): a typical Soviet 1960s-70s two-storey building of
// grey silicate brick with a flat tar-paper roof, regular windows, a concrete canopy over the door,
// a sodium lamp, and green-painted lower walls inside. Ground floor: entrance hall, corridor, accounts
// office with a safe, canteen, toilet. Upper floor: waiting hall with a sofa, manager's office, meeting
// room. A rusty fire-escape ladder on the (local) east wall climbs to the roof.
//
// Built in its own local frame (x across 9 m, z along 14 m, the door in the +z wall);
// place(x, z, turn) puts it in the world (any quarter turn, officeFrame.js) and hands out what depot.js needs: colliders, sight and
// steering boxes, the roof ladder, loot spots and an update for the lamp.
// No light is added: the lamp is a glowing bowl with additive pools (every real light slows every shader).
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { OFFICE_ALARM } from '../data/officeAlarm.js';
import { rng } from './depotTextures.js';
import { buildShell, LV } from './depotOfficeShell.js';
import { WINDOWS, buildWindow, paneBox } from './depotOfficeWindows.js';
import { attachPanes, paneK } from './glass.js';
import { buildOutside } from './depotOfficeOutside.js';
import { buildGroundRooms, buildUpperRooms } from './depotOfficeRooms.js';
import { buildOfficeDoors } from './depotOfficeDoors.js';
import { buildBeacon } from './depotOfficeBeacon.js';
import { wireNoteTexture } from './officeWireNote.js';
import { makeFrame } from './officeFrame.js';

const Z = OFFICE_ALARM.zone;

export function createOffice(seed = 1968) {
  const group = new THREE.Group();
  const solids = [];
  const ctx = {
    group,
    floors: new THREE.Group(), hard: new THREE.Group(), stairs: new THREE.Group(), steps: new THREE.Group(),
    solid: (x0, x1, y0, y1, z0, z1) => solids.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1))),
    loot: [], hides: [], update: null, ladder: null,
    doors: [], hooks: {}, beacon: null, flicker: null,
    panes: [],   // the windows' openings, filled in by buildWindow (glass.js)
  };
  // what you hear underfoot (acoustics, #184): boards inside, concrete in the entrance and toilet, steel on the ladder
  ctx.floors.userData.acoustic = 'wood';
  ctx.stairs.userData.acoustic = 'wood';
  ctx.hard.userData.acoustic = 'concrete';
  ctx.steps.userData.acoustic = 'concrete';
  group.add(ctx.floors, ctx.hard, ctx.stairs, ctx.steps);

  buildShell(ctx);
  const r = rng(seed);
  for (const w of WINDOWS) buildWindow(ctx, w, r);
  buildOutside(ctx);
  buildGroundRooms(ctx);
  buildUpperRooms(ctx);
  buildOfficeDoors(ctx);
  buildBeacon(ctx);
  // The faded wiring note on the accounts-office desk (its text is drawn by officeWireNote.js, per raid).
  const note = new THREE.Mesh(new THREE.PlaneGeometry(0.3, 0.2), new THREE.MeshLambertMaterial({ map: wireNoteTexture() }));
  note.rotation.set(-Math.PI / 2, 0, 0.35);
  note.position.set(0.95, O.F1 + 0.775, 2.62);
  note.userData.noMerge = true;     // its picture changes every raid
  group.add(note);

  const api = {
    group, colliders: [], sightBoxes: [], navBox: null, ladders: [], lootSpots: [], spots: [],
    doors: ctx.doors, hooks: ctx.hooks, beacon: ctx.beacon, flicker: () => ctx.flicker?.(),
    update: (dt) => ctx.update?.(dt),
    // x, z: where the centre stands; turn: a quarter-turn multiple (radians about y). Every local box becomes an exact world box.
    place(x, z, turn = 0) {
      const frame = makeFrame(x, z, turn);
      group.position.set(x, 0, z);
      group.rotation.y = turn;
      group.updateMatrixWorld(true);
      api.colliders = solids.map((b) => frame.box(b));
      // The windows: light, sight and sound pass through the panes (glass.js); the colliders stay solid for bodies.
      api.panes = ctx.panes.map((p) => ({ box: frame.box(paneBox(p)), k: paneK(p.gone) }));
      attachPanes(api.colliders, api.panes);
      for (const d of ctx.doors) {   // doors are built in the local frame too: their boxes turn, their swing keeps working locally (doors.js reads d.frame)
        d.closed.copy(frame.box(d.closed));
        if (!d.collider.isEmpty()) d.collider.copy(d.closed);
        d.frame = frame;
      }
      api.zone = frame.box(new THREE.Box3(new THREE.Vector3(Z.x0, Z.y0, Z.z0), new THREE.Vector3(Z.x1, Z.y1, Z.z1)));   // the alarm's "inside" zone
      // Outside, the building, its canopy and steps and the ladder are one block to walk round; nobody sees through it.
      api.navBox = frame.rect({ x0: -O.W / 2 - 0.6, z0: -O.D / 2 - 0.2, x1: O.W / 2 + 0.6, z1: O.D / 2 + 1.9 });
      // From outside you see in (and hear clearly) only through the open front door: the box is sealed (navObstacles.js blocksSight).
      api.sightBoxes = [Object.assign(frame.rect({ x0: -O.W / 2, z0: -O.D / 2, x1: O.W / 2, z1: O.D / 2 }), {
        seal: { at: frame.toWorld(0, O.D / 2), half: 1.0, roofY: LV.ROOF, seeY: LV.C1, doors: ctx.doors.filter((d) => d.onUse), panes: api.panes },
      })];
      api.ladders = [{
        hit: ctx.ladder.hit, top: ctx.ladder.top,
        base: group.localToWorld(ctx.ladder.base.clone()), exit: group.localToWorld(ctx.ladder.exit.clone()),
      }];
      api.lootSpots = ctx.loot.map(([lx, ly, lz, yaw]) => { const w = frame.toWorld(lx, lz); return [w.x, ly, w.z, yaw + turn]; });
      // The wardrobes you can hide in (hiding.js; the guards open them too when they search, guardSearch.js).
      api.spots = ctx.hides.map((h) => {
        const i = frame.toWorld(h.inside[0], h.inside[2]), o = frame.toWorld(h.out[0], h.out[2]), f = frame.toWorld(h.front[0], h.front[1]);
        return {
          hit: h.hit, look: 'slats', text: 'Schowaj się w szafie',
          inside: new THREE.Vector3(i.x, h.inside[1], i.z), out: new THREE.Vector3(o.x, h.out[1], o.z),
          front: new THREE.Vector3(f.x - frame.x, 0, f.z - frame.z),   // the side you open it from
        };
      });
      const door = frame.toWorld(0, O.D / 2);
      api.entrance = new THREE.Vector3(door.x, 0, door.z);   // the front door's doorstep, in the world
      api.frame = frame;
      return api;
    },
  };
  return api;
}
