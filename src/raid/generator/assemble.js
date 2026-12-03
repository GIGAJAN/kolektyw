// Step 2: turn a layout (layout.js) into 3D: floors, ceilings, walls with
// doorways, props, dim lamps, cables, and the yard. Returns everything the
// location needs. See src/data/generator.js for the tunable numbers.
import * as THREE from 'three';
import { GENERATOR } from '../../data/generator.js';
import { createCableModel } from '../cableModels.js';
import { generateLayout, edgeCentre } from './layout.js';
import { createMaterials, PROPS } from './props.js';
import { chooseLoot } from './cables.js';
import { createValuableModel } from '../valuableModel.js';
import { createElectronicsModel } from '../electronicsModels.js';
import { ITEMS } from '../../data/items.js';
import { buildYard } from './yard.js';
import { buildRadarYard } from './radarYard.js';
import { LOOT } from '../../data/loot.js';
import { RAID } from '../../data/raid.js';
import { HAZARDS } from '../../data/hazards.js';
import { DOORS } from '../../data/stealth.js';
import { facadeBrick, tileBoxUV, decorateRooms, decorateFacade } from '../../ui/decor/place.js'; // posters, signs, facade (#38)
import { makeGate } from '../gates.js';
import { buildFloorPatches } from './floorPatches.js';
import { makeDoor } from '../doors.js';
import { planStairRun, buildStairRun, holeAndRailing, ceilingWithHole } from './stairs.js';
// Acoustic material of floors (by template surface) and of the big props (#184, src/data/acoustics.js).
const FLOOR_ACOUSTIC = { wood: 'wood', metal: 'metal', dirt: 'soil' };
const PROP_ACOUSTIC = { wardrobe: 'wood', desk: 'wood', cabinet: 'wood', shelf: 'wood', bench: 'wood', crate: 'wood', hay: 'fabric', locker: 'metal', rack: 'metal', cableTray: 'metal', console: 'metal', fridge: 'metal', drum: 'metal', barrel: 'metal', bathtub: 'tile' };

const FLOOR_TOP = 0.02;
const DOOR_SHUT = DOORS.closedChance;

// Distance from a point to a rectangle (0 when inside).
function distToRect(px, pz, r) {
  const dx = Math.max(r.x0 - px, 0, px - r.x1);
  const dz = Math.max(r.z0 - pz, 0, pz - r.z1);
  return Math.hypot(dx, dz);
}
const overlaps = (a, b, pad) => a.x0 - pad < b.x1 && a.x1 + pad > b.x0 && a.z0 - pad < b.z1 && a.z1 + pad > b.z0;

