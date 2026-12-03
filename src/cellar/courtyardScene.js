// The courtyard of the panel block at dusk (#88): four grey blocks around a yard with a few
// lit windows, wet dirt and puddles, a carpet-beating frame (trzepak), bare trees, two lamps,
// a skip, a bench and the guard. Also the night sky with stars and the far lights of the town
// (only seen from above, during the ending). Boxes and cylinders only.
import * as THREE from 'three';
import { seededRandom } from '../testRoom/textures.js';
import { makeMural, makeDoorNumber, hang } from '../ui/decor/place.js'; // faded mural, door number (#38)

export const YARD = { doorX: -6, doorZ: 12 }; // the basement door in the south block
const FLOOR_H = 2.8, FLOORS = 5;

const mat = (color, extra = {}) => new THREE.MeshLambertMaterial({ color, ...extra });
const std = (color, rough = 0.9, metal = 0) => new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal });

function box(g, sx, sy, sz, x, y, z, material, ry = 0) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), material);
  m.position.set(x, y, z);
  m.rotation.y = ry;
  g.add(m);
  return m;
}
function cyl(g, r, h, x, y, z, material, seg = 8) {
  const m = new THREE.Mesh(new THREE.CylinderGeometry(r, r, h, seg), material);
  m.position.set(x, y, z);
  g.add(m);
  return m;
}

// A panel block: grey wall with rows of windows, some lit. Its +z face is the textured one.
function panelBlock(length, seed) {
  const height = FLOORS * FLOOR_H;
  const rand = seededRandom(seed);
  const make = () => { const c = document.createElement('canvas'); c.width = 1024; c.height = Math.round(1024 * height / length); return c; };
  const colorCanvas = make(), glowCanvas = make();
  const c = colorCanvas.getContext('2d'), e = glowCanvas.getContext('2d');
  c.fillStyle = '#8f8d84'; c.fillRect(0, 0, colorCanvas.width, colorCanvas.height);
  e.fillStyle = '#000'; e.fillRect(0, 0, glowCanvas.width, glowCanvas.height);
  const cols = Math.round(length / 3.6), fh = colorCanvas.height / FLOORS, cw = colorCanvas.width / cols;
  for (let f = 0; f < FLOORS; f++) {
    c.fillStyle = 'rgba(0,0,0,0.18)'; c.fillRect(0, f * fh, colorCanvas.width, 2); // panel seams
    for (let k = 0; k < cols; k++) {
      const x = k * cw + cw * 0.25, y = f * fh + fh * 0.22, w = cw * 0.5, h = fh * 0.48;
      const lit = rand() < 0.16;
      c.fillStyle = lit ? '#cfa86a' : ['#2b2d27', '#23262a', '#34383a'][Math.floor(rand() * 3)];
      c.fillRect(x, y, w, h);
      if (lit) { e.fillStyle = rand() < 0.5 ? '#ffe3a8' : '#c88a4a'; e.fillRect(x, y, w, h); }
      c.fillStyle = 'rgba(0,0,0,0.35)'; c.fillRect(x + w / 2 - 1, y, 2, h); // window cross
      if ((k + f) % 3 === 0) { c.fillStyle = '#6f6d65'; c.fillRect(k * cw + cw * 0.1, f * fh + fh * 0.72, cw * 0.8, fh * 0.16); } // balcony
    }
  }
  const tex = (canvas) => { const t = new THREE.CanvasTexture(canvas); t.colorSpace = THREE.SRGBColorSpace; return t; };
  const face = new THREE.MeshLambertMaterial({ map: tex(colorCanvas), emissiveMap: tex(glowCanvas), emissive: 0xffffff });
  const plain = mat(0x6d6b63), roof = mat(0x2b2d27);
  const block = new THREE.Mesh(new THREE.BoxGeometry(length, height, 12), [plain, plain, roof, plain, face, plain]);
  block.position.y = height / 2;
  return block;
}

