// Inside the dead boiler house (#300): a cold concrete floor, whitewash gone grey with soot,
// two old riveted boilers against the south wall (you can hide behind the west one), pipes and
// tie beams under the roof, a little coal with a shovel and a bucket. Dark: your torch is the
// only light. Called by depotBoilerHouse.js; everything is in world coordinates.
import * as THREE from 'three';
import { BOILER_HOUSE as B } from '../data/depotBoilerHouse.js';
import { COL, mat, slab, cutRect } from './depotOfficeParts.js';
import { rustyPaintTexture } from './depotTextures.js';
import { createCoalHeap } from './depotCoal.js';

const FLOOR = 0x3a3d36, WASH = 0x7a7870, SOOT = 0x3a3d36, HOLE = 0x14160f, DARK_BRICK = 0x743c2b, GAUGE = 0x8f8d84;
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };

export function buildInside({ group, xi0, xi1, zi0, zi1 }) {
  const colliders = [], sightBoxes = [];
  const T = B.wall, WIN = B.window, winTop = WIN.sill + WIN.rect;
  const solid = (x0, x1, y0, y1, z0, z1) => colliders.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1)));

  // ---- floor ----
  slab(group, FLOOR, xi0, xi1, 0, B.floorTop, zi0, zi1);

  // ---- the walls' inside skin: grey whitewash, sooty above 3.2 m (cut round the door, windows, flue) ----
  const flueZ = B.chimney.z, flueHole = { a0: flueZ - B.duct.w / 2, a1: flueZ + B.duct.w / 2, y0: 0, y1: B.duct.h };
  const wh = (list, key) => list.map((w) => ({ a0: w[key] - WIN.w / 2, a1: w[key] + WIN.w / 2, y0: WIN.sill, y1: winTop }));
  const D = B.door;
  const skins = [
    { alongX: true, p0: zi1 - 0.03, p1: zi1, a0: xi0, a1: xi1, holes: [{ a0: D.x - D.w / 2, a1: D.x + D.w / 2, y0: 0, y1: D.h }, ...wh(B.windowsNorth, 'x')] },
    { alongX: true, p0: zi0, p1: zi0 + 0.03, a0: xi0, a1: xi1, holes: [] },
    { alongX: false, p0: xi0, p1: xi0 + 0.03, a0: zi0, a1: zi1, holes: [flueHole] },
    { alongX: false, p0: xi1 - 0.03, p1: xi1, a0: zi0, a1: zi1, holes: wh(B.windowsEast, 'z') },
  ];
  for (const s of skins) {
    for (const [y0, y1, col] of [[B.floorTop, 3.2, WASH], [3.2, B.eaves, SOOT]]) {
      for (const r of cutRect(s.a0, s.a1, y0, y1, s.holes)) {
        if (s.alongX) slab(group, col, r.a0, r.a1, r.y0, r.y1, s.p0, s.p1);
        else slab(group, col, s.p0, s.p1, r.y0, r.y1, r.a0, r.a1);
      }
    }
  }
  slab(group, HOLE, B.x0 + T - 0.02, xi0 + 0.04, 0.03, B.duct.h, flueHole.a0, flueHole.a1);   // the flue's black mouth in the west wall

  // ---- tie beams and pipes under the roof ----
  const zc = (B.z0 + B.z1) / 2;
  for (const x of [16.0, 19.0, 22.0]) slab(group, 0x4a3f2e, x - 0.09, x + 0.09, 4.1, 4.35, zi0, zi1);
  const pipe = (len, rad, color, x, y, z, axis) => {
    const m = new THREE.Mesh(new THREE.CylinderGeometry(rad, rad, len, 8), mat(color));
    if (axis === 'x') m.rotation.z = Math.PI / 2; else if (axis === 'z') m.rotation.x = Math.PI / 2;
    return group.add(at(m, x, y, z)), m;
  };
  pipe(xi1 - xi0, 0.07, COL.steel, (xi0 + xi1) / 2, 3.95, zi0 + 0.9, 'x');        // header over the boilers
  pipe(xi1 - xi0, 0.05, COL.rust, (xi0 + xi1) / 2, 3.8, zi1 - 0.5, 'x');          // a second run along the door side
  for (const x of [15.4, 22.7]) slab(group, COL.steel, x - 0.02, x + 0.02, 3.8, 4.1, zi1 - 0.52, zi1 - 0.48);   // hangers

  // ---- the two old boilers ----
  const rustTex = rustyPaintTexture('#5a3a26', 21, { amount: 1.6 });
  rustTex.wrapS = rustTex.wrapT = THREE.RepeatWrapping;
  rustTex.repeat.set(1, 2);
  const rustMat = new THREE.MeshLambertMaterial({ map: rustTex, flatShading: true });
  const R = 0.75, AX = 1.25, LEN = 2.6;           // drum radius, axis height, length
  const boilers = B.boilers.map((bp) => {
    const bg = new THREE.Group();
    bg.position.set(bp.x, 0, bp.z);
    slab(bg, DARK_BRICK, -LEN / 2 - 0.1, LEN / 2 + 0.1, 0, 0.55, -0.55, 0.55);                // brick cradle
    const drum = new THREE.Mesh(new THREE.CylinderGeometry(R, R, LEN, 12), rustMat);
    drum.rotation.z = Math.PI / 2;
    bg.add(at(drum, 0, AX, 0));
    for (const x of [-0.9, 0, 0.9]) {                                                          // riveted bands
      const band = new THREE.Mesh(new THREE.CylinderGeometry(R + 0.03, R + 0.03, 0.07, 12), mat(COL.steel));
      band.rotation.z = Math.PI / 2;
      bg.add(at(band, x, AX, 0));
    }
    slab(bg, COL.steel, LEN / 2, LEN / 2 + 0.1, AX - 0.35, AX + 0.35, -0.35, 0.35);           // firebox door at the east end
    slab(bg, COL.rust, LEN / 2 + 0.1, LEN / 2 + 0.16, AX - 0.04, AX + 0.04, -0.2, 0.2);        // its latch
    bg.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.32, 0.36, 0.45, 10), rustMat), -0.4, AX + R + 0.15, 0));   // steam dome
    const gauge = new THREE.Group();
    gauge.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.15, 0.05, 10), mat(COL.steel)), 0, 0, 0));
    gauge.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.06, 10), mat(GAUGE)), 0, 0.005, 0));
    gauge.rotation.x = Math.PI / 2;                                                              // face looks north (+z)
    bg.add(at(gauge, 0.5, AX + 0.45, R + 0.02));
    for (const x of [-0.8, 0.8]) {                                                               // valve stubs with wheels
      bg.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.3, 6), mat(COL.steel)), x, AX + R + 0.05, 0.1));
      bg.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.13, 0.03, 8), mat(COL.rust)), x, AX + R + 0.22, 0.1));
    }
    group.add(bg);
    // a riser from the dome up to the header
    pipe(3.95 - (AX + R + 0.35), 0.1, COL.steel, bp.x - 0.4, (3.95 + AX + R + 0.35) / 2, bp.z, 'y');
    solid(bp.x - LEN / 2 - 0.1, bp.x + LEN / 2 + 0.2, 0, AX + R + 0.1, bp.z - R, bp.z + R);
    sightBoxes.push({ x0: bp.x - LEN / 2 - 0.1, z0: bp.z - R, x1: bp.x + LEN / 2 + 0.2, z1: bp.z + R });
    return bg;
  });

  // ---- coal with a shovel in the north-west corner, a bucket ----
  const coal = createCoalHeap(65);
  coal.scale.setScalar(0.45);
  coal.position.set(15.9, B.floorTop, -51.4);
  coal.rotation.y = 0.8;
  group.add(coal);
  solid(15.2, 16.7, 0, 0.7, -52.1, -50.7);
  const bucket = new THREE.Mesh(new THREE.CylinderGeometry(0.17, 0.13, 0.3, 8), mat(COL.steel));
  bucket.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.14, 0.02, 8), mat(HOLE)), 0, 0.14, 0));   // dark inside
  group.add(at(bucket, 22.5, B.floorTop + 0.15, -51.0));

  // ---- hiding behind the west boiler (same idea as the water tower's) ----
  const bp = B.boilers[0];
  const hit = new THREE.Mesh(new THREE.BoxGeometry(LEN + 0.4, 1.9, 1.8), new THREE.MeshBasicMaterial({ visible: false }));
  hit.userData.noMerge = true;
  boilers[0].add(at(hit, 0, 0.95, 0));
  group.updateMatrixWorld(true);
  const spots = [{
    hit, look: 'crack', text: 'Schowaj się za kotłem',
    inside: new THREE.Vector3(bp.x, 1.05, bp.z - R - 0.5),          // crouched between boiler and south wall
    out: new THREE.Vector3(bp.x - 0.3, 0, bp.z + R + 1.0),
  }];
  return { colliders, sightBoxes, spots };
}
