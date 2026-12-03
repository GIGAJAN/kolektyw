// The OKT guards' hut (kanciapa): a small grey-brick booth with a tar-paper roof,
// about 5 × 6 m (30 m²). Inside: green oil-paint lamperia under whitewash, a koza
// (little iron stove) with its pipe through the roof, an old sofa, an old Soviet
// tube TV on a stand, a table with a radio on it and two stools.
//
// It only builds and lights the place. Who sits where (asleep on the sofa, or two of
// them drinking at the table) is decided in depot.js and played out in guardAI.js.
//
// The hut is not rotated: the door is always in the +x wall, so place it with its
// front towards the tracks. Everything it hands out (seats, door, colliders) is in
// world coordinates once place() has been called.
import * as THREE from 'three';

// Palette (docs/MOODBOARD.md, "Colour palette" and "Places"): grey silicate brick,
// tar paper, green lamperia under dirty whitewash, worn sofa fabric, plank wood.
const COL = {
  brick: 0x85837b, brickDark: 0x7a786f, mortar: 0x5f5d56,
  tar: 0x2a2926, tarSeam: 0x1e1d1b,
  lamperia: 0x4f6b4c, lamperiaEdge: 0x2f4a2e, whitewash: 0xb5b1a0,
  floor: 0x5a4632, wood: 0x5a4632, woodDark: 0x41352a,
  steel: 0x2b2d27, rust: 0x5a3a26, glow: 0xff8a3c,
  sofa: 0x5b3a30, sofaWorn: 0x4a2f27, blanket: 0x8a9174,
  screen: 0x14160f, screenOn: 0x8fa3b0, knob: 0x26221b,
  radio: 0x4a4f3f, dial: 0xe8dfc8, cloth: 0x2b2d27,
  bottle: 0x42603c, glass: 0xa7adaf, bread: 0x8a6a42, paper: 0xcdb98a, ink: 0x26221b,
};

// Outer size and wall thickness.
const W = 5;     // along x (door wall to back wall)
const D = 6;     // along z
const T = 0.25;
const IX = W / 2 - T, IZ = D / 2 - T;   // interior half sizes
const H_FRONT = 2.55, H_BACK = 2.3;     // mono-pitch roof: high at the door, low at the back
const DOOR = { z0: -2.5, z1: -1.5, h: 2.0 };
const WINDOW = { x0: -0.6, x1: 0.4, y0: 1.1, y1: 1.8 };

const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });

// Grey brick, drawn once on a tiny canvas and tiled. Pixelated up close (PS1 look).
let brickTex = null;
function brickTexture() {
  if (brickTex) return brickTex;
  const c = document.createElement('canvas');
  c.width = 64; c.height = 32;
  const g = c.getContext('2d');
  g.fillStyle = '#' + COL.mortar.toString(16).padStart(6, '0');
  g.fillRect(0, 0, 64, 32);
  const shades = ['#85837b', '#7f7d75', '#8b8981', '#7a786f'];
  for (let row = 0; row < 4; row++) {
    const off = row % 2 ? 16 : 0;
    for (let i = -1; i < 3; i++) {
      g.fillStyle = shades[(row * 3 + i + 4) % shades.length];
      g.fillRect(off + i * 32 + 1, row * 8 + 1, 30, 6);
    }
  }
  brickTex = new THREE.CanvasTexture(c);
  brickTex.magFilter = THREE.NearestFilter;   // crisp up close; mipmaps far away, or it shimmers
  brickTex.wrapS = brickTex.wrapT = THREE.RepeatWrapping;
  brickTex.colorSpace = THREE.SRGBColorSpace;
  return brickTex;
}

// A small stencilled plate over the door. Invented text, no real emblem.
function signPlate() {
  const c = document.createElement('canvas');
  c.width = 128; c.height = 32;
  const g = c.getContext('2d');
  g.fillStyle = '#cdb98a';
  g.fillRect(0, 0, 128, 32);
  g.fillStyle = '#26221b';
  g.font = 'bold 20px monospace';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.fillText('ОХРАНА', 64, 17);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.22, 0.88), [
    new THREE.MeshLambertMaterial({ map: tex }), lambert(COL.paper), lambert(COL.paper),
    lambert(COL.paper), lambert(COL.paper), lambert(COL.paper),
  ]);
}

