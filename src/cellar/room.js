// The cellar room: concrete floor and ceiling, painted walls, two small
// barred windows high up at ground level, and a door in the right wall.
// Room is 8 m wide (x), 10 m deep (z) and 2.4 m tall, centred on (0, 0, 0).
import * as THREE from 'three';
import { concreteFloor, paintedWall, ceilingSlab, paintedPlanks, rustySteel, surfaceMaterial } from './textures.js';

export const ROOM = { w: 8, d: 10, h: 2.4, t: 0.35 };
// Windows sit in the back wall (z = -5). Their bottom is the outside ground level.
export const WINDOWS = [-2, 2].map((x) => ({ x, width: 1.0, bottom: 1.75, top: 2.22 }));
export const DOOR = { z: 1.6, width: 0.95, height: 2.0 }; // in the right wall (x = +4)

// A box whose texture is placed by its position in the world, so separate
// wall pieces line up as if they were one wall. tile = metres per texture.
export function planarBox(sx, sy, sz, x, y, z, material, tileW = 2, tileH = 2.4) {
  const geo = new THREE.BoxGeometry(sx, sy, sz);
  const pos = geo.attributes.position, nor = geo.attributes.normal, uv = geo.attributes.uv;
  for (let i = 0; i < pos.count; i++) {
    const wx = pos.getX(i) + x, wy = pos.getY(i) + y, wz = pos.getZ(i) + z;
    const nx = Math.abs(nor.getX(i)), ny = Math.abs(nor.getY(i));
    if (ny > 0.5) uv.setXY(i, wx / tileW, wz / tileW);
    else if (nx > 0.5) uv.setXY(i, wz / tileW, wy / tileH);
    else uv.setXY(i, wx / tileW, wy / tileH);
  }
  const mesh = new THREE.Mesh(geo, material);
  mesh.position.set(x, y, z);
  mesh.castShadow = mesh.receiveShadow = true;
  return mesh;
}

export function createRoom() {
  const room = new THREE.Group();
  const { w, d, h, t } = ROOM;

  const floorMat = surfaceMaterial(concreteFloor(), { bump: 1.5 });
  const wallMat = surfaceMaterial(paintedWall(), { bump: 2 });
  const ceilMat = surfaceMaterial(ceilingSlab(), { bump: 1.5 });

  room.add(planarBox(w + 2 * t, 0.2, d + 2 * t, 0, -0.1, 0, floorMat, 2.5, 2.5));
  room.add(planarBox(w + 2 * t, 0.3, d + 2 * t, 0, h + 0.15, 0, ceilMat, 3, 3));

  const solids = []; // wall pieces the player can't walk through
  const wall = (sx, sy, sz, x, y, z) => {
    const mesh = planarBox(sx, sy, sz, x, y, z, wallMat);
    room.add(mesh);
    solids.push(mesh);
  };
  const xL = -w / 2 - t / 2, xR = w / 2 + t / 2, zB = -d / 2 - t / 2, zF = d / 2 + t / 2;

  // Left and front walls: plain.
  wall(t, h, d + 2 * t, xL, h / 2, 0);
  wall(w, h, t, 0, h / 2, zF);

  // Back wall, built around the two window holes.
  const [win1, win2] = WINDOWS;
  const wb = win1.bottom, wt = win1.top;
  wall(w, wb, t, 0, wb / 2, zB); // below the windows
  wall(w, h - wt, t, 0, (h + wt) / 2, zB); // above the windows
  const edges = [-w / 2, win1.x - win1.width / 2, win1.x + win1.width / 2, win2.x - win2.width / 2, win2.x + win2.width / 2, w / 2];
  for (let i = 0; i < edges.length; i += 2) {
    wall(edges[i + 1] - edges[i], wt - wb, t, (edges[i] + edges[i + 1]) / 2, (wb + wt) / 2, zB);
  }

  // Right wall, built around the door hole.
  const dz0 = DOOR.z - DOOR.width / 2, dz1 = DOOR.z + DOOR.width / 2;
  wall(t, h, dz0 + d / 2 + t, xR, h / 2, (dz0 - d / 2 - t) / 2);
  wall(t, h, d / 2 + t - dz1, xR, h / 2, (dz1 + d / 2 + t) / 2);
  wall(t, h - DOOR.height, DOOR.width, xR, (h + DOOR.height) / 2, DOOR.z);

  WINDOWS.forEach((win) => room.add(createWindow(win)));
  room.userData.solids = solids;
  return room;
}

