// An old railway goods shed (пакгауз) by the siding, built around 1899 and left to rot:
// red brick with pilasters between the bays, segment-arched windows, a corbelled cornice
// with a row of brick "teeth", a loading platform with a canopy on iron brackets along
// the track side, big plank gates, a rusty roof with holes. Some panes are broken, some
// windows are boarded up, soot climbs out of a few of them and rain has streaked the
// walls from the cornice down. The back door hangs ajar: inside, see depotWarehouseInside.js.
// The openings are real holes (the textures are cut through), so torchlight and moonlight
// get in and out only where the walls are open.
//
// Local frame: the old shed is centred on the origin, 10 m deep (x) and 24 m long (z); the
// track side (platform, gates) faces -x. A 12 m annex with a flat roof continues it to the
// south (z -24..-12, depotWarehouseAnnex.js). The floor inside is at platform height
// (FLOOR = 1.1 m), like a real goods shed, and a loading dock for lorries runs along the
// back (east) wall with concrete steps at its north end. place(x, z) puts it in the world.
import * as THREE from 'three';
import { rng, warehouseWallTexture, plainBrickTexture, roofTexture } from './depotTextures.js';
import { createWarehouseInside } from './depotWarehouseInside.js';
import { createAnnex } from './depotWarehouseAnnex.js';
import { createDock } from './depotWarehouseDock.js';
import { createRoofWalk } from './depotWarehouseRoof.js';
import { COL, lambert, at, box, makeFaces, buildWindow, PL, FLOOR } from './depotWarehouseParts.js';

const DX = 5, DZ = 12;          // half sizes
const H = 5.5, GABLE = 2.2;     // eaves height, gable rise
const BAY = 3;
const T = 0.3;                  // the walls' thickness
const DOOR_OPEN = 1.5;          // nearly square to the wall, so the doorway is wide enough to walk through
const FACES = makeFaces(DX, DZ);          // how far the back door hangs open (radians, outwards)

