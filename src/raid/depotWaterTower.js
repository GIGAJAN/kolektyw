// The old water tower (wieża ciśnień) beside the goods yard: an eight-sided red-brick shaft
// with a wider riveted iron tank on top under a rusty conical roof, the way the railways
// built them for the steam engines' water cranes. The doorway at the bottom is a real gap
// in the walls: you can walk in. Inside it is dark, with an old boiler and pipes; you can
// hide behind the boiler (src/raid/hiding.js spot).
//
// Local frame: the tower stands at the origin, the doorway faces -x (towards the road).
import * as THREE from 'three';
import { rng, toTexture, brickFill, soot, streaks, rust } from './depotTextures.js';

const A = 2.7;                    // outer apothem (centre to the flat of a wall), m
const T = 0.55;                   // wall thickness
const SHAFT = 7.0;                // brick shaft height
const SIDE = 2 * A * Math.tan(Math.PI / 8);   // length of one outer wall
const DOOR = { w: 1.15, h: 2.15 };
const COL = { rust: 0x5a3a26, steel: 0x2b2d27, black: 0x1e1d1b, wood: 0x4a3f2e, concrete: 0x8f8d84, hole: 0x14160f, roof: 0x3a3d36 };
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);

// Red brick, sooty, damp at the foot, streaks from the cornice; one texture for every wall.
function brickTexture(seed) {
  const W = 128, H = 256, s = 64;
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const r = rng(seed);
  brickFill(g, r, 0, 0, W, H, s, { mortar: '#5f5d56', shades: ['#94543c', '#86452f', '#7d4230', '#743c2b', '#94543c'] });
  streaks(g, r, 0, W, 0, { count: 16, len: [30, 120], alpha: [0.1, 0.3] });
  soot(g, 0, 0, W, 30, 0.45);
  rust(g, r, 0, 0, W, H * 0.4, 3, [3, 10]);
  const foot = g.createLinearGradient(0, H, 0, H - 60);       // damp and moss low down
  foot.addColorStop(0, 'rgba(74,79,63,0.7)');
  foot.addColorStop(1, 'rgba(74,79,63,0)');
  g.fillStyle = foot; g.fillRect(0, H - 60, W, 60);
  const t = toTexture(c, { repeat: true });
  return t;
}

// Riveted iron plates, rusting along the seams.
function plateTexture(seed) {
  const W = 128, H = 64;
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const r = rng(seed);
  g.fillStyle = '#5a3a26'; g.fillRect(0, 0, W, H);
  for (let i = 0; i < 40; i++) { g.fillStyle = `rgba(${r() < 0.5 ? '43,37,32' : '110,59,44'},${0.15 + r() * 0.2})`; g.fillRect(r() * W, r() * H, 4 + r() * 18, 3 + r() * 10); }
  g.fillStyle = '#2b2d27';
  g.fillRect(0, 0, 2, H); g.fillRect(0, 0, W, 2); g.fillRect(0, H / 2, W, 1);
  g.fillStyle = '#3e2219';
  for (let x = 6; x < W; x += 8) { g.fillRect(x, 5, 2, 2); g.fillRect(x, H / 2 + 4, 2, 2); }
  streaks(g, r, 0, W, 0, { count: 14, len: [10, 50], color: '40,22,14', alpha: [0.15, 0.4] });
  return toTexture(c, { repeat: true });
}

