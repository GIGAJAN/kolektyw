// A row of Soviet-era tin garages, "blaszaki" (#364). Built one by one over the years, so no two are alike:
// different height, width, paint, roof, door. Self-contained: the depot map can place a row with
// createGarageRow({ count, seed, doors }) and add `group` to its scene and `colliders` to its walls.
//
// Row space: the row runs along +X, the garage fronts face +Z (the muddy alley), the backs face -Z.
// Walls are corrugated sheet drawn in a canvas (vertical ribs), not modelled strip by strip.
// Static parts are merged per material (mergeStatic), so the whole row is a few dozen draw calls.
import * as THREE from 'three';
import { GARAGES as G } from '../data/garages.js';
import { rng, toTexture, streaks, rust, rustyPaintTexture } from './depotTextures.js';
import { mergeStatic } from './mergeStatic.js';

const C = G.colors;
const lambert = new Map();
const mat = (hex) => {
  if (!lambert.has(hex)) lambert.set(hex, new THREE.MeshLambertMaterial({ color: hex, flatShading: true }));
  return lambert.get(hex);
};
const UNIT = new THREE.BoxGeometry(1, 1, 1);
const TORUS = new THREE.TorusGeometry(0.27, 0.1, 5, 10);          // an old tyre, lying flat after rotateX
const CYL = new THREE.CylinderGeometry(0.5, 0.5, 1, 7);
const BLADE = new THREE.ConeGeometry(0.035, 1, 3).translate(0, 0.5, 0);

const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return [c, c.getContext('2d')]; };

// ---- textures (cached for the page: a second row reuses them) -----------------------------

const wallCache = new Map(), doorCache = new Map(), roofCache = new Map();

/** Sheet metal wall for a 3 m x 2.3 m patch. Corrugated = vertical ribs; flat = welded sheets with rivets. */
function wallMaterial(color, flat, variant) {
  const key = `${color}|${flat}|${variant}`;
  if (wallCache.has(key)) return wallCache.get(key);
  const W = 256, H = 128, [c, g] = canvas(W, H), r = rng(900 + variant * 31 + color.charCodeAt(2) + (flat ? 7 : 0));
  g.fillStyle = color; g.fillRect(0, 0, W, H);
  if (!flat) {
    for (let x = 0; x < W; x++) {   // ribs ~9 px apart: light flank, flat, dark flank
      const ph = (x % 9) / 9;
      g.fillStyle = ph < 0.33 ? 'rgba(232,223,200,0.09)' : ph < 0.66 ? 'rgba(0,0,0,0)' : 'rgba(0,0,0,0.22)';
      g.fillRect(x, 0, 1, H);
    }
  } else {
    g.fillStyle = 'rgba(0,0,0,0.3)';
    for (const x of [0, 85, 170]) g.fillRect(x, 0, 2, H);
    g.fillStyle = 'rgba(232,223,200,0.18)';
    for (const x of [4, 89, 174]) for (let y = 6; y < H; y += 14) g.fillRect(x, y, 2, 2);   // rivets
  }
  for (let i = 0; i < 30; i++) {   // chalky faded paint
    g.fillStyle = `rgba(232,223,200,${0.04 + r() * 0.07})`;
    g.fillRect(r() * W, r() * H, 8 + r() * 30, 3 + r() * 12);
  }
  const low = g.createLinearGradient(0, H * 0.6, 0, H);
  low.addColorStop(0, 'rgba(90,58,38,0)'); low.addColorStop(1, 'rgba(90,58,38,0.7)');
  g.fillStyle = low; g.fillRect(0, H * 0.6, W, H * 0.4);              // rust low on the walls (splashed mud, damp)
  g.globalAlpha = 0.45;                                               // rust patches stay dull, not orange
  rust(g, r, 0, H * 0.45, W, H, 22, [3, 14]);
  rust(g, r, 0, 0, W, H, 6, [2, 8]);
  g.globalAlpha = 1;
  streaks(g, r, 0, W, 0, { count: 24, len: [14, 80], color: '90,58,38', alpha: [0.2, 0.5], width: [1, 3] });   // drips from the roof edge
  streaks(g, r, 0, W, 0, { count: 14, len: [20, 60], color: '20,18,14', alpha: [0.15, 0.35], width: [1, 3] });
  for (let i = 0; i < 26; i++) {   // bare metal where paint wore off: edges and the foot
    g.fillStyle = `rgba(110,106,98,${0.4 + r() * 0.4})`;
    const edge = r() < 0.5;
    g.fillRect(edge ? (r() < 0.5 ? r() * 4 : W - 4 + r() * 3) : r() * W, edge ? r() * H : H - 2 - r() * 6, 2 + r() * 5, 2 + r() * 8);
  }
  const m = new THREE.MeshLambertMaterial({ map: toTexture(c, { repeat: true }), flatShading: true });
  wallCache.set(key, m);
  return m;
}