export function createWarehouse(seed = 1899) {
  const group = new THREE.Group();
  const r = rng(seed);
  const brickTex = plainBrickTexture(11);
  const glassMat = new THREE.MeshLambertMaterial({ color: COL.glass, transparent: true, opacity: 0.6, side: THREE.DoubleSide });

  // ---- the walls: a painted texture per face, the openings in it, 3D in front ----
  const winW = 1.4, winH = 2.0, winY = 2.3, rise = 0.26;
  const layout = {
    west: [],  // track side: the gate in the middle two bays
    east: [],
    north: [{ x: 1.8, y: 1.6, w: winW, h: winH, arch: true }, { x: 6.8, y: 1.6, w: winW, h: winH, arch: true },
      { x: 4.55, y: 5.8, w: 0.9, h: 0.45, arch: true }],
    // the wide opening through to the annex (the old south wall is now an inner wall)
    south: [{ x: 2.2, y: FLOOR, w: 5.6, h: 3.1, arch: true, wide: true }],
  };
  for (let b = 0; b < 8; b++) {
    const u = b * BAY + BAY / 2;
    if (b === 3 || b === 4) continue;
    layout.west.push({ x: u - winW / 2, y: winY, w: winW, h: winH, arch: true });
  }
  layout.west.push({ x: 12 - 1.7, y: FLOOR, w: 3.4, h: 3.2, arch: true });  // the gate, over the platform
  for (let b = 0; b < 8; b++) {
    const u = b * BAY + BAY / 2;
    layout.east.push({ x: u - winW / 2, y: winY, w: winW, h: winH, arch: true });
  }
  layout.east[5] = { x: 5 * BAY + BAY / 2 - 0.65, y: FLOOR, w: 1.3, h: 2.4, arch: true, door: true }; // a back door, onto the dock
  // soot: an old fire got out of a few windows
  for (const f of ['west', 'east']) for (const o of layout[f]) if (r() < 0.28) o.soot = true;
  for (const f of Object.keys(layout)) for (const o of layout[f]) o.cut = true;

  const faces = {};
  for (const [name, f] of Object.entries(FACES)) {
    const gable = name === 'north' || name === 'south';
    const tex = warehouseWallTexture({
      W: f.len, H, gable: gable ? GABLE : 0, openings: layout[name], seed: seed + name.length * 17,
      sign: name === 'west' ? 'ПАКГАУЗ  №2' : null, date: name === 'north' ? '1899' : null,
    });
    let geo;
    if (gable) {
      const L = f.len;
      const shape = new THREE.Shape([
        new THREE.Vector2(0, 0), new THREE.Vector2(L, 0), new THREE.Vector2(L, H),
        new THREE.Vector2(L / 2, H + GABLE), new THREE.Vector2(0, H),
      ]);
      geo = new THREE.ShapeGeometry(shape);
      tex.repeat.set(1 / L, 1 / (H + GABLE));   // shape uv is in metres
    } else {
      geo = new THREE.PlaneGeometry(f.len, H);
      geo.translate(f.len / 2, H / 2, 0);
    }
    const wall = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ map: tex, alphaTest: 0.5 }));
    wall.position.copy(f.at(0, 0, 0));
    wall.rotation.y = f.rot;
    group.add(wall);
    faces[name] = wall;

    // windows, frames, boarded ones, a small chance of a window left completely empty
    for (const o of layout[name]) {
      if (o.door || o.wide || o.w > 3) continue;   // doors, the gate and the wide opening are built separately
      const boarded = r() < 0.2;
      const win = buildWindow(o.w, o.h, o.arch ? rise : 0, r, glassMat, { boarded });
      win.position.copy(f.at(o.x + o.w / 2, o.y, -0.06));
      win.rotation.y = f.rot;
      group.add(win);
    }
    // Pilasters between the bays on the long walls, and at the corners of every face.
    const stops = gable ? [0.25, f.len - 0.25] : Array.from({ length: 9 }, (_, i) => Math.min(f.len - 0.25, Math.max(0.25, i * BAY)));
    for (const u of stops) {
      const t = brickTex.clone(); t.needsUpdate = true; t.repeat.set(1, 6);
      const p = box(0.5, H - 0.9, 0.14, new THREE.MeshLambertMaterial({ map: t }));
      p.position.copy(f.at(u, 0.7 + (H - 0.9) / 2, 0.07));
      p.rotation.y = f.rot;
      group.add(p);
    }
  }

  // Inside: inner walls, floor, trusses and what was left in there.
  const inside = createWarehouseInside({ DX, DZ, H, GABLE, T, faces: FACES, layout, floorY: FLOOR, seed: seed + 3 });
  group.add(inside.group);

  // ---- plinth and cornice ----
  for (const [w, d, x, z] of [[DX * 2 + 0.2, 0.1, 0, DZ + 0.05], [0.1, DZ * 2, -DX - 0.05, 0], [0.1, DZ * 2, DX + 0.05, 0]]) {
    group.add(at(box(w, 0.7, d, COL.stone), x, 0.35, z));
  }
  const corn = lambert(COL.brickDark);
  for (const side of [-1, 1]) {
    for (const [out, y, h] of [[0.08, H - 0.32, 0.1], [0.16, H - 0.18, 0.1], [0.27, H - 0.05, 0.12]]) {
      group.add(at(box(out * 2, h, DZ * 2 + out * 2, corn), side * (DX + out / 2 - 0.01), y, 0));
    }
    // the brick teeth (сухарики) under the cornice
    const n = Math.floor((DZ * 2) / 0.3);
    const teeth = new THREE.InstancedMesh(new THREE.BoxGeometry(0.14, 0.12, 0.13), corn, n);
    const m = new THREE.Matrix4();
    for (let i = 0; i < n; i++) {
      m.setPosition(side * (DX + 0.07), H - 0.46, -DZ + 0.15 + i * 0.3);
      teeth.setMatrixAt(i, m);
    }
    group.add(teeth);
  }

  // ---- roof: rusty corrugated iron on two slopes, with holes on one side ----
  const slope = Math.atan2(GABLE, DX);
  const slant = Math.hypot(DX + 0.5, GABLE + 0.2);
  for (const side of [-1, 1]) {
    const tex = roofTexture(seed + (side > 0 ? 5 : 9), { holes: side > 0 ? 3 : 1, cut: true });
    tex.repeat.set(slant / 2.2, (DZ * 2 + 0.8) / 2.2);
    const slab = box(slant, 0.08, DZ * 2 + 0.8, new THREE.MeshLambertMaterial({ map: tex, alphaTest: 0.5 }));
    slab.position.set(side * (DX + 0.5) / 2, H + GABLE / 2 + 0.05, 0);
    slab.rotation.z = -side * slope;
    group.add(slab);
  }
  group.add(at(box(0.3, 0.14, DZ * 2 + 0.9, COL.rust), 0, H + GABLE + 0.1, 0));
  // barge boards along the gables
  for (const z of [DZ + 0.4, -DZ - 0.4]) {
    for (const side of [-1, 1]) {
      const b = box(slant, 0.2, 0.06, COL.plankDark);
      b.position.set(side * (DX + 0.5) / 2, H + GABLE / 2 - 0.02, z);
      b.rotation.z = -side * slope;
      group.add(b);
    }
  }
  // a brick chimney stack near the south end
  const chimTex = brickTex.clone(); chimTex.needsUpdate = true; chimTex.repeat.set(1, 2);
  group.add(at(box(0.7, 1.6, 0.7, new THREE.MeshLambertMaterial({ map: chimTex })), 0.6, H + GABLE + 0.2, -DZ + 4));
  group.add(at(box(0.85, 0.12, 0.85, COL.brickDark), 0.6, H + GABLE + 1.05, -DZ + 4));

  // ---- the gate: two tall plank leaves, one hanging open ----
  const gate = layout.west.find((o) => o.w > 3);
  for (const side of [-1, 1]) {
    const pivot = new THREE.Group();
    const hingeU = gate.x + (side < 0 ? 0 : gate.w);
    pivot.position.copy(FACES.west.at(hingeU, gate.y, 0.02));
    pivot.rotation.y = FACES.west.rot + (side > 0 ? -0.55 : 0);
    group.add(pivot);
    const leaf = new THREE.Group();
    leaf.position.x = -side * gate.w / 4;
    pivot.add(leaf);
    leaf.add(at(box(gate.w / 2 - 0.04, gate.h - 0.05, 0.07, COL.plank), 0, gate.h / 2, 0));
    for (const y of [0.4, gate.h / 2, gate.h - 0.4]) leaf.add(at(box(gate.w / 2 - 0.1, 0.12, 0.05, COL.iron), 0, y, 0.05));
    const brace = box(0.12, gate.h * 0.95, 0.04, COL.plankDark);
    brace.position.set(0, gate.h / 2, 0.05);
    brace.rotation.z = side * 0.45;
    leaf.add(brace);
  }
  // the back door, hanging ajar outwards on its hinge (the way in)
  const door = layout.east[5];
  const doorPivot = new THREE.Group();
  doorPivot.position.copy(FACES.east.at(door.x + door.w, FLOOR + 0.05, 0.02));
  doorPivot.rotation.y = FACES.east.rot + DOOR_OPEN;
  group.add(doorPivot);
  const dm = box(door.w - 0.08, door.h - 0.1, 0.06, COL.plank);
  doorPivot.add(at(dm, -door.w / 2, (door.h - 0.1) / 2, 0));
  for (const y of [0.4, door.h - 0.5]) doorPivot.add(at(box(door.w - 0.2, 0.12, 0.04, COL.plankDark), -door.w / 2, y, 0.05));
  const dbrace = box(0.1, door.h * 0.9, 0.04, COL.plankDark);
  dbrace.rotation.z = 0.45;
  doorPivot.add(at(dbrace, -door.w / 2, door.h / 2, 0.05));

  // ---- loading platform (рампа) with a canopy, along the gate ----
  const platTex = brickTex.clone(); platTex.needsUpdate = true; platTex.repeat.set(8, 2);
  const plat = box(PL.x1 - PL.x0, PL.h, PL.z1 - PL.z0, new THREE.MeshLambertMaterial({ map: platTex }));
  plat.position.set((PL.x0 + PL.x1) / 2, PL.h / 2, 0);
  group.add(plat);
  for (let z = PL.z0 + 0.15; z < PL.z1; z += 0.3) {
    const plank = box(PL.x1 - PL.x0, 0.05, 0.28, r() < 0.15 ? COL.plankDark : COL.plank);
    plank.position.set((PL.x0 + PL.x1) / 2, PL.h + 0.025, z);
    if (r() < 0.08) { plank.rotation.z = 0.08; plank.position.y += 0.03; }   // a loose board
    group.add(plank);
  }
  for (let i = 0; i < 3; i++) {   // steps up at the north end
    group.add(at(box(1.4, 0.36 * (i + 1), 0.4, COL.stone), PL.x0 + 0.9, 0.18 * (i + 1), PL.z1 + 1.0 - i * 0.4));
  }
  const annex = createAnnex({ seed: seed + 50, DX, T, FLOOR, brickTex, layoutOld: layout });
  group.add(annex.group);
  const canopyTex = roofTexture(seed + 21, { holes: 1 });
  canopyTex.repeat.set(1.5, 5);
  const canopyW = 3.4;
  const canopy = box(canopyW, 0.06, PL.z1 - PL.z0 + 1, new THREE.MeshLambertMaterial({ map: canopyTex }));
  canopy.position.set(-DX - canopyW / 2 + 0.05, 4.55, 0);
  canopy.rotation.z = 0.14;
  group.add(canopy);
  // Knee braces (consoles): each starts on the wall about 1.35 m under the canopy and runs up
  // and outwards to the underside of the canopy near its outer edge. The end points come from
  // the canopy's real position and tilt (underside = centre + rotation of (u, -half thickness)).
  const under = (u) => new THREE.Vector3(
    canopy.position.x + u * Math.cos(canopy.rotation.z) + 0.03 * Math.sin(canopy.rotation.z),
    canopy.position.y + u * Math.sin(canopy.rotation.z) - 0.03 * Math.cos(canopy.rotation.z), 0);
  const uWall = (-DX - canopy.position.x) / Math.cos(canopy.rotation.z);
  const bracePts = (zz) => {
    const to = under(-canopyW / 2 + 0.5); to.z = zz;                      // near the outer edge
    const from = under(uWall); from.y -= 1.35; from.x = -DX - 0.04; from.z = zz;   // on the wall
    return [from, to];
  };
  const bar = (from, to, t, mat) => {
    const len = from.distanceTo(to);
    const m = box(len, t, t, mat);
    m.position.copy(from).add(to).multiplyScalar(0.5);
    m.rotation.z = Math.atan2(to.y - from.y, to.x - from.x);   // long axis along the two points
    return m;
  };
  for (let z = PL.z0; z <= PL.z1; z += 2.5) {
    const [from, to] = bracePts(z);
    group.add(bar(from, to, 0.07, COL.iron));
    // a short hanger from the wall to the canopy's inner end stiffens it
    const hi = under(uWall - 0.3); hi.z = z; hi.x = Math.min(hi.x, -DX - 0.04);
    const lo = from.clone().lerp(to, 0.5);
    group.add(bar(new THREE.Vector3(-DX - 0.04, from.y + 0.05, z), lo, 0.04, COL.iron));
  }
  // a dead lamp on a bracket over the gate
  const lamp = new THREE.Group();
  lamp.position.copy(FACES.west.at(12, 4.95, 0.1));
  group.add(lamp);
  lamp.add(at(box(0.6, 0.05, 0.05, COL.iron), -0.3, 0, 0));
  lamp.add(at(new THREE.Mesh(new THREE.ConeGeometry(0.2, 0.18, 8, 1, true), lambert(COL.iron, { side: THREE.DoubleSide })), -0.6, -0.1, 0));

  // ---- drainpipes at the corners, one broken off ----
  for (const [x, z, broken] of [[-DX - 0.12, DZ - 0.12, false], [DX + 0.12, DZ - 0.12, true]]) {
    const len = broken ? H - 2.2 : H;
    const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, len, 6), lambert(COL.rust));
    pipe.position.set(x, H - len / 2, z);
    group.add(pipe);
    if (broken) {
      const bit = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, 1.6, 6), lambert(COL.rust));
      bit.position.set(x + 0.5, 0.06, z - 0.6);
      bit.rotation.z = Math.PI / 2; bit.rotation.y = 0.6;
      group.add(bit);
    }
  }

  // ---- junk round the back: rusty barrels and a heap of broken brick ----
  const barrelMat = lambert(COL.rust);
  for (const [x, z, lying] of [[DX + 0.8, 3.5, false], [DX + 0.75, 4.3, false], [DX + 1.5, 3.9, true], [DX + 0.9, -8.2, false]]) {
    const b = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.3, 0.88, 10), barrelMat);
    const base = z < -6 ? FLOOR : 0;   // one stands on the dock
    b.position.set(x, base + (lying ? 0.3 : 0.44), z);
    if (lying) { b.rotation.z = Math.PI / 2; b.rotation.y = 0.4; }
    group.add(b);
  }

  // ---- the loading dock at the back door, the roof walkway ----
  const doorZ = DZ - (door.x + door.w) + 0.85;   // just clear of the open leaf (z -4.3)
  const dock = createDock({ DX, doorZ, brickTex, seed: seed + 60 });
  group.add(dock.group);
  const roofWalk = createRoofWalk({ DZ, H, GABLE, DX });
  group.add(roofWalk.group);

  // ---- what the depot needs ----
  const AZ = -24;                                              // the annex's south end (local z)
  const dz0 = DZ - (door.x + door.w), dz1 = DZ - door.x;      // the back doorway, along local z
  const gz0 = -DZ + gate.x, gz1 = -DZ + gate.x + gate.w;       // the gate, along local z
  const center = new THREE.Vector3();
  const doorFront = new THREE.Vector3(), stepsTop = new THREE.Vector3();
  const local = (p) => ({ x: p.x - center.x, z: p.z - center.z });
  const onDock = (l) => l.x > 4.8 && l.x < 7.7 && l.z > -9.2 && l.z < 0;
  const onSteps = (l) => l.x > 4.8 && l.x < 7.7 && l.z >= 0 && l.z < 1.8;
  const api = {
    group,
    ladders: [],
    place(x, z) {
      group.position.set(x, 0, z);
      group.updateMatrixWorld(true);
      center.set(x, 0, z);
      const X = (lx) => x + lx, Z = (lz) => z + lz;
      const off = new THREE.Vector3(x, 0, z);
      const B = (x0, z0, x1, z1, h = H + GABLE, y0 = 0) => new THREE.Box3(new THREE.Vector3(X(x0), y0, Z(z0)), new THREE.Vector3(X(x1), h, Z(z1)));
      // You bump into the shed, its platforms and the dock; guards walk round them, and
      // nobody can be seen through them. The openings (gate, back door, the wide arch to the
      // annex) are real gaps with a lintel over them; the floor is a solid block 1.1 m high.
      api.colliders = [
        B(-DX, -DZ, DX, DZ, FLOOR),                                                    // the raised floor
        B(-DX, -DZ, -DX + T, gz0), B(-DX, gz1, -DX + T, DZ), B(-DX, gz0, -DX + T, gz1, H + GABLE, FLOOR + gate.h + 0.1),
        B(-DX, DZ - T, DX, DZ),                                                         // north gable
        B(DX - T, -DZ, DX, dz0), B(DX - T, dz1, DX, DZ), B(DX - T, dz0, DX, dz1, H + GABLE, FLOOR + door.h + 0.1),
        B(-DX, -DZ, -2.8, -DZ + T), B(2.8, -DZ, DX, -DZ + T), B(-2.8, -DZ, 2.8, -DZ + T, H + GABLE, FLOOR + 3.3),
        B(PL.x0, PL.z0, PL.x1, PL.z1, PL.h),
        ...[0, 1, 2].map((i) => B(PL.x0 + 0.2, PL.z1 + 0.8 - i * 0.4, PL.x0 + 1.6, PL.z1 + 1.2 - i * 0.4, 0.36 * (i + 1))),   // front platform steps
        ...[inside.solids, annex.solids, dock.solids, roofWalk.solids].flat().map((b) => b.clone().translate(off)),
        new THREE.Box3().setFromObject(dm),
      ];
      // Outside, the whole building, its platform and the annex are one box; the dock is
      // fenced with two thin boxes so that it can only be entered by its steps (north end).
      api.navBox = { x0: X(PL.x0), z0: Z(AZ), x1: X(DX), z1: Z(DZ) };
      api.dockNavBoxes = dock.navBoxes.map((b) => ({ x0: X(b.x0), z0: Z(b.z0), x1: X(b.x1), z1: Z(b.z1) }));
      // Inside, the guards walk round the crates and the wall stubs by the arch.
      api.innerNavBoxes = [...inside.navBoxes, ...annex.navBoxes, { x0: -DX, z0: -DZ, x1: -2.8, z1: -DZ + T }, { x0: 2.8, z0: -DZ, x1: DX, z1: -DZ + T }]
        .map((b) => ({ x0: X(b.x0), z0: Z(b.z0), x1: X(b.x1), z1: Z(b.z1) }));
      api.sightBoxes = [{ x0: X(-DX), z0: Z(AZ), x1: X(DX), z1: Z(DZ) }];
      // The doorway: a point just inside, and one on the dock right in front of the door,
      // on the side the open leaf leaves free.
      const doorZ = Z(dz1 - 0.45);
      doorFront.set(X(DX + 1.4), FLOOR, doorZ);
      stepsTop.set(X(6.25), FLOOR * 0.5, Z(0.8));
      api.door = { in: new THREE.Vector3(X(DX - T - 0.5), FLOOR, doorZ), out: doorFront };
      // Ladders in the world (the hit boxes live in the group).
      api.ladders = [annex.ladder, roofWalk.ladder].map((l) => ({
        hit: l.hit, top: l.top, base: group.localToWorld(l.base.clone()), exit: group.localToWorld(l.exit.clone()),
      }));
      return api;
    },
    /** Ground height at a world point: 0 outside, 1.1 inside, on the platforms and the dock, a slope on steps. */
    floorAt(wx, wz) {
      const lx = wx - center.x, lz = wz - center.z;
      if (Math.abs(lx) <= DX && lz >= AZ && lz <= DZ) return FLOOR;
      if (lx >= PL.x0 && lx <= PL.x1 && lz >= annex.platformZ0 && lz <= PL.z1) return FLOOR;
      if (lx >= PL.x0 + 0.2 && lx <= PL.x0 + 1.6) {                       // the platform's steps, both ends
        if (lz > PL.z1 && lz < PL.z1 + 1.2) return FLOOR * (PL.z1 + 1.2 - lz) / 1.2;
        if (lz < annex.platformZ0 && lz > annex.platformZ0 - 1.2) return FLOOR * (lz - annex.platformZ0 + 1.2) / 1.2;
      }
      return dock.floorAt(lx, lz);
    },
    /** True if a point is inside the walls (the doorway counts as outside). */
    inside(p, margin = 0) {
      return Math.abs(p.x - center.x) < DX - T + margin && p.z - center.z > AZ + T - margin && p.z - center.z < DZ - T + margin;
    },
    /** True in the doorway, between the point just inside and the one on the dock. */
    inDoorway(p) {
      return Math.abs(p.z - api.door.in.z) < 0.5 && p.x > center.x + DX - T - 0.2 && p.x < doorFront.x + 0.1;
    },
    /**
     * Guards reach the dock only by its steps at the north end, and leave it the same way:
     * from the ground to anything on the dock, first to the steps; from the dock to anything
     * off it, first to the steps. (guardAI calls this on every goal.)
     */
    leg(from, goal) {
      if (api.inside(from)) return goal;
      const f = local(from), g = local(goal);
      if (api.inDoorway(from)) {
        if (api.inside(goal)) return goal;                         // going in: on to the point inside
        return from.x < doorFront.x - 0.3 ? doorFront : stepsTop;  // going out: straight through the door, then to the steps
      }
      const fOn = onDock(f), fSteps = onSteps(f);
      if (fOn && !onDock(g) && !onSteps(g)) return stepsTop;
      if (!fOn && !fSteps && onDock(g)) return stepsTop;
      return goal;
    },
  };
  return api;
}