// opts (upper floors, #149): level 0 = ground floor; level 1 reuses the ground floor's
// `layout` (same rooms and walls, like a real block of flats) with new furniture and loot,
// and `stairs` (the run planned on the ground floor) to cut the hole and put up the railing.
export function buildBuilding(rng, typeCfg, opts = {}) {
  const G = { ...GENERATOR, ...typeCfg.scale }; // a type may override room, wall and door sizes
  const { cell, wallHeight: H, wallThickness: T, doorWidth, doorHeight } = G;
  const level = opts.level ?? 0;
  const upper = level > 0, hasUpper = level < (typeCfg.floors ?? 1) - 1;
  const storey = H + 0.2; // floor to floor: the wall, plus the slab between floors
  const layout = opts.layout ?? generateLayout(rng, typeCfg);
  const { rooms, cols, rows, at } = layout;
  // Upstairs the front door is just wall (it would open onto thin air).
  const doors = upper ? new Set([...layout.doors].filter((k) => k !== layout.entranceKey)) : layout.doors;
  const M = createMaterials(typeCfg.propColour);

  const group = new THREE.Group();
  const colliders = [];
  const pickups = new Set();
  const blocked = []; // footprints of props and pillars: loot stays off them
  const hazards = { residentDoors: [], rotPatches: [], mines: [], hotRooms: [], route: [] }; // positions for src/raid/hazards/
  const gates = []; // locked grates (src/raid/gates.js)
  const vaults = []; // window sills and low fences you climb over with F (src/raid/vaults.js)
  const doorLeaves = []; // doors that open and close (src/raid/doors.js, #151)
  const hides = []; // wardrobes and lockers you can hide in (src/raid/hiding.js, #152)

  const box = (x0, x1, y0, y1, z0, z1, mat, solid = true) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0), mat);
    mesh.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    if (mat.map) tileBoxUV(mesh.geometry); // textured (brick) walls keep brick size
    group.add(mesh);
    if (solid) colliders.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1)));
    return mesh;
  };
  const rect = (room) => ({
    x0: room.c0 * cell, x1: (room.c0 + room.w) * cell,
    z0: -(room.r0 + room.d) * cell, z1: -room.r0 * cell,
  });

  // Stairs to the next floor (#149): planned on the ground floor in the entrance stairwell.
  const stairRoom = rooms[0];
  const stairs = opts.stairs ?? (hasUpper ? planStairRun({ room: stairRoom, rect, rng, T, rise: storey + FLOOR_TOP }) : null);
  if (hasUpper && !stairs) throw new Error('generator: no room for the stairs'); // try the next seed

  // Floors and ceilings, one slab per room. Upstairs the floor is solid (you walk on it),
  // with a hole over the stairs; downstairs the ceiling under it has the same hole.
  for (const room of rooms) {
    const r = rect(room), tpl = G.templates[room.tpl];
    if (upper && room === stairRoom) blocked.push(holeAndRailing(stairs, room, rect, box, M.floor(tpl.floor), M.rust, FLOOR_TOP));
    else {
      const slab = box(r.x0, r.x1, -0.2, FLOOR_TOP, r.z0, r.z1, M.floor(tpl.floor), upper);
      if (FLOOR_ACOUSTIC[tpl.surface]) slab.userData.acoustic = FLOOR_ACOUSTIC[tpl.surface]; // acoustics (#184)
    }
    if (hasUpper && room === stairRoom) ceilingWithHole(stairs, room, rect, box, M.wall(0x5f5d56), H);
    else box(r.x0, r.x1, H, H + 0.15, r.z0, r.z1, M.wall(0x5f5d56), false);
  }
  if (hasUpper) { // the steps, and keep furniture off them
    buildStairRun(stairs, box, M.concrete);
    const f = stairs.fp;
    blocked.push({ x0: f.x0 - 0.3, x1: f.x1 + 0.3, z0: f.z0 - 0.3, z1: f.z1 + 0.3 });
  }

  // Locked rooms: a dead-end room (one doorway, not the entrance) behind a padlocked
  // grate. Bolt cutters open it; the room holds extra loot (see the cable loop below).
  const [lockLo, lockHi] = typeCfg.lockedRooms ?? [0, 0];
  const lockedIds = new Set(rng.shuffle(rooms.filter((rm) => rm.id !== 0 && rm.doors.length === 1)).slice(0, rng.int(lockLo, lockHi)).map((rm) => rm.id));
  for (const id of lockedIds) {
    const d = rooms[id].doors[0];
    gates.push(makeGate({ x: d.x, z: d.z, alongX: d.key.startsWith('h'), width: doorWidth, height: doorHeight }));
  }
  for (const g of gates) { group.add(g.group); colliders.push(g.collider); }
  const gateKeys = new Set([...lockedIds].map((id) => rooms[id].doors[0].key)); // these doorways have a grate, not a door

  // Walls: one piece for every cell edge that has a different room (or the
  // outside) on each side; a gap with a lintel above where there is a doorway.
  const roomStyle = (a, b) => {
    if (a < 0 || b < 0) return typeCfg.outside === 'concrete' ? M.concrete : facadeBrick(); // outside wall
    return M.wall(G.templates[rooms[a].tpl].wall);
  };
  const W = G.window;
  const frameMat = new THREE.MeshStandardMaterial({ color: 0x5a4632, roughness: 1 }); // old window frame wood
  const hitMat = new THREE.MeshBasicMaterial({ visible: false });
  const WT = hasUpper ? storey : H; // with a floor above, walls reach up to its slab (no gap between floors)
  const doorMat = new THREE.MeshStandardMaterial({ color: typeCfg.doorSteel ? 0x4a4f3f : 0x5a4632, roughness: 0.9, metalness: typeCfg.doorSteel ? 0.4 : 0 });
  const wallPiece = (alongX, lo, hi, fixed, mat, door, win = false, key = '') => {
    const make = (a, b, y0, y1, solid = true, m = mat) => {
      if (b - a < 0.001) return;
      if (alongX) return box(a, b, y0, y1, fixed - T / 2, fixed + T / 2, m, solid);
      return box(fixed - T / 2, fixed + T / 2, y0, y1, a, b, m, solid);
    };
    lo -= T / 2; hi += T / 2;
    if (win) { // a glassless window: wall below the sill and above the opening
      const mid = (lo + hi) / 2, w0 = mid - W.width / 2, w1 = mid + W.width / 2;
      make(lo, w0, 0, WT);
      make(w1, hi, 0, WT);
      make(w0, w1, 0, W.sill);
      const sill = colliders[colliders.length - 1]; // the low bit of wall you climb over
      make(w0, w1, W.top, WT);
      make(w0, w1, W.sill, W.sill + 0.05, false, frameMat); // sill board
      for (const x of [w0 + 0.03, w1 - 0.03]) make(x - 0.03, x + 0.03, W.sill, W.top, false, frameMat); // frame sides
      const hit = make(w0, w1, W.sill, W.top, false, hitMat); // what you aim at
      hit.scale.set(alongX ? 1 : 3, 1, alongX ? 3 : 1); // thicker than the wall, easy to aim at from either side
      vaults.push({ hit, box: sill.clone(), text: 'Przejdź przez okno' });
      // Keep furniture away from it, inside and out, so there's room to climb.
      blocked.push(alongX ? { x0: w0, x1: w1, z0: fixed - 1.2, z1: fixed + 1.2 } : { x0: fixed - 1.2, x1: fixed + 1.2, z0: w0, z1: w1 });
      return;
    }
    if (!door) return make(lo, hi, 0, WT);
    const mid = (lo + hi) / 2;
    make(lo, mid - doorWidth / 2, 0, WT);
    make(mid + doorWidth / 2, hi, 0, WT);
    make(mid - doorWidth / 2, mid + doorWidth / 2, doorHeight, WT); // lintel: above head height, doesn't block
    if (!gateKeys.has(key)) { // a door leaf in the doorway, some shut, some left open
      const d = makeDoor({ alongX, mid, fixed, width: doorWidth, height: doorHeight, T, mat: doorMat, steel: !!typeCfg.doorSteel, open: !rng.chance(DOOR_SHUT) });
      group.add(d.group);
      colliders.push(d.collider);
      doorLeaves.push(d);
    }
  };
  // A window only in an outside wall, never into a locked room (that would skip the padlock).
  const windowHere = (a, b) => (a < 0) !== (b < 0) && !lockedIds.has(a < 0 ? b : a) && rng.chance(typeCfg.windowChance ?? 0);
  for (let L = 0; L <= rows; L++) {
    for (let c = 0; c < cols; c++) {
      const a = at(c, L - 1), b = at(c, L);
      if (a === b) continue;
      const door = doors.has(`h:${c}:${L}`);
      wallPiece(true, c * cell, (c + 1) * cell, -L * cell, roomStyle(a, b), door, !door && windowHere(a, b), `h:${c}:${L}`);
    }
  }
  for (let K = 0; K <= cols; K++) {
    for (let r = 0; r < rows; r++) {
      const a = at(K - 1, r), b = at(K, r);
      if (a === b) continue;
      const door = doors.has(`v:${K}:${r}`);
      wallPiece(false, -(r + 1) * cell, -r * cell, K * cell, roomStyle(a, b), door, !door && windowHere(a, b), `v:${K}:${r}`);
    }
  }

  // Props along the walls, away from doorways, never on top of each other.
  const surfaces = new Map(); // room id -> flat tops where a cable can lie
  const placeProp = (room, id) => {
    const r = rect(room);
    for (let attempt = 0; attempt < 14; attempt++) {
      const p = PROPS[id](rng, M);
      if (PROP_ACOUSTIC[id]) p.group.userData.acoustic = PROP_ACOUSTIC[id]; // acoustics (#184)
      const side = rng.int(0, 3);
      const o = T / 2 + p.d / 2 + 0.02;
      let cx, cz, rot, ex, ez;
      if (side < 2) { // north / south wall: slide along x
        const lo = r.x0 + 0.4 + p.w / 2, hi = r.x1 - 0.4 - p.w / 2;
        if (hi < lo) continue;
        cx = rng.range(lo, hi);
        cz = side === 0 ? r.z0 + o : r.z1 - o;
        rot = side === 0 ? 0 : Math.PI;
        ex = p.w; ez = p.d;
      } else { // west / east wall: slide along z
        const lo = r.z0 + 0.4 + p.w / 2, hi = r.z1 - 0.4 - p.w / 2;
        if (hi < lo) continue;
        cz = rng.range(lo, hi);
        cx = side === 2 ? r.x0 + o : r.x1 - o;
        rot = side === 2 ? Math.PI / 2 : -Math.PI / 2;
        ex = p.d; ez = p.w;
      }
      const fp = { x0: cx - ex / 2, x1: cx + ex / 2, z0: cz - ez / 2, z1: cz + ez / 2 };
      if (room.doors.some((d) => distToRect(d.x, d.z, fp) < G.doorClear)) continue;
      if (blocked.some((b) => overlaps(fp, b, G.propGap))) continue;
      p.group.position.set(cx, FLOOR_TOP, cz);
      p.group.rotation.y = rot;
      group.add(p.group);
      blocked.push(fp);
      if (p.tag === 'resident') hazards.residentDoors.push({ x: cx, z: cz });
      if (p.hide) { // inside and out in building coordinates
        p.group.updateMatrix();
        hides.push({ hit: p.hide.hit, text: p.hide.text, inside: p.hide.inside.clone().applyMatrix4(p.group.matrix), out: p.hide.out.clone().applyMatrix4(p.group.matrix) });
      }
      if (p.solid) colliders.push(new THREE.Box3(new THREE.Vector3(fp.x0, 0, fp.z0), new THREE.Vector3(fp.x1, p.h, fp.z1)));
      if (p.top) surfaces.get(room.id).push({ x: cx, z: cz, y: FLOOR_TOP + p.h });
      return p;
    }
    return false;
  };

  for (const room of rooms) {
    const tpl = G.templates[room.tpl];
    surfaces.set(room.id, []);
    // Hall pillars where four cells of the same hall meet.
    if (room.tpl === 'hall') {
      for (let K = room.c0 + 1; K < room.c0 + room.w; K++) {
        for (let L = room.r0 + 1; L < room.r0 + room.d; L++) {
          const x = K * cell, z = -L * cell, s = 0.25;
          box(x - s, x + s, 0, H, z - s, z + s, M.concrete);
          blocked.push({ x0: x - s, x1: x + s, z0: z - s, z1: z + s });
        }
      }
    }
    // Rows of relay racks across the room, with open ends to walk round.
    if (tpl.rackRows) {
      for (let L = room.r0 + 1; L < room.r0 + room.d; L++) {
        const z = -L * cell, r = rect(room);
        for (let x = r.x0 + 1.8; x + 0.9 <= r.x1 - 1.8 + 0.001; x += 1.0) {
          const p = PROPS.rack(rng, M);
          p.group.position.set(x + 0.45, FLOOR_TOP, z);
          group.add(p.group);
          const fp = { x0: x, x1: x + 0.9, z0: z - 0.25, z1: z + 0.25 };
          blocked.push(fp);
          colliders.push(new THREE.Box3(new THREE.Vector3(fp.x0, 0, fp.z0), new THREE.Vector3(fp.x1, p.h, fp.z1)));
        }
      }
    }
    if (tpl.hot) hazards.hotRooms.push(rect(room)); // radiation (hazards/radiation.js)
    if (tpl.requires && !(hasUpper && room === stairRoom)) placeProp(room, tpl.requires); // upstairs: the old blocked-off run goes further up
    const n = Math.round(room.w * room.d * tpl.propsPerCell * typeCfg.propDensity * rng.range(0.6, 1.4));
    for (let i = 0; i < n; i++) placeProp(room, rng.weighted(tpl.props));
  }

  // At least a couple of places to hide on every floor (#152): a wardrobe in a flat, a locker elsewhere.
  for (const kind of [typeCfg.hideProp ?? 'locker', 'locker']) { // a narrow locker fits where a wardrobe doesn't
    for (const room of rng.shuffle(rooms.slice(1))) {
      if (hides.length >= G.minHides) break;
      if (!lockedIds.has(room.id)) placeProp(room, kind);
    }
  }

  // One fuse box on a wall in some room (not the entrance): cutting the power makes live cables safe.
  let fuseBox = null;
  if (!upper) for (const room of rng.shuffle(rooms.slice(1).filter((rm) => !lockedIds.has(rm.id)))) { // never behind a lock
    const placed = placeProp(room, 'fuseBox');
    if (placed) { fuseBox = placed.group; break; }
  }

  // Cables: on the floor away from doorways and props, sometimes on a crate or desk.
  const placedCables = [];
  const liveChance = RAID.live.chanceByTier[LOOT.types[typeCfg.loot].tier] ?? 0;
  for (const room of rooms) {
    const r = rect(room);
    const found = chooseLoot(rng, typeCfg.loot, room.tpl);
    if (lockedIds.has(room.id)) found.push(...chooseLoot(rng, typeCfg.loot, room.tpl), ...chooseLoot(rng, typeCfg.loot, room.tpl)); // the reward for the cutters
    for (const id of found) {
      for (let attempt = 0; attempt < 25; attempt++) {
        let x, z, y = FLOOR_TOP;
        const tops = surfaces.get(room.id);
        if (tops.length && rng.chance(0.3)) {
          const s = rng.pick(tops);
          x = s.x; z = s.z; y = s.y;
        } else {
          x = rng.range(r.x0 + 0.9, r.x1 - 0.9);
          z = rng.range(r.z0 + 0.9, r.z1 - 0.9);
          const spot = { x0: x, x1: x, z0: z, z1: z };
          if (room.doors.some((d) => Math.hypot(d.x - x, d.z - z) < G.doorClear)) continue;
          if (blocked.some((b) => overlaps(spot, b, 0.5))) continue;
        }
        if (placedCables.some((q) => Math.hypot(q.x - x, q.z - z) < 0.8)) continue;
        const kind = ITEMS[id].kind;
        const model = kind === 'cable' ? createCableModel(id) : kind === 'electronics' ? createElectronicsModel(id) : createValuableModel(id);
        model.position.set(x, y, z);
        model.rotation.y = rng.range(0, Math.PI * 2);
        // Some cables still carry current (see src/raid/hazards/live.js).
        if (ITEMS[id].kind === 'cable' && rng.chance(liveChance)) model.userData.live = true;
        group.add(model);
        pickups.add(model);
        placedCables.push({ x, z });
        break;
      }
    }
  }

  // Rotten floor patches (telephone exchange): visible dark squares, never in the
  // entrance room, near a doorway, on a prop or on a cable you could want to reach.
  if (typeCfg.hazards?.rotFloor) {
    const S = HAZARDS.rotFloor.size;
    const rotMat = new THREE.MeshStandardMaterial({ color: HAZARDS.rotFloor.colour, roughness: 1 });
    for (const room of rooms.slice(1)) {
      const range = G.templates[room.tpl].rot;
      if (!range) continue;
      const r = rect(room), n = rng.int(range[0], range[1]);
      for (let i = 0, tries = 0; i < n && tries < 30; tries++) {
        const x = rng.range(r.x0 + 0.5 + S / 2, r.x1 - 0.5 - S / 2), z = rng.range(r.z0 + 0.5 + S / 2, r.z1 - 0.5 - S / 2);
        const patch = { x0: x - S / 2, x1: x + S / 2, z0: z - S / 2, z1: z + S / 2 };
        if (room.doors.some((d) => distToRect(d.x, d.z, patch) < G.doorClear + 0.4)) continue;
        if (blocked.some((b) => overlaps(patch, b, 0.2))) continue;
        if (placedCables.some((q) => distToRect(q.x, q.z, patch) < 0.6)) continue;
        if (hazards.rotPatches.some((q) => overlaps(patch, q, 0.8))) continue;
        box(patch.x0, patch.x1, FLOOR_TOP, FLOOR_TOP + 0.015, patch.z0, patch.z1, rotMat, false);
        // Two broken planks lying across it, so it reads as "wrong" and not as a shadow.
        for (const dz of [-0.35, 0.3]) box(patch.x0 + 0.1, patch.x1 - 0.1, FLOOR_TOP + 0.015, FLOOR_TOP + 0.04, z + dz - 0.08, z + dz + 0.08, M.rust, false);
        blocked.push(patch);
        hazards.rotPatches.push(patch);
        i++;
      }
    }
  }

  // Glass and puddles on the floor, and which floor is where (for footsteps, #145).
  const surfaceAt = upper ? null : buildFloorPatches({ group, rng, rooms, rect, G, blocked, yardSurface: typeCfg.yardSurface ?? 'dirt' });

  // Dim ceiling lamps. Always exactly G.lights of them (unused ones are off),
  // so the number of lights never changes between buildings.
  const lamps = [];
  const lit = [rooms[0], ...rng.shuffle(rooms.slice(1)).filter((rm) => rng.chance(G.templates[rm.tpl].lit))];
  const tubeMat = opts.tubeMat ?? new THREE.MeshBasicMaterial({ color: 0xe8f0ff }); // goes dark when the power is cut (shared by all floors)
  for (let i = 0; i < G.lights; i++) {
    const light = new THREE.PointLight(0xdfe8ff, 0, 10, 1.5);
    const room = lit[i];
    if (room) {
      const r = rect(room), x = (r.x0 + r.x1) / 2, z = (r.z0 + r.z1) / 2;
      light.position.set(x, H - 0.3, z);
      light.intensity = G.lightIntensity * (typeCfg.lightScale ?? 1);
      const tube = new THREE.Mesh(new THREE.BoxGeometry(1.2, 0.05, 0.08), tubeMat);
      tube.position.set(x, H - 0.05, z);
      group.add(tube);
    } else light.position.set(0, H - 0.3, 0);
    group.add(light);
    lamps.push({ light, base: light.intensity, phase: rng.range(0, 100) });
  }

  // Yard around the building, with your car in front of the entrance.
  let minC = cols, maxC = 0, maxR = 0;
  for (const rm of rooms) {
    minC = Math.min(minC, rm.c0); maxC = Math.max(maxC, rm.c0 + rm.w); maxR = Math.max(maxR, rm.r0 + rm.d);
  }
  const doorX = edgeCentre(layout.entranceKey, cell).x;
  const m = typeCfg.radar?.margin ?? G.yardMargin;
  const bounds = { minX: minC * cell - m, maxX: maxC * cell + m, northZ: -maxR * cell - m };
  const yard = upper ? null : typeCfg.radar
    ? buildRadarYard({ group, colliders, gates, rng, doorX, bounds, cfg: typeCfg.radar })
    : buildYard({ group, colliders, rng, doorX, bounds, vaults });
  if (yard?.mines) { hazards.mines = yard.mines; hazards.route = yard.route; }

  decorateRooms({ group, rng, rooms, rect, blocked, T });
  if (!upper) decorateFacade({ group, rooms, rect, doorX, H, T, type: typeCfg.type });

  return { group, colliders, pickups, lamps, yard, hazards, gates, fuseBox, tubeMat, surfaceAt, vaults, doors: doorLeaves, hides, layout, stairs, storey, roomCount: rooms.length };
}