// Wooden window frame, dirty glass and iron bars, set near the outer face of the wall.
function createWindow({ x, width, bottom, top }) {
  const g = new THREE.Group();
  const zOut = -ROOM.d / 2 - ROOM.t + 0.06;
  const hgt = top - bottom, cy = (bottom + top) / 2;
  const frameMat = new THREE.MeshStandardMaterial({ color: 0x6b5a45, roughness: 0.8 });
  const bar = 0.05;
  const add = (mesh) => { mesh.castShadow = true; g.add(mesh); };
  for (const sx of [-1, 1]) {
    const side = new THREE.Mesh(new THREE.BoxGeometry(bar, hgt, 0.06), frameMat);
    side.position.set(x + sx * (width / 2 - bar / 2), cy, zOut);
    add(side);
  }
  for (const sy of [-1, 1]) {
    const rail = new THREE.Mesh(new THREE.BoxGeometry(width, bar, 0.06), frameMat);
    rail.position.set(x, cy + sy * (hgt / 2 - bar / 2), zOut);
    add(rail);
  }
  const mullion = new THREE.Mesh(new THREE.BoxGeometry(0.035, hgt, 0.05), frameMat);
  mullion.position.set(x, cy, zOut);
  add(mullion);

  // Grimy glass: lets light and shadows through, looks a bit milky.
  const glass = new THREE.Mesh(
    new THREE.PlaneGeometry(width - 0.08, hgt - 0.08),
    new THREE.MeshPhysicalMaterial({ color: 0xb8c0a8, roughness: 0.25, transparent: true, opacity: 0.18, depthWrite: false })
  );
  glass.position.set(x, cy, zOut);
  glass.userData.acoustic = 'glass'; // acoustics (#184)
  g.add(glass);

  // Iron bars on the inside, as in every block cellar.
  const iron = surfaceMaterial(rustySteel(), { bump: 0.5, metalness: 0.6 });
  for (let i = 0; i < 5; i++) {
    const rod = new THREE.Mesh(new THREE.CylinderGeometry(0.012, 0.012, hgt + 0.02, 6), iron);
    rod.position.set(x - width / 2 + (width / 6) * (i + 1), cy, -ROOM.d / 2 - 0.08);
    add(rod);
  }
  return g;
}

// Old plank door with a steel frame, hinges and a padlocked hasp.
export function createDoor() {
  const g = new THREE.Group();
  g.userData.acoustic = 'wood'; // acoustics (#184): plank door
  const x = ROOM.w / 2 + ROOM.t * 0.55;
  const planks = paintedPlanks();
  const leaf = new THREE.Mesh(
    new THREE.BoxGeometry(0.05, DOOR.height - 0.04, DOOR.width - 0.06),
    surfaceMaterial(planks, { bump: 2 })
  );
  leaf.position.set(x, DOOR.height / 2, DOOR.z);
  leaf.castShadow = leaf.receiveShadow = true;
  g.add(leaf);
  g.userData.solids = [leaf]; // closed door: you can't walk out through it

  const steel = surfaceMaterial(rustySteel(), { bump: 0.5, metalness: 0.7 });
  // Z-shaped braces on the inside face of the door
  for (const y of [0.35, 1.65]) {
    const brace = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.12, DOOR.width - 0.12), new THREE.MeshStandardMaterial({ color: 0x3a2414, roughness: 0.7 }));
    brace.position.set(x - 0.04, y, DOOR.z);
    brace.castShadow = true;
    g.add(brace);
  }
  for (const y of [0.4, 1.6]) { // hinges
    const hinge = new THREE.Mesh(new THREE.BoxGeometry(0.015, 0.05, 0.35), steel);
    hinge.position.set(x - 0.035, y, DOOR.z + DOOR.width / 2 - 0.2);
    g.add(hinge);
  }
  const handle = new THREE.Mesh(new THREE.TorusGeometry(0.05, 0.01, 6, 12), steel);
  handle.rotation.y = Math.PI / 2;
  handle.position.set(x - 0.06, 1.0, DOOR.z - DOOR.width / 2 + 0.15);
  g.add(handle);
  const lock = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.07, 0.05), new THREE.MeshStandardMaterial({ color: 0x8a7a3a, metalness: 0.8, roughness: 0.4 }));
  lock.position.set(x - 0.06, 1.15, DOOR.z - DOOR.width / 2 + 0.12);
  g.add(lock);

  // A sliver of light under the door from the corridor
  const crack = new THREE.Mesh(
    new THREE.PlaneGeometry(DOOR.width - 0.1, 0.02),
    new THREE.MeshBasicMaterial({ color: 0xffe8b0 })
  );
  crack.rotation.y = -Math.PI / 2;
  crack.position.set(x + 0.03, 0.012, DOOR.z);
  g.add(crack);
  return g;
}