/** Both door leaves in one picture: left half has the hand-painted number. */
function doorMaterial(color, number, seed) {
  const key = `${color}|${number}|${seed}`;
  if (doorCache.has(key)) return doorCache.get(key);
  const W = 256, H = 192, [c, g] = canvas(W, H), r = rng(seed * 13 + 5);
  g.fillStyle = color; g.fillRect(0, 0, W, H);
  for (let i = 0; i < 36; i++) { g.fillStyle = `rgba(232,223,200,${0.04 + r() * 0.07})`; g.fillRect(r() * W, r() * H, 8 + r() * 30, 3 + r() * 10); }
  g.strokeStyle = 'rgba(20,18,14,0.35)'; g.lineWidth = 3;              // welded angle-iron brace on each leaf
  for (const x0 of [0, W / 2]) { g.strokeRect(x0 + 6, 8, W / 2 - 12, H - 16); g.beginPath(); g.moveTo(x0 + 6, 8); g.lineTo(x0 + W / 2 - 6, H - 8); g.stroke(); }
  g.fillStyle = 'rgba(20,18,14,0.6)'; g.fillRect(W / 2 - 1, 0, 2, H);   // the gap between the leaves
  g.globalAlpha = 0.45; rust(g, r, 0, H * 0.4, W, H, 18, [3, 12]); g.globalAlpha = 1;
  streaks(g, r, 0, W, 0, { count: 14, len: [20, 90], color: '90,58,38', alpha: [0.2, 0.45], width: [1, 3] });
  const low = g.createLinearGradient(0, H * 0.7, 0, H);
  low.addColorStop(0, 'rgba(90,58,38,0)'); low.addColorStop(1, 'rgba(90,58,38,0.65)');
  g.fillStyle = low; g.fillRect(0, H * 0.7, W, H * 0.3);
  g.save();                                                              // crooked number, brushed on by hand
  g.translate(W * 0.25, H * 0.42); g.rotate((r() - 0.5) * 0.25);
  g.fillStyle = 'rgba(232,223,200,0.72)'; g.font = 'bold 54px sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(number, 0, 0);
  g.restore();
  for (let i = 0; i < 14; i++) { g.fillStyle = color; g.fillRect(W * 0.1 + r() * W * 0.3, H * 0.28 + r() * H * 0.28, 2 + r() * 3, 2 + r() * 3); }   // flaked paint
  const m = new THREE.MeshLambertMaterial({ map: toTexture(c), flatShading: true });
  doorCache.set(key, m);
  return m;
}

/** Roof: rusty grey sheet, ribs front-to-back; some with a tar-paper patch. */
function roofMaterial(tar, variant) {
  const key = `${tar}|${variant}`;
  if (roofCache.has(key)) return roofCache.get(key);
  const W = 128, H = 256, [c, g] = canvas(W, H), r = rng(500 + variant * 17 + (tar ? 3 : 0));
  g.drawImage(rustyPaintTexture(C.roof, 40 + variant, { amount: 1.4, w: W, h: H }).image, 0, 0);
  for (let x = 0; x < W; x++) { const ph = (x % 8) / 8; g.fillStyle = ph < 0.4 ? 'rgba(232,223,200,0.06)' : ph > 0.7 ? 'rgba(0,0,0,0.2)' : 'rgba(0,0,0,0)'; g.fillRect(x, 0, 1, H); }
  if (tar) {
    for (let i = 0; i < 3; i++) {
      const x = r() * W * 0.5, y = r() * H * 0.7, w = 50 + r() * 70, h = 60 + r() * 100;
      g.fillStyle = C.tar; g.fillRect(x, y, w, h);
      g.fillStyle = 'rgba(0,0,0,0.5)'; g.fillRect(x, y + h - 3, w, 3); g.fillRect(x, y, 3, h);
      g.fillStyle = 'rgba(232,223,200,0.06)'; for (let k = 0; k < 6; k++) g.fillRect(x + r() * w, y + r() * h, 10, 2);
    }
  }
  g.globalAlpha = 0.5; rust(g, r, 0, 0, W, H, 16, [3, 12]); g.globalAlpha = 1;
  const m = new THREE.MeshLambertMaterial({ map: toTexture(c, { repeat: true }), flatShading: true });
  roofCache.set(key, m);
  return m;
}

