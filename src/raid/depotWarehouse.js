// An old railway goods shed (пакгауз) by the siding, built around 1899 and left to rot:
// red brick with pilasters between the bays, segment-arched windows, a corbelled cornice
// with a row of brick "teeth", a loading platform with a canopy on iron brackets along
// the track side, big plank gates, a rusty roof with holes. Some panes are broken, some
// windows are boarded up, soot climbs out of a few of them and rain has streaked the
// walls from the cornice down. The back door hangs ajar: inside, see depotWarehouseInside.js.
// The openings are real holes (the textures are cut through), so torchlight and moonlight
// get in and out only where the walls are open.
//
// Local frame: the shed is centred on the origin, 10 m deep (x) and 24 m long (z); the
// track side (platform, gates) faces -x. place(x, z) puts it in the world.
import * as THREE from 'three';
import { rng, warehouseWallTexture, plainBrickTexture, roofTexture } from './depotTextures.js';
import { createWarehouseInside } from './depotWarehouseInside.js';

const DX = 5, DZ = 12;          // half sizes
const H = 5.5, GABLE = 2.2;     // eaves height, gable rise
const BAY = 3;
const T = 0.3;                  // the walls' thickness
const DOOR_OPEN = 1.2;          // how far the back door hangs open (radians, outwards)

const COL = {
  frame: 0x1e1d1b, glass: 0x3a4448, plank: 0x4a3f2e, plankDark: 0x332c24,
  stone: 0x5f5d56, iron: 0x2b2d27, rust: 0x5a3a26, brick: 0x8a4a35, brickDark: 0x6e3a2a,
};
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
// Position a mesh and hand it back (Object3D.position can't be assigned, only set).
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);

// Which way each face looks, and how a point (u metres along it, seen from outside, left
// to right; y up) maps to the shed's local frame.
const FACES = {
  west: { rot: -Math.PI / 2, at: (u, y, off) => new THREE.Vector3(-DX - off, y, -DZ + u), len: DZ * 2 },
  east: { rot: Math.PI / 2, at: (u, y, off) => new THREE.Vector3(DX + off, y, DZ - u), len: DZ * 2 },
  north: { rot: 0, at: (u, y, off) => new THREE.Vector3(-DX + u, y, DZ + off), len: DX * 2 },
  south: { rot: Math.PI, at: (u, y, off) => new THREE.Vector3(DX - u, y, -DZ - off), len: DX * 2 },
};

