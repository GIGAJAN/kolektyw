// The goods shed's south annex: a later extension, 12 m long and as deep as the old shed,
// built in the same red brick (pilasters, segmental windows, a corbelled cornice with brick
// teeth) up to the same eaves as the old part, with its own brick gable at the south end. The
// roof is not here: one gable roof covers the whole shed (depotWarehouseRoof.js). Inside, the
// trusses carry on from the old part, the floor is at platform height like the old part, and a
// wide arch in the old south wall joins them.
// It also carries the loading platform on along the track side.
//
// Everything is in the OLD shed's local frame (the annex sits at z -24..-12); solids and the
// ladder come back in that frame too.
import * as THREE from 'three';
import { rng, warehouseWallTexture } from './depotTextures.js';
import { buildInnerWalls, buildTrusses, floorTexture, crateTexture } from './depotWarehouseInside.js';
import { createDrum } from './depotJunk.js';
import { COL, lambert, at, box, makeFaces, buildWindow, PL } from './depotWarehouseParts.js';

const DZ = 6, CZ = -18;          // half length, and where its centre lies in the old shed's frame

export function createAnnex({ seed, DX, T, FLOOR, brickTex, H, GABLE }) {
  const HA = H;                                // same eaves as the old part
  const group = new THREE.Group();
  group.position.z = CZ;
  const r = rng(seed);
  const faces = makeFaces(DX, DZ);
  delete faces.north;                          // open to the old shed through the arch
  const glassMat = new THREE.MeshLambertMaterial({ color: COL.glass, transparent: true, opacity: 0.6, side: THREE.DoubleSide });
  const solids = [], navBoxes = [];            // (solids in the old shed's frame, see the end)

  // ---- walls: windows in every bay of the long sides, two on the south end ----
  const wW = 1.4, wH = 1.6, wY = 2.3;
  const layout = { west: [], east: [], south: [{ x: 1.2, y: wY, w: wW, h: wH, arch: true }, { x: 3.6, y: wY, w: wW, h: wH, arch: true }] };
  for (let b = 0; b < 4; b++) {
    for (const f of ['west', 'east']) layout[f].push({ x: b * 3 + 1.5 - wW / 2, y: wY, w: wW, h: wH, arch: true });
  }
  for (const f of Object.keys(layout)) for (const o of layout[f]) { o.cut = true; if (r() < 0.25) o.soot = true; }

  for (const [name, f] of Object.entries(faces)) {
    const gable = name === 'south';
    const tex = warehouseWallTexture({ W: f.len, H: HA, gable: gable ? GABLE : 0, openings: layout[name], seed: seed + name.length * 11 });
    let geo;
    if (gable) {                               // the south end is a gable like the north one
      const L = f.len;
      geo = new THREE.ShapeGeometry(new THREE.Shape([
        new THREE.Vector2(0, 0), new THREE.Vector2(L, 0), new THREE.Vector2(L, HA),
        new THREE.Vector2(L / 2, HA + GABLE), new THREE.Vector2(0, HA),
      ]));
      tex.repeat.set(1 / L, 1 / (HA + GABLE));
    } else {
      geo = new THREE.PlaneGeometry(f.len, HA);
      geo.translate(f.len / 2, HA / 2, 0);
    }
    const wall = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ map: tex, alphaTest: 0.5 }));
    wall.position.copy(f.at(0, 0, 0));
    wall.rotation.y = f.rot;
    group.add(wall);
    for (const o of layout[name]) {
      const win = buildWindow(o.w, o.h, 0.26, r, glassMat, { boarded: r() < 0.2 });
      win.position.copy(f.at(o.x + o.w / 2, o.y, -0.06));
      win.rotation.y = f.rot;
      group.add(win);
    }
    const stops = name === 'south' ? [0.25, f.len - 0.25] : Array.from({ length: 5 }, (_, i) => Math.min(f.len - 0.25, Math.max(0.25, i * 3)));
    for (const u of stops) {
      const t = brickTex.clone(); t.needsUpdate = true; t.repeat.set(1, 5);
      const p = box(0.5, HA - 0.9, 0.14, new THREE.MeshLambertMaterial({ map: t }));
      p.position.copy(f.at(u, 0.7 + (HA - 0.9) / 2, 0.07));
      p.rotation.y = f.rot;
      group.add(p);
    }
  }
  buildInnerWalls(group, { faces, layout, H: HA, GABLE, DX, T, seed: seed + 7 });

  // ---- plinth, stepped cornice with brick teeth along the eaves ----
  const corn = lambert(COL.brickDark);
  for (const s of [-1, 1]) {
    group.add(at(box(0.1, 0.7, DZ * 2, COL.stone), s * (DX + 0.05), 0.35, 0));
    for (const [out, y, h] of [[0.08, HA - 0.32, 0.1], [0.16, HA - 0.18, 0.1], [0.27, HA - 0.05, 0.12]]) {
      group.add(at(box(out * 2, h, DZ * 2 + out * 2, corn), s * (DX + out / 2 - 0.01), y, 0));
    }
    const n = Math.floor((DZ * 2) / 0.3);
    const teeth = new THREE.InstancedMesh(new THREE.BoxGeometry(0.14, 0.12, 0.13), corn, n);
    const m = new THREE.Matrix4();
    for (let i = 0; i < n; i++) { m.setPosition(s * (DX + 0.07), HA - 0.46, -DZ + 0.15 + i * 0.3); teeth.setMatrixAt(i, m); }
    group.add(teeth);
    // wall plate along the top of the wall, closing the gap up to the roof
    group.add(at(box(T + 0.05, 0.35, DZ * 2, 0x6e3a2a), s * (DX - T / 2), HA + 0.1, 0));
  }
  group.add(at(box(DX * 2 + 0.1, 0.7, 0.1, COL.stone), 0, 0.35, -DZ - 0.05));

  // ---- trusses carry on from the old part (its last one is 3 m from the arch wall) ----
  buildTrusses(group, { DX, T, H, GABLE, zs: [-DZ + 3, 0, DZ - 3], z0: -DZ, z1: DZ });

  // ---- the floor and what lies on it ----
  const IXa = DX - T;
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(IXa * 2, DZ * 2 - T), new THREE.MeshLambertMaterial({ map: floorTexture(IXa * 2, DZ * 2 - T, seed + 1) }));
  floor.rotation.x = -Math.PI / 2;
  floor.position.set(0, FLOOR + 0.02, T / 2);
  floor.userData.groundOnly = true;
  group.add(floor);
  const crateMats = [0, 1, 2].map((i) => new THREE.MeshLambertMaterial({ map: crateTexture(seed + 40 + i, i < 2) }));
  const CW = 1.1, CH = 0.6, CD = 0.75;
  for (const [sx, sz, high, rows] of [[-IXa + 0.7, -DZ + 1.2, 3, 2], [IXa - 0.7, -DZ + 1.1, 2, 2], [IXa - 0.7, -1.0, 1, 1]]) {
    for (let k = 0; k < rows; k++) for (let j = 0; j < high; j++) {
      const c = box(CW, CH, CD, crateMats[Math.floor(r() * 3)]);
      c.rotation.y = (r() - 0.5) * 0.12;
      group.add(at(c, sx + (r() - 0.5) * 0.08, FLOOR + CH / 2 + j * CH, sz + k * (CD + 0.02)));
    }
    const z0 = sz - CD / 2, z1 = sz + (rows - 1) * (CD + 0.02) + CD / 2;
    solids.push(new THREE.Box3(new THREE.Vector3(sx - CW / 2 - 0.05, FLOOR, z0 - 0.05), new THREE.Vector3(sx + CW / 2 + 0.05, FLOOR + high * CH, z1 + 0.05)));
    navBoxes.push({ x0: sx - CW / 2, z0, x1: sx + CW / 2, z1, local: true });
  }
  const drum = createDrum(seed + 9, { lying: false });
  group.add(at(drum, -0.5, FLOOR, -DZ + 0.8));
  solids.push(new THREE.Box3(new THREE.Vector3(-0.95, FLOOR, -DZ + 0.35), new THREE.Vector3(-0.05, FLOOR + 0.9, -DZ + 1.25)));

  // ---- the platform carries on along the track side, with its own steps at the south end ----
  const platZ0 = -22.5, platZ1 = PL.z0;          // old shed's frame
  const pz0 = platZ0 - CZ, pz1 = platZ1 - CZ;    // annex frame
  const platTex = brickTex.clone(); platTex.needsUpdate = true; platTex.repeat.set(8, 4);
  const pw = PL.x1 - PL.x0;
  group.add(at(box(pw, PL.h, pz1 - pz0, new THREE.MeshLambertMaterial({ map: platTex })), (PL.x0 + PL.x1) / 2, PL.h / 2, (pz0 + pz1) / 2));
  for (let z = pz0 + 0.15; z < pz1; z += 0.3) {
    const plank = box(pw, 0.05, 0.28, r() < 0.15 ? COL.plankDark : COL.plank);
    plank.position.set((PL.x0 + PL.x1) / 2, PL.h + 0.025, z);
    if (r() < 0.08) { plank.rotation.z = 0.08; plank.position.y += 0.03; }
    group.add(plank);
  }
  const platSolids = [new THREE.Box3(new THREE.Vector3(PL.x0, 0, pz0), new THREE.Vector3(PL.x1, PL.h, pz1))];
  for (let i = 0; i < 3; i++) {   // steps down at the south end (mirror of the old ones)
    const zc = pz0 - 1.0 + i * 0.4, h = 0.36 * (i + 1);
    group.add(at(box(1.4, h, 0.4, COL.stone), PL.x0 + 0.9, h / 2, zc));
    platSolids.push(new THREE.Box3(new THREE.Vector3(PL.x0 + 0.2, 0, zc - 0.2), new THREE.Vector3(PL.x0 + 1.6, h, zc + 0.2)));
  }

  // ---- collisions (annex frame -> the old shed's frame by adding CZ to z) ----
  // (the long walls stop at the eaves, so you can walk off the roof's edge and fall: no invisible wall;
  // only the south gable stands up to the ridge)
  const TOP = HA + GABLE;
  const wallBoxes = [
    new THREE.Box3(new THREE.Vector3(DX - T, 0, -DZ), new THREE.Vector3(DX, HA, DZ)),
    new THREE.Box3(new THREE.Vector3(-DX, 0, -DZ), new THREE.Vector3(-DX + T, HA, DZ)),
    new THREE.Box3(new THREE.Vector3(-DX, 0, -DZ), new THREE.Vector3(DX, TOP, -DZ + T)),
    new THREE.Box3(new THREE.Vector3(-DX, 0, -DZ), new THREE.Vector3(DX, FLOOR, DZ)),                 // the raised floor
  ];
  const toOld = (b) => b.clone().translate(new THREE.Vector3(0, 0, CZ));
  return {
    group,
    solids: [...wallBoxes, ...solids, ...platSolids].map(toOld),
    navBoxes: navBoxes.map((b) => ({ x0: b.x0, z0: b.z0 + CZ, x1: b.x1, z1: b.z1 + CZ })),
    platformZ0: platZ0,
  };
}