// ---- small helpers ---------------------------------------------------------------------

/** BoxGeometry whose texture coordinates follow the real size, so ribs keep their pitch on any wall. */
function texBox(w, h, d) {
  const geo = new THREE.BoxGeometry(w, h, d), uv = geo.attributes.uv;
  const faces = [[d, h], [d, h], [w, d], [w, d], [w, h], [w, h]];      // +x -x +y -y +z -z
  faces.forEach(([fw, fh], f) => { for (let i = 0; i < 4; i++) { const k = f * 4 + i; uv.setXY(k, uv.getX(k) * fw / 3, uv.getY(k) * fh / 2.3); } });
  return geo;
}

function add(parent, geo, m, x, y, z, rx = 0, ry = 0, rz = 0) {
  const mesh = new THREE.Mesh(geo, m);
  mesh.position.set(x, y, z); mesh.rotation.set(rx, ry, rz);
  parent.add(mesh);
  return mesh;
}
/** Plain coloured box by size and centre. */
function box(parent, hex, w, h, d, x, y, z, rx = 0, ry = 0, rz = 0) {
  const m = add(parent, UNIT, mat(hex), x, y, z, rx, ry, rz);
  m.scale.set(w, h, d);
  return m;
}
function cyl(parent, hex, r, h, x, y, z, rx = 0, rz = 0) {
  const m = add(parent, CYL, mat(hex), x, y, z, rx, 0, rz);
  m.scale.set(r * 2, h, r * 2);
  return m;
}
const bb = (x0, x1, y0, y1, z0, z1) => new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1));

