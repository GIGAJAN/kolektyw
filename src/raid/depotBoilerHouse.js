// The dead boiler house (КОТЕЛЬНАЯ) in the depot's south-west corner (#300): a small Soviet
// red-brick hut with a rusty sheet gable roof, a green steel door on its north side (the side
// that faces the coal heap), arched windows (one boarded up), a plank coal lean-to on the east
// side and, free-standing to the west, a tall tapering brick chimney joined to the house by a
// low flue duct. Cold and silent. You can walk in (the door starts ajar, F works it); inside
// is depotBoilerHouseInside.js. Built straight in world coordinates (numbers: src/data/depotBoilerHouse.js).
// Guards walk round it and can't see through its walls (only through the open door).
import * as THREE from 'three';
import { BOILER_HOUSE as B } from '../data/depotBoilerHouse.js';
import { makeDoor } from './doors.js';
import { COL, mat, slab, canvasTex, tiledBox, cutRect } from './depotOfficeParts.js';
import { rng, toTexture, brickFill, soot, streaks, rust, rustyPaintTexture, plainBrickTexture } from './depotTextures.js';
import { makeSign } from '../ui/decor/place.js';
import { createCoalHeap } from './depotCoal.js';
import { buildInside } from './depotBoilerHouseInside.js';

const HOLE = 0x14160f, DARK_BRICK = 0x743c2b, STONE = 0x7a7870, PLANK = 0x4a3f2e, FRAME = 0x5a4632;
const BRICK_TILE = { u: 2, v: B.eaves };     // one brick texture covers a 2 m wide wall, foot to eaves

// Red brick, sooty near the top, damp at the foot: one texture, 2 m x eaves tall.
function brickTexture(seed) {
  const W = 128, H = Math.round(B.eaves * 64);
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const r = rng(seed);
  brickFill(g, r, 0, 0, W, H, 64, { mortar: '#5f5d56', shades: ['#94543c', '#86452f', '#7d4230', '#743c2b', '#94543c'] });
  streaks(g, r, 0, W, 0, { count: 14, len: [30, 120], alpha: [0.1, 0.3] });
  soot(g, 0, 0, W, 50, 0.5);
  rust(g, r, 0, 0, W, H * 0.3, 2, [3, 8]);
  const foot = g.createLinearGradient(0, H, 0, H - 70);
  foot.addColorStop(0, 'rgba(74,79,63,0.7)');
  foot.addColorStop(1, 'rgba(74,79,63,0)');
  g.fillStyle = foot; g.fillRect(0, H - 70, W, 70);
  return toTexture(c, { repeat: true });
}

// Vertical planks, a few darker, with gaps: 0.8 m square.
function plankTexture() {
  const r = rng(77);
  return canvasTex(64, 64, (g) => {
    g.fillStyle = '#2b2520'; g.fillRect(0, 0, 64, 64);
    const shades = ['#4a3f2e', '#4a3f2e', '#3f3626', '#5a4632'];
    for (let i = 0; i < 4; i++) {
      g.fillStyle = shades[Math.floor(r() * shades.length)]; g.fillRect(i * 16 + 1, 0, 14, 64);
      g.fillStyle = 'rgba(20,22,15,0.35)'; g.fillRect(i * 16 + 3 + r() * 6, r() * 50, 2, 8 + r() * 14);
    }
  }, { repeat: true });
}

const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };

export function createBoilerHouse() {
  const group = new THREE.Group();
  const colliders = [];
  const solid = (x0, x1, y0, y1, z0, z1) => colliders.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1)));
  const brickMat = new THREE.MeshLambertMaterial({ map: brickTexture(11) });
  const plainTex = plainBrickTexture(12); plainTex.repeat.set(1, 1);
  const plainMat = new THREE.MeshLambertMaterial({ map: plainTex });
  const brick = (x0, x1, y0, y1, z0, z1, m = brickMat, tile = BRICK_TILE) => {
    const mesh = new THREE.Mesh(tiledBox(x0, x1, y0, y1, z0, z1, tile), m);
    mesh.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    group.add(mesh);
    return mesh;
  };
  const T = B.wall, E = B.eaves;
  const zc = (B.z0 + B.z1) / 2;                       // ridge line
  const xi0 = B.x0 + T, xi1 = B.x1 - T, zi0 = B.z0 + T, zi1 = B.z1 - T;   // inside faces
  const WIN = B.window, winTop = WIN.sill + WIN.rect;
  const D = B.door;

  // ---- walls: brick with the door and window holes cut out ----
  const holes = (list, along) => list.map((w) => ({ a0: w[along] - WIN.w / 2, a1: w[along] + WIN.w / 2, y0: WIN.sill, y1: winTop }));
  const doorHole = { a0: D.x - D.w / 2, a1: D.x + D.w / 2, y0: 0, y1: D.h, door: true };
  const wallDefs = [
    { name: 'north', alongX: true, c: B.z1 - T / 2, a0: B.x0, a1: B.x1, holes: [doorHole, ...holes(B.windowsNorth, 'x')] },
    { name: 'south', alongX: true, c: B.z0 + T / 2, a0: B.x0, a1: B.x1, holes: [] },
    { name: 'west', alongX: false, c: B.x0 + T / 2, a0: zi0, a1: zi1, holes: [] },
    { name: 'east', alongX: false, c: B.x1 - T / 2, a0: zi0, a1: zi1, holes: holes(B.windowsEast, 'z') },
  ];
  const box = (wd, a0, a1, y0, y1, p0, p1) => (wd.alongX ? [a0, a1, y0, y1, p0, p1] : [p0, p1, y0, y1, a0, a1]);
  for (const wd of wallDefs) {
    for (const r of cutRect(wd.a0, wd.a1, 0, E, wd.holes)) {
      const [x0, x1, y0, y1, z0, z1] = box(wd, r.a0, r.a1, r.y0, r.y1, wd.c - T / 2, wd.c + T / 2);
      brick(x0, x1, y0, y1, z0, z1);
    }
    // what you bump into: the whole wall, windows included (they have bars and boards), less the doorway
    for (const r of cutRect(wd.a0, wd.a1, 0, E, wd.holes.filter((h) => h.door))) solid(...box(wd, r.a0, r.a1, r.y0, r.y1, wd.c - T / 2, wd.c + T / 2));
  }
  // a stone plinth round the foot (the door leaves a gap)
  const P = B.plinth, pp = 0.06;
  const plinthBox = (x0, x1, z0, z1) => slab(group, STONE, x0, x1, 0, P, z0, z1);
  plinthBox(B.x0 - pp, D.x - D.w / 2, B.z1 - T / 2, B.z1 + pp);
  plinthBox(D.x + D.w / 2, B.x1 + pp, B.z1 - T / 2, B.z1 + pp);
  plinthBox(B.x0 - pp, B.x1 + pp, B.z0 - pp, B.z0 + T / 2);
  plinthBox(B.x0 - pp, B.x0 + T / 2, B.z0, B.z1);
  plinthBox(B.x1 - T / 2, B.x1 + pp, B.z0, B.z1);

  // ---- gable ends (west and east walls rise to the ridge) ----
  const half = (B.z1 - B.z0) / 2;
  const gableShape = new THREE.Shape([new THREE.Vector2(B.z0, E), new THREE.Vector2(B.z1, E), new THREE.Vector2(zc, B.ridge)]);
  for (const x of [B.x0 + T, B.x1]) {
    const geo = new THREE.ExtrudeGeometry(gableShape, { depth: T, bevelEnabled: false });
    geo.rotateY(-Math.PI / 2);                    // shape x -> world z, depth -> -x
    const gm = new THREE.MeshLambertMaterial({ map: plainTex.clone() });
    gm.map.repeat.set(1, 1);
    group.add(at(new THREE.Mesh(geo, gm), x, 0, 0));
  }

  // ---- roof: two sheets of rusty iron over a ridge, ribs along the slope ----
  const rise = B.ridge - E, run = half + B.overhang;
  const slope = Math.atan2(rise, half), sheetL = Math.hypot(run, rise * run / half);
  const roofTex = rustyPaintTexture('#5a3a26', 13, { amount: 1.5 });
  roofTex.wrapS = roofTex.wrapT = THREE.RepeatWrapping;
  roofTex.repeat.set(4, 1);
  const roofMat = new THREE.MeshLambertMaterial({ map: roofTex, flatShading: true });
  const roofW = B.x1 - B.x0 + 2 * B.overhang;
  const eaveY = E - B.overhang * rise / half;
  for (const s of [1, -1]) {                       // +1 = north slope
    const sheet = new THREE.Group();
    sheet.position.set((B.x0 + B.x1) / 2, (eaveY + B.ridge) / 2 + 0.04, zc + s * run / 2);
    sheet.rotation.x = s * slope;
    sheet.add(new THREE.Mesh(new THREE.BoxGeometry(roofW, 0.08, sheetL), roofMat));
    for (let x = -roofW / 2 + 0.4; x < roofW / 2; x += 0.8) sheet.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.05, sheetL), mat(COL.steel)), x, 0.05, 0));
    group.add(sheet);
  }
  slab(group, COL.steel, B.x0 - B.overhang, B.x1 + B.overhang, B.ridge - 0.02, B.ridge + 0.14, zc - 0.16, zc + 0.16);   // ridge cap

  // ---- door (doors.js: F), its lintel and the stencilled sign ----
  const door = makeDoor({ alongX: true, mid: D.x, fixed: B.z1 - T / 2, width: D.w, height: D.h, T, mat: mat(0x3f5a4a), steel: true, ajar: D.ajar });
  slab(door.group, COL.rust, 0.05, D.w - 0.11, 0.05, 0.35, 0.026, 0.034);        // a rusty kick plate
  slab(door.group, COL.rust, 0.05, D.w - 0.11, 1.0, 1.08, 0.026, 0.034);
  door.group.userData.noMerge = true;
  door.group.userData.acoustic = 'metal';
  group.add(door.group);
  slab(group, STONE, D.x - D.w / 2 - 0.1, D.x + D.w / 2 + 0.1, D.h, D.h + 0.14, B.z1 - T, B.z1 + 0.05);      // stone lintel
  const sign = makeSign('boiler', 2.0);
  sign.position.set(D.x, D.h + 0.7, B.z1 + 0.012);
  group.add(sign);

  // ---- windows: dark half-round tops, bars, boards, stone sills ----
  const dark = mat(HOLE);
  const arch = () => {
    const m = new THREE.Mesh(new THREE.CircleGeometry(WIN.w / 2, 10, 0, Math.PI), dark);
    return m;
  };
  const windowAt = (cx, cz, alongX, boarded) => {
    // local frame: u along the wall, n out of the house (north or east)
    const g = new THREE.Group();
    g.position.set(cx, 0, cz);
    g.rotation.y = alongX ? 0 : Math.PI / 2;
    const wallC = alongX ? B.z1 - T / 2 : B.x1 - T / 2;
    const off = (alongX ? wallC - cz : wallC - cx);                 // wall centre relative to the group, along n
    for (const n of [off + T / 2 + 0.006, off - T / 2 - 0.036]) {     // outer face, and in front of the inner skin
      const a = arch();
      a.position.set(0, winTop, n);
      if (n < off) a.rotation.y = Math.PI;
      g.add(a);
    }
    g.add(at(new THREE.Mesh(new THREE.BoxGeometry(WIN.w + 0.3, 0.1, 0.5), mat(STONE)), 0, WIN.sill - 0.03, off + T / 2 + 0.08));   // sill
    if (boarded) {
      for (let i = 0; i < 4; i++) {
        const p = new THREE.Mesh(new THREE.BoxGeometry(WIN.w + 0.2, 0.2, 0.05), mat(i % 2 ? PLANK : FRAME));
        p.position.set(0, WIN.sill + 0.15 + i * 0.32, off + T / 2 + 0.03);
        p.rotation.z = (i - 1.5) * 0.03;
        g.add(p);
      }
      g.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.1, WIN.rect + 0.1, 0.06), mat(FRAME)), -WIN.w / 2 + 0.05, WIN.sill + WIN.rect / 2, off + T / 2 + 0.03));
    } else {
      for (let i = -2; i <= 2; i++) g.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.03, WIN.rect, 0.03), mat(COL.steel)), i * 0.25, WIN.sill + WIN.rect / 2, off));   // bars
      g.add(at(new THREE.Mesh(new THREE.BoxGeometry(WIN.w, 0.04, 0.04), mat(COL.steel)), 0, WIN.sill + WIN.rect * 0.55, off));
    }
    group.add(g);
  };
  for (const w of B.windowsNorth) windowAt(w.x, 0, true, w.boarded);
  for (const w of B.windowsEast) windowAt(0, w.z, false, false);

  // ---- the chimney and its flue duct ----
  const C = B.chimney, ph = C.plinth / 2;
  brick(C.x - ph, C.x + ph, 0, C.plinthH, C.z - ph, C.z + ph, plainMat, { u: 1, v: 1 });
  slab(group, STONE, C.x - ph - 0.06, C.x + ph + 0.06, C.plinthH, C.plinthH + 0.1, C.z - ph - 0.06, C.z + ph + 0.06);
  const shaftH = C.height - C.plinthH - 0.1;
  const shaftTex = plainBrickTexture(14);
  shaftTex.repeat.set(5, shaftH);
  const shaftBase = C.plinthH + 0.1;
  const shaft = new THREE.Mesh(new THREE.CylinderGeometry(C.rTop, C.rBottom, shaftH, C.sides, 1, true), new THREE.MeshLambertMaterial({ map: shaftTex, flatShading: true }));
  group.add(at(shaft, C.x, shaftBase + shaftH / 2, C.z));
  const radiusAt = (y) => C.rBottom + (C.rTop - C.rBottom) * (y - shaftBase) / shaftH;
  for (const y of C.hoops) {                       // three iron hoops
    const r = radiusAt(y) + 0.04;
    group.add(at(new THREE.Mesh(new THREE.CylinderGeometry(r, r, 0.12, C.sides), mat(COL.steel)), C.x, y, C.z));
  }
  group.add(at(new THREE.Mesh(new THREE.CylinderGeometry(C.rTop + 0.1, C.rTop + 0.02, 1.0, C.sides), mat(DARK_BRICK)), C.x, C.height - 0.5, C.z));   // dark cap band
  const top = new THREE.Mesh(new THREE.CircleGeometry(C.rTop - 0.05, C.sides), dark);
  top.rotation.x = -Math.PI / 2;
  group.add(at(top, C.x, C.height + 0.001, C.z));
  // iron rungs stapled up the east face (decor: you don't climb them)
  const rungs = mat(COL.steel);
  for (let y = C.rungsFrom; y < C.height - 1.2; y += C.rungStep) {
    const r = radiusAt(y);
    group.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.04, 0.4), rungs), C.x + r + 0.12, y, C.z));
    for (const s of [-1, 1]) group.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.04, 0.04), rungs), C.x + r + 0.05, y, C.z + s * 0.18));
  }
  // flue duct: low brick channel from the plinth to the house's west wall
  const dz = B.chimney.z, dw = B.duct.w / 2;
  brick(C.x + ph, B.x0, 0, B.duct.h, dz - dw, dz + dw, plainMat, { u: 1, v: 1 });
  slab(group, STONE, C.x + ph, B.x0, B.duct.h, B.duct.h + 0.08, dz - dw - 0.06, dz + dw + 0.06);
  solid(C.x - ph, C.x + ph, 0, C.height, C.z - ph, C.z + ph);
  solid(C.x + ph, B.x0, 0, B.duct.h + 0.08, dz - dw - 0.06, dz + dw + 0.06);

  // ---- coal lean-to on the east side ----
  const L = B.leanTo, slopeL = Math.atan2(L.hHigh - L.hLow, L.x1 - L.x0);
  const plankTex = plankTexture();
  const planks = new THREE.MeshLambertMaterial({ map: plankTex });
  const eastWall = new THREE.Mesh(tiledBox(L.x1 - 0.1, L.x1, 0, L.hLow, L.z0, L.z1, { u: 0.8, v: 0.8 }), planks);
  eastWall.position.set(L.x1 - 0.05, L.hLow / 2, (L.z0 + L.z1) / 2);
  group.add(eastWall);
  solid(L.x1 - 0.1, L.x1, 0, L.hLow, L.z0, L.z1);
  const trap = new THREE.Shape([new THREE.Vector2(L.x0, 0), new THREE.Vector2(L.x1, 0), new THREE.Vector2(L.x1, L.hLow), new THREE.Vector2(L.x0, L.hHigh)]);
  const southMat = new THREE.MeshLambertMaterial({ map: plankTex.clone() });
  southMat.map.repeat.set(1.25, 1.25);
  group.add(at(new THREE.Mesh(new THREE.ExtrudeGeometry(trap, { depth: 0.1, bevelEnabled: false }), southMat), 0, 0, L.z0));
  solid(L.x0, L.x1, 0, L.hHigh, L.z0, L.z0 + 0.1);
  // the roof: tar paper on boards, falling from the house wall away from it
  const rl = Math.hypot(L.x1 + 0.3 - L.x0, (L.hHigh - L.hLow) * (L.x1 + 0.3 - L.x0) / (L.x1 - L.x0));
  const roof = new THREE.Group();
  roof.position.set((L.x0 + L.x1 + 0.3) / 2, (L.hHigh + L.hLow - 0.32 * 0.3) / 2 + 0.04, (L.z0 + L.z1) / 2);
  roof.rotation.z = -slopeL;
  roof.add(new THREE.Mesh(new THREE.BoxGeometry(rl, 0.07, L.z1 - L.z0 + 0.4), mat(0x2a2926)));
  for (const x of [-0.8, 0, 0.8]) roof.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.02, L.z1 - L.z0 + 0.4), mat(0x1e1d1b)), x, 0.045, 0));   // tar paper seams
  group.add(roof);
  slab(group, PLANK, L.x1 - 0.2, L.x1 - 0.06, 0, L.hLow, L.z1 - 0.14, L.z1);       // front post
  // the coal: a heap tipped in through the open front (without the shovel: that one is inside)
  const heap = createCoalHeap(63);
  heap.remove(heap.children[heap.children.length - 1]);
  heap.scale.setScalar(0.55);
  heap.position.set(24.8, 0, -53.0);
  heap.rotation.y = 1.3;
  group.add(heap);
  solid(23.8, 25.8, 0, 0.8, -53.9, -52.1);

  // ---- inside ----
  const inside = buildInside({ group, xi0, xi1, zi0, zi1 });

  group.userData.acoustic = 'brick';
  return {
    group,
    doors: [door],
    colliders: [...colliders, ...inside.colliders],
    sightBoxes: [
      { x0: B.x0, z0: B.z0, x1: B.x1, z1: B.z1, seal: { at: { x: D.x, z: B.z1 }, half: D.w / 2 + 0.1, roofY: B.ridge + 0.2, seeY: 99, doors: [door] } },
      { x0: C.x - ph, z0: C.z - ph, x1: C.x + ph, z1: C.z + ph },
      { x0: L.x1 - 0.1, z0: L.z0, x1: L.x1, z1: L.z1 },
      { x0: L.x0, z0: L.z0, x1: L.x1, z1: L.z0 + 0.1 },
      ...inside.sightBoxes,
    ],
    // guards walk round the house with its lean-to, and the chimney with its duct (to the fence)
    navBoxes: [
      { x0: B.x0 - B.navPad, z0: B.z0 - 1.2, x1: L.x1 + 0.3, z1: B.z1 + B.navPad },
      { x0: C.x - ph - B.navPad, z0: C.z - ph - 1.6, x1: B.x0, z1: C.z + ph + B.navPad },
    ],
    spots: inside.spots,
    lootSpots: B.loot,
  };
}