// The sunny world outside, seen through the windows: grass at eye level of
// the window, a footpath kerb, and other panel blocks across the yard.
export function createOutside() {
  const g = new THREE.Group();
  g.userData.acoustic = 'grass'; // acoustics (#184): the lawn outside the windows
  const groundY = WINDOWS[0].bottom - 0.02;
  const wallOuter = -ROOM.d / 2 - ROOM.t;

  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(200, 120),
    new THREE.MeshLambertMaterial({ color: 0x6f7a3c })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.set(0, groundY, wallOuter - 60);
  ground.receiveShadow = true;
  g.add(ground);

  // Concrete kerb and asphalt path a few metres away
  const path = new THREE.Mesh(new THREE.PlaneGeometry(200, 2.2), new THREE.MeshLambertMaterial({ color: 0x5b5a56 }));
  path.rotation.x = -Math.PI / 2;
  path.position.set(0, groundY + 0.01, wallOuter - 7);
  g.add(path);
  const kerb = new THREE.Mesh(new THREE.BoxGeometry(200, 0.15, 0.15), new THREE.MeshLambertMaterial({ color: 0xa8a59a }));
  kerb.position.set(0, groundY + 0.07, wallOuter - 5.8);
  g.add(kerb);

  g.add(createGrass(groundY, wallOuter));
  g.add(createSky());
  for (const [x, z, floors, len] of [[-30, -45, 10, 40], [25, -55, 5, 50], [-4, -80, 11, 60]]) {
    g.add(createPanelBlock(x, groundY, wallOuter + z, floors, len));
  }
  return g;
}

// Lots of thin grass blades right outside the windows (they move with your view).
function createGrass(groundY, wallOuter) {
  const blade = new THREE.PlaneGeometry(0.025, 0.18, 1, 2);
  blade.translate(0, 0.09, 0);
  const tip = blade.attributes.position;
  for (let i = 0; i < tip.count; i++) if (tip.getY(i) > 0.17) tip.setX(i, 0); // pointy tip
  const mat = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide });
  const count = 6000;
  const mesh = new THREE.InstancedMesh(blade, mat, count);
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), s = new THREE.Vector3(), p = new THREE.Vector3();
  const c = new THREE.Color();
  let seed = 7;
  const rand = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < count; i++) {
    p.set((rand() - 0.5) * 12, groundY, wallOuter - 0.05 - rand() * rand() * 5.5);
    e.set((rand() - 0.5) * 0.6, rand() * Math.PI, (rand() - 0.5) * 0.6);
    q.setFromEuler(e);
    const k = 0.5 + rand() * 1.1;
    s.set(1, k, 1);
    m.compose(p, q, s);
    mesh.setMatrixAt(i, m);
    c.setHSL(0.2 + rand() * 0.07, 0.45 + rand() * 0.2, 0.22 + rand() * 0.2);
    mesh.setColorAt(i, c);
  }
  mesh.castShadow = true;
  return mesh;
}

// Big sphere with a pale summer-sky gradient, not affected by the cellar fog.
function createSky() {
  const geo = new THREE.SphereGeometry(150, 32, 16);
  const colors = [];
  const top = new THREE.Color(0x7fa6d6), horizon = new THREE.Color(0xe4e6dc);
  const pos = geo.attributes.position;
  for (let i = 0; i < pos.count; i++) {
    const t = Math.max(0, pos.getY(i) / 150);
    const c = horizon.clone().lerp(top, Math.pow(t, 0.6));
    colors.push(c.r, c.g, c.b);
  }
  geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  return new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.BackSide, fog: false }));
}

// A grey prefab panel block with rows of windows and balconies, painted on a canvas.
function createPanelBlock(x, groundY, z, floors, length) {
  const c = document.createElement('canvas');
  c.width = 1024; c.height = Math.round((1024 * floors * 2.8) / length);
  const g = c.getContext('2d');
  g.fillStyle = '#b9b6a8';
  g.fillRect(0, 0, c.width, c.height);
  const cols = Math.round(length / 3.6), fh = c.height / floors, cw = c.width / cols;
  for (let f = 0; f < floors; f++) {
    g.fillStyle = 'rgba(0,0,0,0.12)'; // panel seams
    g.fillRect(0, f * fh, c.width, 2);
    for (let k = 0; k < cols; k++) {
      const lit = (f * 31 + k * 17) % 11 === 0;
      g.fillStyle = lit ? '#cfc7a0' : ['#3b4148', '#2f343a', '#4a4f52'][(f + k * 3) % 3];
      g.fillRect(k * cw + cw * 0.25, f * fh + fh * 0.25, cw * 0.5, fh * 0.45);
      if ((k + f) % 3 === 0) { // balcony slab
        g.fillStyle = '#9d9a8d';
        g.fillRect(k * cw + cw * 0.1, f * fh + fh * 0.72, cw * 0.8, fh * 0.2);
      }
    }
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const mat = new THREE.MeshBasicMaterial({ map: tex, fog: false });
  const side = new THREE.MeshBasicMaterial({ color: 0x8f8c80, fog: false });
  const block = new THREE.Mesh(new THREE.BoxGeometry(length, floors * 2.8, 12), [side, side, side, side, mat, side]);
  block.position.set(x, groundY + (floors * 2.8) / 2, z);
  return block;
}