// The yard's sky: dusk grey at the horizon, near-black blue above, with stars.
function createSky() {
  const g = new THREE.Group();
  const geo = new THREE.SphereGeometry(150, 32, 16);
  const horizon = new THREE.Color(0x3b3a42), top = new THREE.Color(0x0e1220);
  const colors = [], pos = geo.attributes.position;
  for (let i = 0; i < pos.count; i++) {
    const k = Math.pow(Math.max(0, pos.getY(i) / 150), 0.5);
    const col = horizon.clone().lerp(top, k);
    colors.push(col.r, col.g, col.b);
  }
  geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  g.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.BackSide, fog: false, depthWrite: false })));

  const rand = seededRandom(5);
  const starPos = [];
  for (let i = 0; i < 700; i++) {
    const a = rand() * Math.PI * 2, y = 0.15 + rand() * 0.85, r = Math.sqrt(1 - y * y) * 140;
    starPos.push(Math.cos(a) * r, y * 140, Math.sin(a) * r);
  }
  const starGeo = new THREE.BufferGeometry();
  starGeo.setAttribute('position', new THREE.Float32BufferAttribute(starPos, 3));
  const starMat = new THREE.PointsMaterial({ color: 0xd7dde8, size: 1.6, sizeAttenuation: false, transparent: true, opacity: 0.35, fog: false, depthWrite: false });
  g.add(new THREE.Points(starGeo, starMat));

  // Far lights of the town, hidden behind the blocks until you rise above the roofs.
  const lightPos = [], lightCol = [];
  const warm = new THREE.Color(0xffe3a8), amber = new THREE.Color(0xc88a4a), cold = new THREE.Color(0xc8d6e8);
  for (let i = 0; i < 900; i++) {
    const a = rand() * Math.PI * 2, r = 70 + rand() * rand() * 260;
    lightPos.push(Math.cos(a) * r, 0.3 + rand() * 4, Math.sin(a) * r);
    const col = [warm, amber, cold][Math.floor(rand() * 3)];
    lightCol.push(col.r, col.g, col.b);
  }
  const lightGeo = new THREE.BufferGeometry();
  lightGeo.setAttribute('position', new THREE.Float32BufferAttribute(lightPos, 3));
  lightGeo.setAttribute('color', new THREE.Float32BufferAttribute(lightCol, 3));
  const townMat = new THREE.PointsMaterial({ size: 2.2, vertexColors: true, transparent: true, opacity: 0, fog: false, depthWrite: false, blending: THREE.AdditiveBlending });
  const town = new THREE.Points(lightGeo, townMat); // stays in the world; the dome follows the camera
  return { object: g, town, starMat, townMat };
}

// A tiny box guard in a grey-green coat. setWave(0..1): 0 = holding the bottle, 1 = waving it over his head.
function createGuard() {
  const g = new THREE.Group();
  const coat = std(0x4a4f3f), skin = std(0xb08a6a), dark = std(0x2b2d27);
  box(g, 0.5, 0.85, 0.3, 0, 0.95, 0, coat);
  box(g, 0.2, 0.55, 0.22, -0.12, 0.28, 0, dark);
  box(g, 0.2, 0.55, 0.22, 0.12, 0.28, 0, dark);
  box(g, 0.24, 0.24, 0.24, 0, 1.55, 0, skin);
  box(g, 0.3, 0.1, 0.3, 0, 1.72, 0, dark); // cap
  box(g, 0.14, 0.05, 0.14, 0, 1.69, 0.2, dark); // peak
  box(g, 0.14, 0.5, 0.14, -0.33, 0.95, 0, coat); // the idle arm
  const arm = new THREE.Group(); // shoulder pivot
  arm.position.set(0.3, 1.3, 0);
  box(arm, 0.14, 0.5, 0.14, 0, -0.25, 0, coat);
  const bottle = cyl(arm, 0.045, 0.28, 0, -0.62, 0, std(0x5a6b4e, 0.3));
  bottle.rotation.z = 0;
  g.add(arm);
  let level = 0, time = 0;
  return {
    object: g,
    setWave: (v) => { level = v; },
    update(dt) {
      time += dt;
      // Lazy sway with the bottle by his side; a big wave when you are leaving.
      const lazy = Math.sin(time * 1.3) * 0.05;
      arm.rotation.z = THREE.MathUtils.lerp(lazy, Math.PI - 0.5 + Math.sin(time * 7) * 0.35, level);
      g.rotation.z = Math.sin(time * 0.9) * 0.02 * (1 - level);
    },
  };
}

