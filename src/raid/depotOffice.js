// The depot's administration office ("kontora"): a typical Soviet 1960s-70s two-storey building of
// grey silicate brick with a flat tar-paper roof, regular windows, a concrete canopy over the door,
// a sodium lamp, and green-painted lower walls inside. Ground floor: entrance hall, corridor, accounts
// office with a safe, canteen, toilet. Upper floor: waiting hall with a sofa, manager's office, meeting
// room. A rusty fire-escape ladder on the east wall climbs to the roof.
//
// Built in its own local frame (x across 8 m, z along 12 m, the door in the +z wall);
// place(x, z) puts it in the world and hands out what depot.js needs: colliders, sight and
// steering boxes, the roof ladder, loot spots and an update for the lamp.
// No light is added: the lamp is a glowing bowl with additive pools (every real light slows every shader).
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { OFFICE_ALARM } from '../data/officeAlarm.js';
import { rng } from './depotTextures.js';
import { buildShell } from './depotOfficeShell.js';
import { WINDOWS, buildWindow } from './depotOfficeWindows.js';
import { buildOutside } from './depotOfficeOutside.js';
import { buildGroundRooms, buildUpperRooms } from './depotOfficeRooms.js';
import { buildOfficeDoors } from './depotOfficeDoors.js';
import { buildBeacon } from './depotOfficeBeacon.js';
import { wireNoteTexture } from './officeWireNote.js';

const Z = OFFICE_ALARM.zone;

export function createOffice(seed = 1968) {
  const group = new THREE.Group();
  const solids = [];
  const ctx = {
    group,
    floors: new THREE.Group(), hard: new THREE.Group(), stairs: new THREE.Group(), steps: new THREE.Group(),
    solid: (x0, x1, y0, y1, z0, z1) => solids.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1))),
    loot: [], update: null, ladder: null,
    doors: [], hooks: {}, beacon: null, flicker: null,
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
    group, colliders: [], sightBoxes: [], navBox: null, ladders: [], lootSpots: [],
    doors: ctx.doors, hooks: ctx.hooks, beacon: ctx.beacon, flicker: () => ctx.flicker?.(),
    update: (dt) => ctx.update?.(dt),
    place(x, z) {
      group.position.set(x, 0, z);
      group.updateMatrixWorld(true);
      const off = new THREE.Vector3(x, 0, z);
      api.colliders = solids.map((b) => b.clone().translate(off));
      for (const d of ctx.doors) { d.closed.translate(off); if (!d.collider.isEmpty()) d.collider.copy(d.closed); }   // doors are built in the local frame too
      api.zone = new THREE.Box3(new THREE.Vector3(x + Z.x0, Z.y0, z + Z.z0), new THREE.Vector3(x + Z.x1, Z.y1, z + Z.z1));   // the alarm's "inside" zone
      // Outside, the building, its canopy and steps and the ladder are one block to walk round; nobody sees through it.
      api.navBox = { x0: x - O.W / 2 - 0.6, z0: z - O.D / 2 - 0.2, x1: x + O.W / 2 + 0.6, z1: z + O.D / 2 + 1.9 };
      api.sightBoxes = [{ x0: x - O.W / 2, z0: z - O.D / 2, x1: x + O.W / 2, z1: z + O.D / 2 }];
      api.ladders = [{
        hit: ctx.ladder.hit, top: ctx.ladder.top,
        base: group.localToWorld(ctx.ladder.base.clone()), exit: group.localToWorld(ctx.ladder.exit.clone()),
      }];
      api.lootSpots = ctx.loot.map(([lx, ly, lz, turn]) => [x + lx, ly, z + lz, turn]);
      return api;
    },
  };
  return api;
}