/** Returns { group, colliders (Box3), sightBoxes, navBoxes, spots (hiding spots), top }. */
export function createWaterTower(x, z, { seed = 5 } = {}) {
  const group = new THREE.Group();
  const r = rng(seed);
  const inner = new THREE.Group();            // built in the local frame, placed at the end
  const brickTex = brickTexture(seed);
  brickTex.repeat.set(SIDE / 2, SHAFT / 4);       // the canvas is 2 x 4 m of brick
  const brick = new THREE.MeshLambertMaterial({ map: brickTex });
  const brickPlain = new THREE.MeshLambertMaterial({ map: brickTexture(seed + 1) });
  const colliders = [], sights = [];
  const addBox = (x0, z0, x1, z1) => {
    const b = { x0: Math.min(x0, x1), z0: Math.min(z0, z1), x1: Math.max(x0, x1), z1: Math.max(z0, z1) };
    return b;
  };
  const boxes = [];       // local flat boxes for colliders / sight (before the tower is moved to x, z)

  // ---- the eight brick walls (the west one has the doorway) ----
  for (let k = 0; k < 8; k++) {
    const ang = (k * Math.PI) / 4;                // wall normal's angle from +x towards +z
    const nx = Math.cos(ang), nz = Math.sin(ang);
    const centre = A - T / 2;
    const wall = new THREE.Group();
    wall.position.set(nx * centre, 0, nz * centre);
    wall.rotation.y = -ang + Math.PI / 2;          // box's x axis runs along the wall
    if (k === 4) {
      // the doorway: two jambs and a lintel over it
      const jamb = (SIDE - DOOR.w) / 2;
      for (const s of [-1, 1]) {
        const j = box(jamb + 0.02, SHAFT, T, brick);
        j.material = brick;
        wall.add(at(j, s * (DOOR.w / 2 + jamb / 2), SHAFT / 2, 0));
      }
      wall.add(at(box(SIDE, SHAFT - DOOR.h, T, brick), 0, DOOR.h + (SHAFT - DOOR.h) / 2, 0));
      wall.add(at(box(DOOR.w + 0.3, 0.14, T + 0.1, 0x7a7870), 0, DOOR.h + 0.07, 0));           // stone lintel
      // the door itself: planks, hanging half open and rotten
      const leaf = new THREE.Group();
      leaf.position.set(-DOOR.w / 2, 0, T / 2);
      leaf.rotation.y = -1.35;                        // swung outwards
      for (let i = 0; i < 5; i++) leaf.add(at(box(0.22, DOOR.h - 0.1 - (i === 3 ? 0.35 : 0), 0.05, i % 2 ? COL.wood : 0x5a4632), 0.12 + i * 0.23, (DOOR.h - 0.1 - (i === 3 ? 0.35 : 0)) / 2 + 0.02, 0));
      leaf.add(at(box(DOOR.w, 0.1, 0.07, COL.rust), DOOR.w / 2, 0.4, 0.02));
      leaf.add(at(box(DOOR.w, 0.1, 0.07, COL.rust), DOOR.w / 2, 1.7, 0.02));
      wall.add(leaf);
      // colliders: the two jambs in world-flat terms (a west wall: normal -x)
      const wx = nx * centre, wz = nz * centre;
      for (const s of [-1, 1]) {
        const cz = wz + s * (DOOR.w / 2 + jamb / 2);
        boxes.push(addBox(wx - T / 2, cz - jamb / 2, wx + T / 2, cz + jamb / 2));
      }
    } else {
      wall.add(at(box(SIDE + 0.04, SHAFT, T, brick), 0, SHAFT / 2, 0));
      const wx = nx * centre, wz = nz * centre;
      if (k % 2 === 0) {
        // a flat facing an axis: one exact box
        const half = SIDE / 2 + 0.02;
        boxes.push(Math.abs(nx) > 0.5 ? addBox(wx - T / 2, wz - half, wx + T / 2, wz + half) : addBox(wx - half, wz - T / 2, wx + half, wz + T / 2));
      } else {
        // a diagonal wall: a staircase of small boxes along it
        const tx = -nz, tz = nx;
        for (const t of [-0.85, 0, 0.85]) boxes.push(addBox(wx + tx * t - 0.35, wz + tz * t - 0.35, wx + tx * t + 0.35, wz + tz * t + 0.35));
      }
    }
    // a dark arched slit window on most walls, high up
    if (k !== 4 && k !== 0) {
      const slit = new THREE.Group();
      slit.position.set(0, 4.6, T / 2 + 0.01);
      slit.add(at(box(0.5, 1.5, 0.04, COL.hole), 0, 0, 0));
      const arch = new THREE.Mesh(new THREE.CylinderGeometry(0.25, 0.25, 0.04, 8, 1, false, 0, Math.PI), lambert(COL.hole));
      arch.rotation.x = Math.PI / 2;
      slit.add(at(arch, 0, 0.75, 0));
      slit.add(at(box(0.62, 0.07, 0.07, 0x7a7870), 0, -0.78, 0.02));                         // stone sill
      wall.add(slit);
      if (k > 4 && k !== 7) wall.add(at(box(0.5, 1.0, 0.04, 0x4a3f2e), 0, 4.6, T / 2 + 0.03)); // boarded up
    }
    inner.add(wall);
  }
  // a stone plinth ring at the foot and a brick cornice under the tank
  const octagon = (rad, h, mat) => {
    const m = new THREE.Mesh(new THREE.CylinderGeometry(rad, rad, h, 8), mat);
    m.rotation.y = Math.PI / 8;
    return m;
  };
  const circ = (a) => a / Math.cos(Math.PI / 8);
  // a stone plinth along every wall but the doorway's
  for (let k = 0; k < 8; k++) {
    if (k === 4) continue;
    const ang = (k * Math.PI) / 4, plinth = box(SIDE + 0.12, 0.6, 0.3, 0x7a7870);
    plinth.position.set(Math.cos(ang) * (A + 0.1), 0.3, Math.sin(ang) * (A + 0.1));
    plinth.rotation.y = -ang + Math.PI / 2;
    inner.add(plinth);
  }
  inner.add(at(octagon(circ(A + 0.3), 0.35, brickPlain), 0, SHAFT + 0.17, 0));
  // a step stone at the doorway
  inner.add(at(box(0.9, 0.12, DOOR.w + 0.5, 0x5f5d56), -(A + 0.1), 0.06, 0));

  // ---- the tank: a riveted iron drum with a conical roof ----
  const plates = plateTexture(seed + 2);
  plates.repeat.set(10, 3);
  const tank = octagon(circ(3.55), 3.0, new THREE.MeshLambertMaterial({ map: plates, flatShading: true }));
  tank.position.set(0, SHAFT + 0.35 + 1.5, 0);
  inner.add(tank);
  for (const y of [0.35, 1.2, 2.5]) inner.add(at(octagon(circ(3.6), 0.09, lambert(COL.steel)), 0, SHAFT + 0.35 + y, 0));   // hoops
  const bottom = new THREE.Mesh(new THREE.CylinderGeometry(circ(3.55), circ(2.9), 0.7, 8), lambert(COL.rust));            // the dished floor of the tank
  bottom.rotation.y = Math.PI / 8;
  inner.add(at(bottom, 0, SHAFT + 0.35 + 0.01, 0));
  const roof = new THREE.Mesh(new THREE.ConeGeometry(circ(3.95), 1.7, 8), lambert(0x4a3f2e));
  roof.rotation.y = Math.PI / 8;
  inner.add(at(roof, 0, SHAFT + 0.35 + 3.0 + 0.85, 0));
  inner.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, 0.7, 6), lambert(COL.steel)), 0, SHAFT + 0.35 + 3.0 + 1.9, 0));  // vent stack
  // the gallery round the tank's foot: a plank ring on brackets with a thin rail, a rust-eaten gap
  const gallery = new THREE.Mesh(new THREE.RingGeometry(circ(3.55) - 0.1, circ(3.55) + 0.6, 8, 1), lambert(COL.wood));
  gallery.rotation.set(-Math.PI / 2, 0, Math.PI / 8);
  inner.add(at(gallery, 0, SHAFT + 0.35 + 0.05, 0));
  // pipes: the riser up the outside, the overflow hanging from the tank, a leaking valve
  const pipe = (len, rad, mat) => new THREE.Mesh(new THREE.CylinderGeometry(rad, rad, len, 7), mat);
  const rustMat = lambert(COL.rust), steelMat = lambert(COL.steel);
  inner.add(at(pipe(SHAFT + 0.4, 0.14, rustMat), A + 0.2, (SHAFT + 0.4) / 2, 1.2));
  for (const y of [1.5, 3.5, 5.5]) inner.add(at(box(0.12, 0.1, 0.4, steelMat), A + 0.12, y, 1.2));
  const over = pipe(2.6, 0.08, rustMat);
  over.rotation.z = 0.3;
  inner.add(at(over, -(A + 1.3), SHAFT + 0.9, -1.8));
  // the water crane's iron arm on the south side, hanging dead (for the engines of old)
  const arm = pipe(3.4, 0.1, steelMat);
  arm.rotation.z = Math.PI / 2 - 0.3;
  inner.add(at(arm, A + 1.5, 3.7, -1.4));

  // ---- inside: floor, old boiler, pipes, a heap of rubbish ----
  const floor = new THREE.Mesh(new THREE.CircleGeometry(A - T + 0.1, 8), lambert(0x5f5d56));
  floor.rotation.x = -Math.PI / 2;
  inner.add(at(floor, 0, 0.025, 0));
  const innerCeil = new THREE.Mesh(new THREE.CircleGeometry(A - T, 8), lambert(0x14160f));
  innerCeil.rotation.x = Math.PI / 2;
  inner.add(at(innerCeil, 0, SHAFT - 0.01, 0));
  const boiler = new THREE.Group();
  const drum = new THREE.Mesh(new THREE.CylinderGeometry(0.62, 0.62, 1.9, 12), new THREE.MeshLambertMaterial({ color: COL.rust, flatShading: true }));
  drum.rotation.x = Math.PI / 2;
  boiler.add(at(drum, 0, 0.75, 0));
  for (const dz of [-0.6, 0, 0.6]) {
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.64, 0.64, 0.07, 12), steelMat);
    band.rotation.x = Math.PI / 2;
    boiler.add(at(band, 0, 0.75, dz));
  }
  boiler.add(at(box(0.3, 0.75, 0.3, steelMat), 0, 1.4, 0.1));                       // dome stub
  boiler.add(at(box(0.9, 0.12, 2.0, COL.wood), 0, 0.06, 0));                         // sleepers under it
  boiler.position.set(0.95, 0, 0.2);
  boiler.rotation.y = 0.12;
  inner.add(boiler);
  for (const [px, pz, h] of [[-0.9, 1.6, 2.6], [-1.5, 1.2, 3.4], [1.5, 1.3, 2.2]]) inner.add(at(pipe(h, 0.06, steelMat), px, h / 2, pz));
  const rubbish = new THREE.Mesh(new THREE.IcosahedronGeometry(0.5, 0), lambert(0x2b2520));
  rubbish.scale.set(1.3, 0.5, 1);
  inner.add(at(rubbish, -1.1, 0.12, -1.3));
  for (let i = 0; i < 6; i++) {                                                     // old bottles and a bucket
    const b = box(0.1, 0.22, 0.1, [0x3d4232, 0x5a4632, 0x6a6458][i % 3]);
    b.rotation.set(r() * 3, r() * 3, 0);
    inner.add(at(b, -1.4 + r() * 1.2, 0.1, -0.3 + r() * 1.4));
  }

  // ---- everything is placed in the world ----
  inner.position.set(x, 0, z);
  group.add(inner);
  group.updateMatrixWorld(true);
  for (const b of boxes) {
    colliders.push(new THREE.Box3(new THREE.Vector3(b.x0 + x, 0, b.z0 + z), new THREE.Vector3(b.x1 + x, SHAFT, b.z1 + z)));
    sights.push({ x0: b.x0 + x, z0: b.z0 + z, x1: b.x1 + x, z1: b.z1 + z });
  }
  // the boiler stands in the way too, and hides you from the doorway
  const bw = new THREE.Box3().setFromObject(boiler);
  bw.min.y = 0;
  colliders.push(bw);
  sights.push({ x0: bw.min.x, z0: bw.min.z, x1: bw.max.x, z1: bw.max.z });
  // the guards walk round the whole tower, but not in (the tank overhangs a bit)
  const nav = [{ x0: x - A - 0.4, z0: z - A - 0.4, x1: x + A + 0.4, z1: z + A + 0.4 }];

  // the hiding spot: behind the boiler, crouched in the dark
  const hit = new THREE.Mesh(new THREE.BoxGeometry(1.7, 1.7, 2.3), new THREE.MeshBasicMaterial({ visible: false }));
  boiler.add(at(hit, 0, 0.85, 0));
  hit.userData.noMerge = true;
  group.updateMatrixWorld(true);
  const spots = [{
    hit, look: 'crack', text: 'Schowaj się za kotłem',
    inside: new THREE.Vector3(x + 1.85, 1.05, z + 0.25),                            // crouched behind it, against the east wall
    out: new THREE.Vector3(x - 0.5, 0, z + 0.3),
  }];
  // Floor and the step stone at the doorway (guards walk round the tower, so this is for completeness).
  const heightAt = (wx, wz) => {
    const dx = wx - x, dz = wz - z;
    if (Math.abs(dx + A + 0.1) < 0.45 && Math.abs(dz) < (DOOR.w + 0.5) / 2) return 0.12;
    return Math.hypot(dx, dz) < A - T + 0.1 ? 0.025 : null;
  };
  return { group, colliders, sightBoxes: sights, navBoxes: nav, spots, heightAt, doorAt: new THREE.Vector3(x - A - 0.8, 0, z) };
}