// A window: dark iron frame, a grid of small panes, some of them gone, a shard or two
// still stuck in the corner; or boarded over with planks. Built facing +z, origin at the
// bottom centre of the opening.
function buildWindow(w, h, rise, r, glassMat, { boarded = false } = {}) {
  const g = new THREE.Group();
  const frame = lambert(COL.frame);
  const cols = 3, rows = 4;
  g.add(at(box(w, 0.06, 0.06, frame), 0, 0.03, 0));
  g.add(at(box(w, 0.06, 0.06, frame), 0, h, 0));
  for (let i = 0; i <= cols; i++) {
    const x = -w / 2 + (w * i) / cols;
    g.add(at(box(0.045, h + rise * 0.8, 0.05, frame), x, (h + rise * 0.8) / 2, 0));
  }
  for (let j = 1; j < rows; j++) {
    g.add(at(box(w, 0.035, 0.04, frame), 0, (h * j) / rows, 0));
  }
  if (boarded) {
    for (let k = 0; k < 3; k++) {
      const p = box(w + 0.3, 0.18, 0.04, COL.plank);
      p.position.set(0, h * (0.25 + k * 0.28), 0.05);
      p.rotation.z = (r() - 0.5) * 0.25;
      g.add(p);
    }
    return g;
  }
  const pw = w / cols - 0.05, ph = h / rows - 0.04;
  const pane = new THREE.PlaneGeometry(pw, ph);
  const shard = new THREE.ShapeGeometry(new THREE.Shape([
    new THREE.Vector2(0, 0), new THREE.Vector2(pw * 0.7, 0), new THREE.Vector2(0, ph * 0.6),
  ]));
  for (let i = 0; i < cols; i++) {
    for (let j = 0; j < rows; j++) {
      const x = -w / 2 + (w * (i + 0.5)) / cols, y = (h * (j + 0.5)) / rows;
      const roll = r();
      if (roll < 0.3) {
        // gone; sometimes a jagged piece is left in the corner
        if (roll < 0.12) {
          const s = new THREE.Mesh(shard, glassMat);
          s.position.set(x - pw / 2, y - ph / 2, -0.01);
          g.add(s);
        }
        continue;
      }
      const m = new THREE.Mesh(pane, glassMat);
      m.position.set(x, y, -0.015);
      g.add(m);
    }
  }
  return g;
}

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
    south: [{ x: 1.8, y: 1.6, w: winW, h: winH, arch: true }, { x: 4.35, y: 0, w: 1.3, h: 2.3, arch: true },
      { x: 6.8, y: 1.6, w: winW, h: winH, arch: true }],
  };
  for (let b = 0; b < 8; b++) {
    const u = b * BAY + BAY / 2;
    if (b === 3 || b === 4) continue;
    layout.west.push({ x: u - winW / 2, y: winY, w: winW, h: winH, arch: true });
  }
  layout.west.push({ x: 12 - 1.7, y: 1.1, w: 3.4, h: 3.2, arch: true });  // the gate, over the platform
  for (let b = 0; b < 8; b++) {
    const u = b * BAY + BAY / 2;
    layout.east.push({ x: u - winW / 2, y: winY, w: winW, h: winH, arch: true });
  }
  layout.east[5] = { x: 5 * BAY + BAY / 2 - 0.65, y: 0, w: 1.3, h: 2.4, arch: true }; // a back door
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
      if (o.y < 0.01 || o.w > 3) continue;   // doors and the gate are built separately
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
  const inside = createWarehouseInside({ DX, DZ, H, GABLE, T, faces: FACES, layout, seed: seed + 3 });
  group.add(inside.group);

  // ---- plinth and cornice ----
  for (const [w, d, x, z] of [[DX * 2 + 0.2, 0.1, 0, DZ + 0.05], [DX * 2 + 0.2, 0.1, 0, -DZ - 0.05], [0.1, DZ * 2, -DX - 0.05, 0], [0.1, DZ * 2, DX + 0.05, 0]]) {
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
  doorPivot.position.copy(FACES.east.at(door.x + door.w, 0.05, 0.02));
  doorPivot.rotation.y = FACES.east.rot + DOOR_OPEN;
  group.add(doorPivot);
  const dm = box(door.w - 0.08, door.h - 0.1, 0.06, COL.plank);
  doorPivot.add(at(dm, -door.w / 2, (door.h - 0.1) / 2, 0));
  for (const y of [0.4, door.h - 0.5]) doorPivot.add(at(box(door.w - 0.2, 0.12, 0.04, COL.plankDark), -door.w / 2, y, 0.05));
  const dbrace = box(0.1, door.h * 0.9, 0.04, COL.plankDark);
  dbrace.rotation.z = 0.45;
  doorPivot.add(at(dbrace, -door.w / 2, door.h / 2, 0.05));
  const south = layout.south[1];
  const sd = box(south.w - 0.1, south.h - 0.1, 0.06, COL.plankDark);
  sd.position.copy(FACES.south.at(south.x + south.w / 2, south.h / 2, 0.03));
  sd.rotation.y = FACES.south.rot;
  group.add(sd);

  // ---- loading platform (рампа) with a canopy, along the gate ----
  const PL = { x0: -DX - 2.6, x1: -DX, z0: -5, z1: 5, h: 1.1 };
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
  const canopyTex = roofTexture(seed + 21, { holes: 1 });
  canopyTex.repeat.set(1.5, 5);
  const canopyW = 3.4;
  const canopy = box(canopyW, 0.06, PL.z1 - PL.z0 + 1, new THREE.MeshLambertMaterial({ map: canopyTex }));
  canopy.position.set(-DX - canopyW / 2 + 0.05, 4.55, 0);
  canopy.rotation.z = 0.14;
  group.add(canopy);
  for (let z = PL.z0; z <= PL.z1; z += 2.5) {   // iron brackets holding it up
    const strut = box(0.06, 2.4, 0.06, COL.iron);
    strut.position.set(-DX - 1.2, 3.75, z);
    strut.rotation.z = -0.95;
    group.add(strut);
  }
  // a dead lamp on a bracket over the gate
  const lamp = new THREE.Group();
  lamp.position.copy(FACES.west.at(12, 4.95, 0.1));
  group.add(lamp);
  lamp.add(at(box(0.6, 0.05, 0.05, COL.iron), -0.3, 0, 0));
  lamp.add(at(new THREE.Mesh(new THREE.ConeGeometry(0.2, 0.18, 8, 1, true), lambert(COL.iron, { side: THREE.DoubleSide })), -0.6, -0.1, 0));

  // ---- drainpipes at the corners, one broken off ----
  for (const [x, z, broken] of [[-DX - 0.12, DZ - 0.12, false], [DX + 0.12, DZ - 0.12, true], [-DX - 0.12, -DZ + 0.12, false], [DX + 0.12, -DZ + 0.12, false]]) {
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
  for (const [x, z, lying] of [[DX + 0.8, 3.5, false], [DX + 0.75, 4.3, false], [DX + 1.5, 3.9, true], [DX + 0.8, -7.5, false]]) {
    const b = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.3, 0.88, 10), barrelMat);
    b.position.set(x, lying ? 0.3 : 0.44, z);
    if (lying) { b.rotation.z = Math.PI / 2; b.rotation.y = 0.4; }
    group.add(b);
  }
  for (let i = 0; i < 14; i++) {
    const bit = box(0.25, 0.08, 0.13, r() < 0.5 ? COL.brick : COL.brickDark);
    bit.position.set(-2 + r() * 3, 0.04 + r() * 0.1, -DZ - 0.7 - r() * 1.2);
    bit.rotation.set(r(), r() * 3, r());
    group.add(bit);
  }

  // ---- what the depot needs ----
  const api = {
    group,
    place(x, z) {
      group.position.set(x, 0, z);
      group.updateMatrixWorld(true);
      const X = (lx) => x + lx, Z = (lz) => z + lz;
      // You bump into the shed and the platform; guards walk round both, and neither
      // can be seen through.
      // The four walls (the back door is a gap in the east one), what's inside, the door leaf.
      const B = (x0, z0, x1, z1, h = H + GABLE) => new THREE.Box3(new THREE.Vector3(X(x0), 0, Z(z0)), new THREE.Vector3(X(x1), h, Z(z1)));
      const dz0 = DZ - (door.x + door.w), dz1 = DZ - door.x;     // the doorway, along local z
      api.colliders = [
        B(-DX, -DZ, -DX + T, DZ), B(-DX, -DZ, DX, -DZ + T), B(-DX, DZ - T, DX, DZ),
        B(DX - T, -DZ, DX, dz0), B(DX - T, dz1, DX, DZ),
        new THREE.Box3(new THREE.Vector3(X(PL.x0), 0, Z(PL.z0)), new THREE.Vector3(X(PL.x1), PL.h, Z(PL.z1))),
        ...inside.solids.map((b) => b.clone().translate(new THREE.Vector3(x, 0, z))),
        new THREE.Box3().setFromObject(dm),
      ];
      api.navBox = { x0: X(PL.x0), z0: Z(-DZ), x1: X(DX), z1: Z(DZ) };
      // Inside, the guards walk round the crates (outside, the whole shed is one box).
      api.innerNavBoxes = inside.navBoxes.map((b) => ({ x0: X(b.x0), z0: Z(b.z0), x1: X(b.x1), z1: Z(b.z1) }));
      api.sightBoxes = [{ x0: X(-DX), z0: Z(-DZ), x1: X(DX), z1: Z(DZ) }];
      // The doorway, like the hut's: a point just inside and one outside, on the side the
      // open leaf leaves free.
      const doorZ = Z(dz1 - 0.45);
      center.set(x, 0, z);
      api.door = { in: new THREE.Vector3(X(DX - T - 0.5), 0, doorZ), out: new THREE.Vector3(X(DX + 1.4), 0, doorZ) };
      return api;
    },
    /** True if a point is inside the four walls (the doorway counts as outside). */
    inside(p, margin = 0) {
      return Math.abs(p.x - center.x) < DX - T + margin && Math.abs(p.z - center.z) < DZ - T + margin;
    },
    /** True in the doorway, between the point just inside and the one just outside. */
    inDoorway(p) {
      return Math.abs(p.z - api.door.in.z) < 0.5 && p.x > center.x + DX - T - 0.2 && p.x < api.door.out.x + 0.1;
    },
  };
  const center = new THREE.Vector3();
  return api;
}