function shuffled(n, r) {
  const a = [...Array(n).keys()];
  for (let i = n - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}

// ---- one garage ------------------------------------------------------------------------

function buildGarage(o, r) {
  const { w, d, h, color, doorColor, flat, state, tar, tyres, slab, sleepers, antenna, flag, wreck, number, i } = o;
  const g = new THREE.Group();
  const t = G.wall, fy = G.floorY, drop = G.roofDrop, cols = [];
  const wallM = wallMaterial(color, flat, i % 2);
  const ow = w - 0.34, oh = h - 0.35;                                  // the doorway
  const slope = Math.atan(drop / d);

  // base: slab, old sleepers or just a muddy lip
  if (slab) box(g, C.slab, w + 0.3, fy, d + 0.35, 0, fy / 2, -d / 2 + 0.12);
  else if (sleepers) for (const x of [-w / 2 + 0.12, 0, w / 2 - 0.12]) box(g, C.sleeper, 0.22, fy, d + 0.2, x, fy / 2, -d / 2 + 0.1);

  // walls
  add(g, texBox(w, h - drop, t), wallM, 0, (h - drop) / 2, -d + t / 2);                       // back
  for (const s of [-1, 1]) {                                                                  // sides, top follows the roof slope
    const geo = texBox(t, h, d), p = geo.attributes.position;
    for (let k = 0; k < p.count; k++) if (p.getY(k) > 0) p.setY(k, p.getY(k) - drop * (d / 2 - p.getZ(k)) / d);
    add(g, geo, wallM, s * (w / 2 - t / 2), h / 2, -d / 2);
  }
  add(g, texBox(w, h - oh, t), wallM, 0, (oh + h) / 2, -t / 2);                               // lintel
  const jw = (w - ow) / 2;
  for (const s of [-1, 1]) add(g, texBox(jw, oh, t), wallM, s * (ow / 2 + jw / 2), oh / 2, -t / 2);   // jambs

  // colliders (garage space): back, sides, front. A torn-open front leaves the doorway free.
  cols.push(bb(-w / 2, w / 2, 0, h, -d, -d + t), bb(-w / 2, -w / 2 + t, 0, h, -d, 0), bb(w / 2 - t, w / 2, 0, h, -d, 0));
  if (state === 'torn') cols.push(bb(-w / 2, -ow / 2, 0, h, -t, 0), bb(ow / 2, w / 2, 0, h, -t, 0));
  else cols.push(bb(-w / 2, w / 2, 0, h, -t, 0.04));

  // angle-iron frame round the doorway
  box(g, C.steel, 0.06, oh, 0.07, -ow / 2 + 0.03, oh / 2, 0.02);
  box(g, C.steel, 0.06, oh, 0.07, ow / 2 - 0.03, oh / 2, 0.02);
  box(g, C.steel, ow, 0.07, 0.07, 0, oh - 0.035, 0.02);

  // doors: two leaves hinged at the frame
  const lw = ow / 2 - 0.05, lh = oh - 0.1;
  const dm = doorMaterial(doorColor, number, o.seed);
  const leafGeo = (half) => { const geo = new THREE.BoxGeometry(lw, lh, 0.04), uv = geo.attributes.uv; for (let k = 0; k < uv.count; k++) uv.setX(k, half * 0.5 + uv.getX(k) * 0.5); return geo; };
  const leaf = (side) => {                                             // side -1 = left (hinge at -x)
    const pivot = new THREE.Group();
    pivot.position.set(side * (ow / 2 - 0.05), 0.07 + lh / 2, 0.06);
    add(pivot, leafGeo(side < 0 ? 0 : 1), dm, -side * lw / 2, 0, 0);
    box(pivot, C.steel, 0.1, 0.05, 0.05, -side * 0.12, lh * 0.3, 0.03);    // hinge strap
    box(pivot, C.steel, 0.1, 0.05, 0.05, -side * 0.12, -lh * 0.3, 0.03);
    g.add(pivot);
    return pivot;
  };
  const left = leaf(-1), right = leaf(1);
  const addHasp = (pivot, hanging) => {
    box(pivot, C.steel, 0.14, 0.2, 0.03, -lw + 0.1, 0, 0.04);
    box(pivot, C.dark, 0.07, 0.09, 0.05, -lw + 0.1, hanging ? -0.24 : -0.08, 0.075);        // padlock
  };
  if (state === 'locked') { addHasp(right, false); }
  else if (state === 'ajar') {
    left.rotation.y = -(0.4 + r() * 0.25);
    addHasp(right, true);                                              // lock hangs open on the hasp
  } else {                                                             // torn off: one leaf gone, the other hangs by a hinge
    const gone = r() < 0.5 ? left : right, kept = gone === left ? right : left;
    gone.removeFromParent();
    kept.rotation.y = (kept === left ? -1 : 1) * (1.0 + r() * 0.35);
    kept.rotation.z = 0.06;
    const lying = new THREE.Mesh(leafGeo(gone === left ? 0 : 1), dm);    // the torn leaf lies in the mud
    lying.position.set((r() - 0.5) * 1.2, 0.14, 1.9 + r() * 0.5);
    lying.rotation.set(-Math.PI / 2 + 0.12, 0, (r() - 0.5) * 1.5, 'YXZ');
    g.add(lying);
  }

  // roof: flat, slopes to the back, overhangs a little; patched with tar; sometimes weighed down with tyres
  const L = d + 0.3, roofM = roofMaterial(tar, i % 3);
  const roofGeo = texBox(w + 0.14, 0.05, L), ru = roofGeo.attributes.uv;
  for (let k = 0; k < ru.count; k++) ru.setXY(k, ru.getX(k), ru.getY(k) * 2.3 / 5.5);   // the roof canvas covers 3 x 5.5 m
  const roofY = h + 0.025 - drop / 2;
  add(g, roofGeo, roofM, 0, roofY, 0.2 - L / 2, -slope);
  const roofAt = (z) => roofY + 0.025 + drop * (z - (0.2 - L / 2)) / L;
  if (tyres) for (const [x, z] of [[-0.55, -d * 0.35], [0.5, -d * 0.7]]) add(g, TORUS, mat(C.tyre), x, roofAt(z) + 0.07, z, Math.PI / 2 - slope, 0, 0);
  if (antenna) {                                                       // a home-made TV antenna
    const z = -d * 0.45, y = roofAt(z);
    cyl(g, C.steel, 0.02, 1.9, 0.5, y + 0.95, z);
    for (let k = 0; k < 4; k++) box(g, C.steel, 0.9 - k * 0.15, 0.025, 0.025, 0.5, y + 1.0 + k * 0.28, z + 0.04 * k, 0, 0.3, 0);
  }
  if (flag) {                                                          // a stick with a sack for a flag
    const z = -d * 0.3, y = roofAt(z);
    cyl(g, C.wood, 0.02, 1.5, -0.7, y + 0.75, z, 0, 0.08);
    box(g, '#7a6c44', 0.45, 0.32, 0.02, -0.5, y + 1.3, z, 0, 0.2, 0.15);
  }

  // inside the open ones: floor, pit, shelf, junk, sometimes a wreck
  if (state !== 'locked') {
    box(g, C.roof, w - 0.2, 0.02, d - 0.1, 0, fy + 0.01, -d / 2 - 0.05);
    if (wreck) {
      for (const [x, z] of [[-0.55, -1.5], [0.55, -1.5], [-0.55, -3.9], [0.55, -3.9]]) box(g, C.slab, 0.25, 0.22, 0.25, x, fy + 0.12, z);
      box(g, C.rust, 1.45, 0.45, 3.6, 0, fy + 0.45, -2.8);              // body, no wheels, no make
      box(g, C.grey, 1.3, 0.42, 1.5, 0, fy + 0.9, -3.0);               // cabin
      box(g, C.dark, 1.32, 0.2, 1.3, 0, fy + 0.95, -3.0);              // windows
      box(g, C.steel, 1.2, 0.08, 1.0, 0, fy + 0.73, -1.5, -0.18);       // the bonnet, sprung open
    } else {
      const pz = -d * 0.5;                                              // inspection pit, covered with planks
      box(g, C.dark, 0.9, 0.03, 1.8, 0, fy + 0.025, pz);
      for (let k = 0; k < 6; k++) if (k !== 4 || r() < 0.5) box(g, C.wood, 1.15, 0.05, 0.24, 0, fy + 0.06, pz - 0.85 + k * 0.32, 0, (r() - 0.5) * 0.12, 0);
    }
    box(g, C.wood, w - 0.3, 0.04, 0.3, 0, fy + 1.05, -d + 0.2);         // plank shelf on the back wall, jars on it
    box(g, C.wood, w - 0.3, 0.04, 0.3, 0, fy + 1.6, -d + 0.2);
    for (let k = 0; k < 7; k++) cyl(g, k % 3 ? C.teal : C.paper, 0.045, 0.13, -w / 2 + 0.3 + k * 0.33, fy + 1.15, -d + 0.2);
    box(g, C.green, 0.36, 0.46, 0.16, w / 2 - 0.35, fy + 0.23, -d + 0.4, 0, 0.3, 0);   // jerrycan
    add(g, TORUS, mat(C.tyre), -w / 2 + 0.45, fy + 0.1, -d + 0.5, Math.PI / 2);        // tyres
    add(g, TORUS, mat(C.tyre), -w / 2 + 0.47, fy + 0.3, -d + 0.52, Math.PI / 2);
    box(g, C.dark, 0.26, 0.19, 0.17, -0.2, fy + 0.1, -d + 0.4, 0, 0.4, 0);            // car battery
    const coil = add(g, TORUS, mat(C.tyre), 0.5, fy + 0.07, -d + 0.45, Math.PI / 2); coil.scale.set(0.7, 0.7, 0.5);
  }
  return { group: g, colliders: cols };
}

// ---- surroundings ------------------------------------------------------------------------

function buildSurroundings(root, W, d, r, xs) {
  const mud = add(root, new THREE.PlaneGeometry(W + 18, 22), mat(C.mud), 0, 0.01, 11, -Math.PI / 2);
  mud.name = 'alley';
  add(root, new THREE.PlaneGeometry(W + 18, d + 8), mat(C.weed), 0, 0, -d / 2 - 2, -Math.PI / 2);   // grass behind
  for (const side of [-1, 1]) for (let k = 0; k < 5; k++) {                                        // wheel ruts: water-filled dashes
    const m = add(root, new THREE.PlaneGeometry(0.4, 2 + r() * 2.5), mat(C.puddle), side * 0.9 + (r() - 0.5) * 0.2, 0.02, 3 + k * 3.4, -Math.PI / 2);
    m.position.x += (k % 2) * 3.2;
  }
  for (let k = 0; k < 8; k++) {                                                                     // puddles
    const m = add(root, new THREE.CircleGeometry(0.6 + r() * 0.9, 9), mat(C.puddle), (r() - 0.5) * W, 0.025, 2 + r() * 8, -Math.PI / 2);
    m.scale.set(1.5, 1, 1);
  }
  for (const x of xs) if (r() < 0.8) box(root, r() < 0.7 ? C.slab : C.roof, 2.6, 0.08, 1.7, x + (r() - 0.5) * 0.3, 0.04, 1.0, 0, (r() - 0.5) * 0.06);   // slabs only in front of the gates
  for (let k = 0; k < 110; k++) {                                                                   // nettles and weeds behind the row
    const b = add(root, BLADE, mat(r() < 0.5 ? C.weed : C.weed2), (r() - 0.5) * (W + 6), 0.02, -d - 0.3 - r() * 3, (r() - 0.5) * 0.5, 0, (r() - 0.5) * 0.5);
    b.scale.set(1 + r(), 0.35 + r() * 0.6, 1 + r());
  }
  for (let k = 0; k < 14; k++) cyl(root, k % 3 ? C.green : C.rust, 0.04, 0.2, (r() - 0.5) * W, 0.05, -d - 0.5 - r() * 2.5, Math.PI / 2, 0).rotation.y = r() * 6;   // bottles
  for (let k = 0; k < 22; k++) box(root, r() < 0.6 ? C.slab : C.roof, 0.15 + r() * 0.4, 0.1 + r() * 0.25, 0.15 + r() * 0.4, (r() - 0.5) * (W + 4), 0.08, -d - 0.4 - r() * 3, r(), r() * 3, r() * 0.5);   // rubble
}

/** Post with one bare bulb in a shade. A fake glow (no real light), warm and weak, flickers a little. */
function buildLamp(root, x, z) {
  const L = G.lamp, lamp = new THREE.Group();
  lamp.userData.noMerge = true;
  box(lamp, C.wood, 0.16, L.height, 0.16, x, L.height / 2, z);
  box(lamp, C.wood, 0.9, 0.08, 0.08, x - 0.35, L.height - 0.1, z, 0, 0, 0.12);
  const hx = x - 0.75, hy = L.height - 0.2;
  add(lamp, new THREE.ConeGeometry(0.24, 0.16, 7, 1, true), new THREE.MeshLambertMaterial({ color: C.steel, side: THREE.DoubleSide }), hx, hy + 0.08, z);
  const bulbMat = new THREE.MeshBasicMaterial({ color: C.bulb });
  add(lamp, new THREE.SphereGeometry(0.06, 6, 4), bulbMat, hx, hy - 0.04, z);
  const poolMat = new THREE.MeshBasicMaterial({ color: C.bulb, transparent: true, opacity: L.poolOpacity, depthWrite: false });
  const pool = add(lamp, new THREE.CircleGeometry(L.pool, 18), poolMat, hx, 0.04, z, -Math.PI / 2);
  const haloMat = new THREE.MeshBasicMaterial({ color: C.bulb, transparent: true, opacity: 0.1, depthWrite: false });
  add(lamp, new THREE.CircleGeometry(L.pool * 0.45, 14), haloMat, hx, 0.045, z, -Math.PI / 2);
  root.add(lamp);
  return {
    group: lamp, position: new THREE.Vector3(hx, hy, z),
    update(t) {                                                       // flicker: slow drift plus the odd dip
      const k = 1 - L.flicker * (0.5 + 0.5 * Math.sin(t * 7.1) * Math.sin(t * 2.3)) - (Math.sin(t * 31) > 0.96 ? 0.1 : 0);
      poolMat.opacity = L.poolOpacity * k; bulbMat.color.setHex(C.bulb).multiplyScalar(0.8 + 0.2 * k);
    },
  };
}

// ---- the row -------------------------------------------------------------------------------

/**
 * count: garages in the row. seed: same seed, same row. doors: optional array of 'locked' | 'ajar' | 'torn'
 * to force states (otherwise rolled by chance). ground / lamp: extras that can be left off when the
 * depot already has its own ground. Returns { group, colliders (Box3 in the group's parent space),
 * garages [{ index, x, w, h, state, bounds }], lamp, update(t) }.
 */
export function createGarageRow({ count = G.count, seed = 1, doors = null, ground = true, lamp = true, position = null, yaw = 0 } = {}) {
  const r = rng(seed * 7919 + 13);
  const inner = new THREE.Group(), group = new THREE.Group();
  group.name = 'garageRow';
  const idx = shuffled(count, r);
  const wideI = idx[0], backI = idx[1], leanI = idx[2], flatI = idx[3], leftI = idx[4 % count];
  const tyreSet = new Set(idx.slice(5, 5 + G.tyreRoofs));
  const antI = idx[count > 6 ? 6 : 0], flagI = idx[count > 7 ? 7 : 1];
  const cch = G.doorChances, paints = [C.green, C.teal, C.grey, C.green, C.grey];

  const numbers = shuffled(G.doorNumbers.length, r);                  // no two doors with the same number
  const specs = [];
  for (let i = 0; i < count; i++) {
    const roll = r();
    const state = doors?.[i] ?? (roll < cch.locked ? 'locked' : roll < cch.locked + cch.ajar ? 'ajar' : 'torn');
    const color = paints[Math.floor(r() * paints.length)];
    specs.push({
      i, seed: seed * 100 + i, state, color, w: i === wideI ? G.wideWidth : G.width, d: G.depth,
      h: +(G.heightMin + r() * (G.heightMax - G.heightMin)).toFixed(2),
      doorColor: i === leftI ? G.leftoverDoor : color,
      flat: i === flatI, tar: r() < G.tarChance, tyres: tyreSet.has(i),
      slab: r() < G.slabChance, sleepers: r() < G.sleeperChance,
      antenna: i === antI, flag: i === flagI, number: G.doorNumbers[numbers[i % numbers.length]],
    });
  }
  if (specs[leftI].doorColor === specs[leftI].color) specs[leftI].doorColor = specs[leftI].color === C.teal ? C.green : C.teal;   // "leftovers" must differ
  const wreckAt = specs.find((s) => s.state !== 'locked') ?? null;
  if (wreckAt) wreckAt.wreck = true;

  const W = specs.reduce((a, s) => a + s.w, 0);
  const colliders = [], garages = [], xs = [];
  let x = -W / 2;
  for (const s of specs) {
    const xc = x + s.w / 2; x += s.w;
    const zset = s.i === backI ? -G.setback : 0;
    const built = buildGarage(s, r);
    built.group.position.set(xc, 0, zset);
    if (s.i === leanI) built.group.rotation.z = (r() < 0.5 ? -1 : 1) * G.leanDeg * Math.PI / 180;   // visual only
    inner.add(built.group);
    for (const c of built.colliders) { c.min.x += xc; c.max.x += xc; c.min.z += zset; c.max.z += zset; colliders.push(c); }
    xs.push(xc);
    garages.push({ index: s.i, x: xc, z: zset, w: s.w, h: s.h, state: s.state, flat: s.flat, wreck: !!s.wreck, number: s.number });
  }
  if (ground) buildSurroundings(inner, W, G.depth, r, xs);
  const lampObj = lamp ? buildLamp(inner, W / 2 + 1.2, 1.8) : null;

  group.add(inner);
  const stats = mergeStatic(inner);                                   // identity transform: safe to bake
  if (position) group.position.copy(position);
  group.rotation.y = yaw;
  group.updateMatrixWorld(true);
  // Box3 colliders stay axis aligned: at a yaw that is not a quarter turn they grow into big squares that block the alley.
  // Rows at an angle need stepped colliders (a later depot stage); until then only quarter turns are safe.
  const q = yaw / (Math.PI / 2);
  if (Math.abs(q - Math.round(q)) > 1e-3) console.warn('createGarageRow: yaw', yaw, 'is not a quarter turn; colliders will be oversized');
  for (const c of colliders) c.applyMatrix4(group.matrixWorld);
  return { group, colliders, garages, lamp: lampObj, width: W, stats, update: (t) => lampObj?.update(t) };
}