export function createGuardHut() {
  const group = new THREE.Group();
  const solids = [];      // meshes the player bumps into
  const add = (mesh, x, y, z, parent = group) => { mesh.position.set(x, y, z); parent.add(mesh); return mesh; };
  const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof c === 'number' ? lambert(c) : c);
  const cyl = (r0, r1, h, c, seg = 10) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), lambert(c));

  // ---- walls (brick outside) ----
  function brickPiece(x0, x1, y0, y1, z0, z1, solid = true) {
    const w = x1 - x0, h = y1 - y0, d = z1 - z0;
    const tex = brickTexture().clone();
    tex.needsUpdate = true;
    tex.repeat.set(Math.max(w, d) / 0.5, h / 0.3);
    const m = add(box(w, h, d, new THREE.MeshLambertMaterial({ map: tex })), (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    if (solid) solids.push(m);
    return m;
  }
  const hx = W / 2, hz = D / 2;
  // back (-x) and the two sides
  brickPiece(-hx, -hx + T, 0, H_BACK, -hz, hz);
  brickPiece(-hx, hx, 0, 2.4, hz - T, hz);
  // -z side, with the window
  brickPiece(-hx, WINDOW.x0, 0, 2.4, -hz, -hz + T);
  brickPiece(WINDOW.x1, hx, 0, 2.4, -hz, -hz + T);
  brickPiece(WINDOW.x0, WINDOW.x1, 0, WINDOW.y0, -hz, -hz + T);
  brickPiece(WINDOW.x0, WINDOW.x1, WINDOW.y1, 2.4, -hz, -hz + T, false);
  // front (+x), with the door
  brickPiece(hx - T, hx, 0, H_FRONT, -hz, DOOR.z0);
  brickPiece(hx - T, hx, 0, H_FRONT, DOOR.z1, hz);
  brickPiece(hx - T, hx, DOOR.h, H_FRONT, DOOR.z0, DOOR.z1, false);
  // a concrete step and a bit of plinth so it sits on the ground
  add(box(0.5, 0.12, 1.3, 0x5f5d56), hx + 0.25, 0.06, (DOOR.z0 + DOOR.z1) / 2);

  // Window: dirty glass that glows faintly when the stove is lit, and a plank frame.
  const glassMat = new THREE.MeshBasicMaterial({ color: 0x6a4a2a, transparent: true, opacity: 0.75 }); // stove-lit from inside
  add(box(WINDOW.x1 - WINDOW.x0, WINDOW.y1 - WINDOW.y0, 0.02, glassMat), (WINDOW.x0 + WINDOW.x1) / 2, (WINDOW.y0 + WINDOW.y1) / 2, -hz + T / 2);
  add(box(0.04, WINDOW.y1 - WINDOW.y0, 0.05, COL.woodDark), (WINDOW.x0 + WINDOW.x1) / 2, (WINDOW.y0 + WINDOW.y1) / 2, -hz + T / 2);
  add(box(WINDOW.x1 - WINDOW.x0 + 0.1, 0.05, T + 0.08, COL.woodDark), (WINDOW.x0 + WINDOW.x1) / 2, WINDOW.y0 - 0.02, -hz + T / 2);

  // The door: planks, left half open outwards.
  const doorPivot = new THREE.Group();
  doorPivot.position.set(hx, 0, DOOR.z1);
  doorPivot.rotation.y = -1.15;
  group.add(doorPivot);
  const leaf = add(box(0.05, DOOR.h - 0.04, DOOR.z1 - DOOR.z0 - 0.04, COL.wood), 0.03, DOOR.h / 2, -(DOOR.z1 - DOOR.z0) / 2, doorPivot);
  for (const y of [0.35, 1.0, 1.65]) add(box(0.03, 0.08, 0.9, COL.woodDark), 0.06, y, -0.5, doorPivot);
  add(box(0.05, 0.04, 0.12, COL.rust), 0.08, 1.0, -0.85, doorPivot);
  void leaf;

  const sign = signPlate();
  add(sign, hx + 0.02, DOOR.h + 0.25, (DOOR.z0 + DOOR.z1) / 2);

  // ---- roof: tar paper (papa) on a plank deck, sloping to the back ----
  const slope = Math.atan2(H_FRONT - H_BACK, W);
  const roof = new THREE.Group();
  roof.position.set(0, (H_FRONT + H_BACK) / 2 + 0.06, 0);
  roof.rotation.z = slope;
  group.add(roof);
  add(box(W + 0.5, 0.1, D + 0.5, COL.tar), 0, 0, 0, roof);
  // seams where the strips of tar paper overlap, and the tacked-down edge
  for (let z = -D / 2; z <= D / 2; z += 0.95) add(box(W + 0.52, 0.02, 0.05, COL.tarSeam), 0, 0.055, z, roof);
  add(box(0.06, 0.14, D + 0.52, COL.tarSeam), (W + 0.5) / 2, -0.02, 0, roof);
  // Brick filling the sloped gap between the side walls and the roof.
  for (const z of [-hz + T / 2, hz - T / 2]) {
    const tex = brickTexture().clone();
    tex.needsUpdate = true;
    tex.repeat.set(W / 0.5, 1);
    add(box(W, 0.3, T, new THREE.MeshLambertMaterial({ map: tex })), 0, -0.2, z, roof);
  }

  // ---- inside ----
  add(box(IX * 2, 0.04, IZ * 2, COL.floor), 0, 0.02, 0);
  for (let x = -IX + 0.3; x < IX; x += 0.6) add(box(0.015, 0.045, IZ * 2, COL.woodDark), x, 0.025, 0);
  add(box(IX * 2, 0.03, IZ * 2, COL.whitewash), 0, 2.28, 0);   // ceiling

  // Lamperia: oil paint up to ~1.4 m, a dark line, then whitewash. Painted on the inner face
  // of each wall, skipping the door and the window.
  const LAMP = 1.4;
  function paint(face, u0, u1, holes = []) {
    // face: 'back' | 'front' | 'left' (-z) | 'right' (+z); u runs along the wall.
    const bands = [[0.04, LAMP, COL.lamperia], [LAMP, LAMP + 0.04, COL.lamperiaEdge], [LAMP + 0.04, 2.26, COL.whitewash]];
    for (const [y0, y1, c] of bands) {
      let segs = [[u0, u1]];
      for (const hole of holes) {
        if (hole.y1 <= y0 || hole.y0 >= y1) continue;
        segs = segs.flatMap(([a, b]) => {
          const out = [];
          if (hole.u0 > a) out.push([a, Math.min(b, hole.u0)]);
          if (hole.u1 < b) out.push([Math.max(a, hole.u1), b]);
          return out.filter(([p, q]) => q - p > 0.01);
        });
      }
      for (const [a, b] of segs) {
        const len = b - a, mid = (a + b) / 2, h = y1 - y0, y = (y0 + y1) / 2;
        if (face === 'back') add(box(0.012, h, len, c), -IX + 0.006, y, mid);
        if (face === 'front') add(box(0.012, h, len, c), IX - 0.006, y, mid);
        if (face === 'left') add(box(len, h, 0.012, c), mid, y, -IZ + 0.006);
        if (face === 'right') add(box(len, h, 0.012, c), mid, y, IZ - 0.006);
      }
    }
  }
  paint('back', -IZ, IZ);
  paint('right', -IX, IX);
  paint('left', -IX, IX, [{ u0: WINDOW.x0, u1: WINDOW.x1, y0: WINDOW.y0, y1: WINDOW.y1 }]);
  paint('front', -IZ, IZ, [{ u0: DOOR.z0, u1: DOOR.z1, y0: 0, y1: DOOR.h }]);

  // A calendar over the sofa and a coat hook by the door: small signs that people live here.
  add(box(0.01, 0.42, 0.3, COL.paper), -IX + 0.02, 1.75, 1.0);
  add(box(0.011, 0.12, 0.26, COL.sofaWorn), -IX + 0.025, 1.88, 1.0);
  add(box(0.05, 0.05, 0.05, COL.rust), IX - 0.04, 1.75, -1.2);

  // ---- the koza: a little iron stove in the corner, its pipe out through the roof ----
  const stove = new THREE.Group();
  stove.position.set(-IX + 0.42, 0, -IZ + 0.42);
  group.add(stove);
  const stoveBody = add(box(0.5, 0.5, 0.6, COL.steel), 0, 0.42, 0, stove);
  solids.push(stoveBody);
  for (const [sx, sz] of [[-0.2, -0.24], [0.2, -0.24], [-0.2, 0.24], [0.2, 0.24]]) add(box(0.05, 0.17, 0.05, COL.steel), sx, 0.085, sz, stove);
  add(box(0.02, 0.2, 0.26, COL.rust), 0.26, 0.43, 0, stove);                    // the door
  const glowMat = new THREE.MeshBasicMaterial({ color: COL.glow });
  add(box(0.025, 0.03, 0.2, glowMat), 0.27, 0.36, 0, stove);                     // the fire showing at the gap
  const pipeH = 2.6;
  add(cyl(0.065, 0.065, pipeH, COL.steel, 8), -0.05, 0.67 + pipeH / 2, 0, stove);
  add(cyl(0.11, 0.11, 0.05, COL.steel, 8), -0.05, 0.67 + pipeH + 0.02, 0, stove);
  add(cyl(0.11, 0.08, 0.14, COL.rust, 8), 0.02, 0.75, 0.1, stove);               // the kettle on top
  // firewood on the floor next to it
  for (let i = 0; i < 4; i++) {
    const log = add(cyl(0.05, 0.05, 0.42, COL.woodDark, 6), 0.5, 0.06 + (i > 1 ? 0.09 : 0), -0.12 + (i % 2) * 0.12 + (i > 1 ? 0.06 : 0), stove);
    log.rotation.x = Math.PI / 2;
  }
  // The only warm light in here: flickers with the fire.
  const fire = new THREE.PointLight(COL.glow, 2.2, 7, 1.6);
  fire.position.set(0.55, 0.55, 0.1);
  fire.userData.castsShadow = true;   // the walls keep it in (the window lets a little out)
  stove.add(fire);

  // ---- the sofa along the back wall ----
  const SOFA = { x: -IX + 0.42, z: 1.0, len: 1.9 };
  const sofa = new THREE.Group();
  sofa.position.set(SOFA.x, 0, SOFA.z);
  group.add(sofa);
  solids.push(add(box(0.82, 0.32, SOFA.len, COL.sofa), 0, 0.2, 0, sofa));
  add(box(0.62, 0.1, SOFA.len * 0.42, COL.sofa), 0.08, 0.41, -SOFA.len * 0.24, sofa);
  add(box(0.62, 0.08, SOFA.len * 0.42, COL.sofaWorn), 0.08, 0.40, SOFA.len * 0.24, sofa); // sat flat
  add(box(0.2, 0.55, SOFA.len, COL.sofa), -0.3, 0.6, 0, sofa);                   // back
  for (const s of [-1, 1]) add(box(0.82, 0.26, 0.16, COL.sofaWorn), 0, 0.48, s * (SOFA.len / 2 - 0.08), sofa);
  const blanket = add(box(0.5, 0.05, 0.6, COL.blanket), -0.05, 0.47, 0.45, sofa);
  blanket.rotation.y = 0.3; blanket.rotation.z = 0.12;
  // an empty bottle on the floor by the sofa: there is always one
  const empty = add(cyl(0.035, 0.035, 0.26, COL.bottle, 7), 0.62, 0.05, SOFA.len / 2 - 0.1, sofa);
  empty.rotation.z = Math.PI / 2;

  // ---- the TV on a little stand, facing the sofa ----
  const tv = new THREE.Group();
  tv.userData.noMerge = true;   // changes at night (mergeStatic.js leaves it alone)
  tv.position.set(IX - 0.36, 0, SOFA.z);
  tv.rotation.y = -Math.PI / 2;      // its screen looks towards -x, at the sofa
  group.add(tv);
  solids.push(add(box(0.6, 0.04, 0.48, COL.woodDark), 0, 0.5, 0, tv));
  for (const [sx, sz] of [[-0.26, -0.2], [0.26, -0.2], [-0.26, 0.2], [0.26, 0.2]]) add(box(0.03, 0.5, 0.03, COL.woodDark), sx, 0.25, sz, tv);
  add(box(0.58, 0.46, 0.46, COL.wood), 0, 0.75, -0.02, tv);                       // the wooden case
  add(box(0.4, 0.34, 0.16, COL.woodDark), 0, 0.75, -0.3, tv);                      // the tube's back
  const screenMat = new THREE.MeshBasicMaterial({ color: COL.screen });
  add(box(0.38, 0.3, 0.02, screenMat), -0.07, 0.76, 0.21, tv);
  add(box(0.1, 0.36, 0.01, COL.knob), 0.21, 0.76, 0.215, tv);
  for (const y of [0.86, 0.72]) {
    const k = add(cyl(0.028, 0.028, 0.03, COL.dial, 8), 0.21, y, 0.23, tv);
    k.rotation.x = Math.PI / 2;
  }
  for (const s of [-1, 1]) {                                                       // rabbit ears
    const ear = add(cyl(0.006, 0.006, 0.5, COL.glass, 4), s * 0.09, 1.18, -0.05, tv);
    ear.rotation.z = -s * 0.45;
  }
  // The TV lights the room cold blue-grey when it's on. Kept in the scene always (a light
  // switched in and out makes every material recompile), just at zero when off.
  const tvLight = new THREE.PointLight(COL.screenOn, 0, 4, 1.8);
  tvLight.position.set(0, 0.8, 0.6);
  tv.add(tvLight);

  // ---- the table with the radio, two stools ----
  const TABLE = { x: 0.1, z: -1.45 };
  const table = new THREE.Group();
  table.position.set(TABLE.x, 0, TABLE.z);
  group.add(table);
  solids.push(add(box(0.9, 0.04, 0.66, COL.wood), 0, 0.72, 0, table));
  for (const [sx, sz] of [[-0.4, -0.28], [0.4, -0.28], [-0.4, 0.28], [0.4, 0.28]]) add(box(0.05, 0.7, 0.05, COL.woodDark), sx, 0.35, sz, table);
  const paper = add(box(0.34, 0.005, 0.26, COL.paper), 0.18, 0.743, 0.12, table);   // yesterday's newspaper
  paper.rotation.y = 0.25;

  // The radio: a little guard-green receiver with a cream dial (like the one in the cellar).
  const radio = new THREE.Group();
  radio.userData.noMerge = true;   // changes at night (mergeStatic.js leaves it alone)
  radio.position.set(-0.22, 0.74, -0.18);
  radio.rotation.y = Math.PI / 2 - 0.3;
  table.add(radio);
  add(box(0.32, 0.18, 0.13, COL.radio), 0, 0.09, 0, radio);
  add(box(0.13, 0.12, 0.01, COL.cloth), -0.07, 0.09, 0.066, radio);
  const dialMat = new THREE.MeshLambertMaterial({ color: COL.dial });
  add(box(0.11, 0.05, 0.01, dialMat), 0.08, 0.12, 0.066, radio);
  const ant = add(cyl(0.004, 0.004, 0.38, COL.glass, 4), 0.12, 0.34, -0.03, radio);
  ant.rotation.z = -0.5;

  // What's on the table when they are drinking: a bottle, two glasses, bread and a pickle jar.
  const feast = new THREE.Group();
  feast.userData.noMerge = true;   // changes at night (mergeStatic.js leaves it alone)
  table.add(feast);
  add(cyl(0.04, 0.04, 0.24, COL.bottle, 7), 0.02, 0.86, 0.02, feast);
  add(cyl(0.015, 0.02, 0.06, COL.bottle, 7), 0.02, 1.01, 0.02, feast);
  const glassMat2 = new THREE.MeshLambertMaterial({ color: COL.glass, transparent: true, opacity: 0.6 });
  add(new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.026, 0.08, 7), glassMat2), -0.28, 0.78, 0.12, feast);
  add(new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.026, 0.08, 7), glassMat2), 0.3, 0.78, -0.1, feast);
  add(box(0.18, 0.03, 0.1, COL.bread), 0.12, 0.755, -0.18, feast);
  add(cyl(0.06, 0.06, 0.14, COL.blanket, 8), -0.1, 0.81, 0.2, feast);
  feast.visible = false;

  const STOOLS = [{ x: TABLE.x - 0.78, rot: Math.PI / 2 }, { x: TABLE.x + 0.78, rot: -Math.PI / 2 }];
  for (const s of STOOLS) {
    add(box(0.32, 0.04, 0.32, COL.wood), s.x, 0.45, TABLE.z);
    for (const [sx, sz] of [[-0.12, -0.12], [0.12, -0.12], [-0.12, 0.12], [0.12, 0.12]]) add(box(0.035, 0.44, 0.035, COL.woodDark), s.x + sx, 0.22, TABLE.z + sz);
  }

  // ---- what the rest of the game needs, in world coordinates after place() ----
  const center = new THREE.Vector3();
  const toWorld = (x, z) => new THREE.Vector3(center.x + x, 0, center.z + z);
  const api = {
    group,
    radio,         // sound sources hang on these
    stove,
    tv,
    seats: {},
    dogSpots: {},
    door: {},
    lootSpot: null,
    place(x, z) {
      center.set(x, 0, z);
      group.position.copy(center);
      group.updateMatrixWorld(true);
      // Seats: where the guard stands (his hips land on the seat) and which way he faces.
      api.seats.sofa = { position: toWorld(SOFA.x + 0.1, SOFA.z + 0.25), rotationY: Math.PI / 2 };
      api.seats.stools = STOOLS.map((s) => ({ position: toWorld(s.x, TABLE.z), rotationY: s.rot }));
      // Where the dogs lie down (the dog model faces -z, so these are already turned for it).
      api.dogSpots.sofa = { position: toWorld(-0.55, 2.2), rotationY: Math.PI / 2 + 0.4 };
      api.dogSpots.stove = { position: toWorld(-IX + 0.55, -IZ + 1.25), rotationY: Math.PI * 0.75 };
      api.dogSpots.floor = { position: toWorld(0.7, 1.9), rotationY: -Math.PI / 2 - 0.5 };
      // The doorway: a point just inside it and one just outside, so the guards and the dogs
      // walk through the door instead of through the bricks.
      const doorZ = (DOOR.z0 + DOOR.z1) / 2;
      api.door.in = toWorld(IX - 0.45, doorZ);
      api.door.out = toWorld(W / 2 + 1.0, doorZ);   // far enough out to clear the walls when walking round
      // Something worth the risk: the guards keep a confiscated coil by the TV.
      api.lootSpot = toWorld(IX - 0.45, 2.3);
      // The hut as a box on the ground, for walking round it from outside (navObstacles.js).
      api.navBox = { x0: x - W / 2, z0: z - D / 2, x1: x + W / 2 + 0.5, z1: z + D / 2 };
      return api;
    },
    /** Floor height under a world point: the plank floor, the doorway and the concrete step; null outside. */
    heightAt(x, z) {
      const dx = x - center.x, dz = z - center.z, doorZ = (DOOR.z0 + DOOR.z1) / 2;
      if (Math.abs(dz - doorZ) < 0.65) {
        if (dx > W / 2 && dx < W / 2 + 0.5) return 0.12;               // the step outside the door
        if (dx > IX && dx <= W / 2 && Math.abs(dz - doorZ) < 0.5) return 0.04;   // the threshold
      }
      return Math.abs(dx) < IX && Math.abs(dz) < IZ ? 0.04 : null;
    },
    /** The step and the doorway are rougher going than the floor. */
    roughAt(x, z) {
      const dx = x - center.x, dz = z - center.z;
      return Math.abs(dz - (DOOR.z0 + DOOR.z1) / 2) < 0.65 && dx > IX && dx < W / 2 + 0.5 ? 0.5 : 0;
    },
    /** True if a point is inside the hut's four walls (the doorway counts as outside). */
    inside(p, margin = 0) {
      return Math.abs(p.x - center.x) < IX + margin && Math.abs(p.z - center.z) < IZ + margin;
    },
    /** True in the doorway itself, between the point just inside and the one just outside. */
    inDoorway(p) {
      return Math.abs(p.z - api.door.in.z) < 0.45 && p.x > center.x + IX - 0.2 && p.x < api.door.out.x + 0.1;
    },
    /** The walls and furniture you bump into, as boxes in world space. */
    colliders() {
      group.updateMatrixWorld(true);
      return solids.map((m) => new THREE.Box3().setFromObject(m));
    },
    /** What's going on in here: stove lit, TV on, bottle on the table. */
    setMood({ tv: tvOn = false, feast: feastOn = false } = {}) {
      api.tvOn = tvOn;
      feast.visible = feastOn;
      dialMat.color.setHex(tvOn || feastOn ? 0xffe3a8 : COL.dial);
    },
    tvOn: false,
    update(dt) {
      t += dt;
      // The fire breathes; the TV flickers between brighter and darker shots.
      fire.intensity = 2.0 + Math.sin(t * 7.3) * 0.25 + Math.sin(t * 13.1) * 0.15;
      if (api.tvOn) {
        const shot = Math.sin(Math.floor(t * 1.7) * 12.9898) * 0.5 + 0.5;   // changes every ~0.6 s
        tvLight.intensity = 0.5 + shot * 0.6 + Math.sin(t * 31) * 0.05;
        screenMat.color.setHex(COL.screenOn).multiplyScalar(0.6 + shot * 0.4);
      } else {
        tvLight.intensity = 0;
        screenMat.color.setHex(COL.screen);
      }
    },
  };
  let t = 0;
  return api;
}