export function createCourtyardScene() {
  const g = new THREE.Group();
  const solids = []; // things you can't walk through
  const solid = (mesh) => { solids.push(mesh); return mesh; };

  // Ground: dark wet dirt, a lighter trodden path from the basement door, puddles.
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(1200, 1200), mat(0x3a382f));
  ground.rotation.x = -Math.PI / 2;
  ground.userData.acoustic = 'soil'; // acoustics (#184)
  g.add(ground);
  const path = new THREE.Mesh(new THREE.PlaneGeometry(2.4, 17), mat(0x5b5443));
  path.rotation.x = -Math.PI / 2;
  path.position.set(YARD.doorX, 0.01, 3.5);
  g.add(path);
  const puddleMat = new THREE.MeshStandardMaterial({ color: 0x2a3038, roughness: 0.05, metalness: 0.3, emissive: 0x0b0e12 });
  for (const [x, z, r] of [[-3, 3, 1.1], [2, 6, 0.8], [5.5, -6, 1.3], [-7, -9, 0.9], [-5, 9.5, 0.7], [9, 1, 0.6]]) {
    const p = new THREE.Mesh(new THREE.CircleGeometry(r, 18), puddleMat);
    p.rotation.x = -Math.PI / 2;
    p.scale.y = 0.6;
    p.userData.acoustic = 'water'; // acoustics (#184)
    p.position.set(x, 0.02, z);
    g.add(p);
  }

  // The four blocks around the yard (their textured face looks into the yard).
  const blocks = [
    { len: 48, x: 0, z: -22, ry: 0, seed: 11 },            // north
    { len: 48, x: 0, z: 18, ry: Math.PI, seed: 23 },       // south: your block, with the basement door
    { len: 40, x: -20, z: -2, ry: Math.PI / 2, seed: 37 }, // west
    { len: 40, x: 20, z: -2, ry: -Math.PI / 2, seed: 41 }, // east
  ];
  for (const b of blocks) {
    const m = panelBlock(b.len, b.seed);
    m.position.x = b.x; m.position.z = b.z; m.rotation.y = b.ry;
    g.add(solid(m));
  }

  // The basement door at the foot of the south block: a concrete visor, a rusty door, a lamp.
  const concrete = mat(0x8f8d84), door = std(0x3a2414, 0.8, 0.3);
  const doorGroup = new THREE.Group();
  box(doorGroup, 1.6, 0.25, 0.9, YARD.doorX, 2.45, YARD.doorZ - 0.45, concrete); // visor
  box(doorGroup, 0.2, 2.4, 0.5, YARD.doorX - 0.7, 1.2, YARD.doorZ - 0.25, concrete);
  box(doorGroup, 0.2, 2.4, 0.5, YARD.doorX + 0.7, 1.2, YARD.doorZ - 0.25, concrete);
  const leaf = box(doorGroup, 1.1, 2.1, 0.08, YARD.doorX, 1.05, YARD.doorZ - 0.1, door);
  box(doorGroup, 0.12, 0.2, 0.06, YARD.doorX + 0.38, 1.0, YARD.doorZ - 0.17, std(0x8a7a3a, 0.4, 0.8)); // handle plate
  const doorLamp = new THREE.PointLight(0xffb86a, 14, 12, 2);
  doorLamp.position.set(YARD.doorX, 2.1, YARD.doorZ - 1.0);
  doorGroup.add(doorLamp);
  box(doorGroup, 0.25, 0.12, 0.2, YARD.doorX, 2.25, YARD.doorZ - 0.85, new THREE.MeshBasicMaterial({ color: 0xffe3a8 }));
  leaf.userData.acoustic = 'metal'; // acoustics (#184): rusty door
  g.add(doorGroup);

  hang(doorGroup, makeDoorNumber(2, 0.26), YARD.doorX + 1.15, 1.6, YARD.doorZ - 0.02, 's'); // rusty "2" beside the door

  // A concrete hoarding west of the path with a faded mural about "the bright future".
  const hoarding = box(g, 0.3, 4, 9.2, -13.2, 2, -4, mat(0x8f8d84));
  solid(hoarding);
  hang(g, makeMural(8.8), -13.03, 2.1, -4, 'e');

  // Carpet-beating frame with a carpet over it.
  const rust = std(0x5a3a26, 0.8, 0.5);
  for (const dx of [-1.5, 1.5]) solid(cyl(g, 0.05, 2.5, -8 + dx, 1.25, 1, rust));
  const bar = cyl(g, 0.045, 3.1, -8, 2.45, 1, rust); bar.rotation.z = Math.PI / 2;
  const bar2 = cyl(g, 0.04, 3.1, -8, 1.9, 1, rust); bar2.rotation.z = Math.PI / 2;
  solid(box(g, 1.7, 1.15, 0.05, -8.3, 1.85, 1, mat(0x8a4a35), 0.1)); // the carpet: you walk round it, not through it

  // Bare trees, a bench, a skip.
  const bark = std(0x3e3022);
  for (const [x, z, s] of [[-10, -8, 1], [9, 6, 0.9], [12, -10, 1.1], [-11, 8, 0.8]]) {
    const t = new THREE.Group();
    cyl(t, 0.14, 4 * s, 0, 2 * s, 0, bark);
    for (let i = 0; i < 5; i++) {
      const br = cyl(t, 0.05, 2 * s, 0, (3 + i * 0.25) * s, 0, bark, 5);
      br.rotation.set(0.7 * Math.sin(i * 2.4), i * 1.26, 0.7 * Math.cos(i * 2.4));
      br.translateY(0.9 * s);
    }
    t.position.set(x, 0, z);
    g.add(solid(cyl(g, 0.2, 2, x, 1, z, bark)));
    t.userData.acoustic = 'wood'; // acoustics (#184): bare trunks
    g.add(t);
  }
  const wood = std(0x5a4632);
  solid(box(g, 1.6, 0.06, 0.4, 7, 0.45, 4, wood)); // bench seat
  box(g, 1.6, 0.3, 0.05, 7, 0.7, 3.82, wood);
  solid(box(g, 0.08, 0.45, 0.4, 6.3, 0.22, 4, rust));
  solid(box(g, 0.08, 0.45, 0.4, 7.7, 0.22, 4, rust));
  solid(box(g, 2.2, 1.2, 1.2, 12, 0.6, 8, std(0x4a4f3f, 0.7)));
  box(g, 2.3, 0.1, 1.3, 12, 1.25, 8, std(0x2b2d27));

  // Two lamp posts: the only warm light besides the windows.
  for (const [x, z] of [[-6, 6], [8, -8]]) {
    cyl(g, 0.06, 4.5, x, 2.25, z, std(0x2b2d27, 0.6, 0.5));
    box(g, 0.4, 0.14, 0.3, x, 4.55, z, new THREE.MeshBasicMaterial({ color: 0xffe3a8 }));
    const lamp = new THREE.PointLight(0xffb86a, 26, 22, 2);
    lamp.position.set(x, 4.2, z);
    g.add(lamp);
    solid(cyl(g, 0.12, 2, x, 1, z, std(0x2b2d27)));
  }

  // Cold light from above and a dim sky fill.
  g.add(new THREE.HemisphereLight(0x6a7690, 0x2a2a26, 1.0));
  const moon = new THREE.DirectionalLight(0x8fa3c8, 0.7);
  moon.position.set(-10, 20, 10);
  g.add(moon);

  const guard = createGuard();
  guard.object.position.set(6, 0, 0);
  guard.object.rotation.y = -Math.PI / 2 - 0.5; // facing the tower
  g.add(guard.object);
  solid(guard.object); // he stands still, so a fixed box is enough

  const sky = createSky();
  g.add(sky.object, sky.town);

  g.updateMatrixWorld(true);
  const colliders = solids.map((m) => new THREE.Box3().setFromObject(m));
  return { object: g, colliders, doorTarget: leaf, guard, sky, moon };
}
