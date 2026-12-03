// A Soviet transformer substation (трансформаторная подстанция, ТП) beside the slab road
// before the goods yard, and the old power line that feeds it: a short row of wooden poles
// walking in from the north edge of the map, three sagging wires between them, ending on
// three porcelain insulators on a little gantry on the roof.
//
// The station is a squat grey silicate-brick box with a tar-paper roof, a steel door with a
// faded warning sign, a vent grille, grime and one patch of fallen plaster. Wires are thin
// dark boxes merged into one mesh (no shadows); poles and the station are solid.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { rng, toTexture, brickFill, soot, streaks, rust } from './depotTextures.js';

// ---- tunables -----------------------------------------------------------------------
export const SUBSTATION = {
  x: 37.0, z: 24.0,          // centre of the station; the door faces -x, towards the road
  w: 2.8, l: 3.5, h: 3.0,    // size: x (depth), z (length), height
  poles: [[45, 97], [45, 72], [45, 48], [45, 29]],   // the line, from the map's edge to the station
  poleH: 6.6, sagPerM: 0.024,
};
const COL = {
  rust: 0x5a3a26, steel: 0x2b2d27, black: 0x1e1d1b, wood: 0x4a3f2e, plinth: 0x6a675e,
  tar: 0x2a2926, porcelain: 0xb5b1a0, door: 0x4a4f3f, concrete: 0x8f8d84,
};
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);
const cyl = (r0, r1, h, c, seg = 8) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), lambert(c));
const PX = 64;   // texture pixels per metre

// Grey silicate brick, sooty under the roof edge, damp at the foot, rain streaks.
// `plaster`: one patch where the render has fallen off (shows darker brick under it).
function wallTexture(wm, hm, seed, { plaster = null, lower = true } = {}) {
  const W = Math.round(wm * PX), H = Math.round(hm * PX);
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const r = rng(seed);
  brickFill(g, r, 0, 0, W, H, PX, { mortar: '#5f5d56', shades: ['#85837b', '#8f8d84', '#7a7870', '#918f86', '#85837b'] });
  streaks(g, r, 0, W, 0, { count: 18, len: [30, 110], alpha: [0.1, 0.3] });
  soot(g, 0, 0, W, 26, 0.4);
  rust(g, r, 0, 0, W, H * 0.3, 2, [3, 8]);
  if (plaster) {                       // whitewash/render patch, partly fallen off
    const [px, py, pw, ph] = plaster.map((v) => v * PX);
    g.fillStyle = '#a8a497'; g.fillRect(px, py, pw, ph);
    for (let i = 0; i < 26; i++) {     // bites out of it: brick showing through
      g.fillStyle = r() < 0.5 ? '#6f6d66' : '#7a7870';
      g.fillRect(px + r() * pw, py + r() * ph, 4 + r() * 12, 3 + r() * 8);
    }
    g.fillStyle = 'rgba(20,18,14,0.25)'; g.fillRect(px, py + ph - 3, pw, 3);
  }
  if (lower) {                          // damp and moss at the foot
    const foot = g.createLinearGradient(0, H, 0, H - 50);
    foot.addColorStop(0, 'rgba(74,79,63,0.65)');
    foot.addColorStop(1, 'rgba(74,79,63,0)');
    g.fillStyle = foot; g.fillRect(0, H - 50, W, 50);
  }
  return toTexture(c, { repeat: true });
}

// The warning plate on the door: faded red band, cream plate, a lightning triangle in
// faded yellow and black, a hand-painted ВЫСОКОЕ НАПРЯЖЕНИЕ.
function signTexture() {
  const c = document.createElement('canvas');
  c.width = 128; c.height = 96;
  const g = c.getContext('2d');
  g.fillStyle = '#e8dfc8'; g.fillRect(0, 0, 128, 96);
  g.fillStyle = '#8a4a35'; g.fillRect(0, 0, 128, 14);
  g.strokeStyle = '#1e1d1b'; g.lineWidth = 3; g.strokeRect(2, 2, 124, 92);
  g.fillStyle = '#b39a4a';                                  // warning triangle
  g.beginPath(); g.moveTo(64, 20); g.lineTo(88, 62); g.lineTo(40, 62); g.closePath(); g.fill();
  g.strokeStyle = '#1e1d1b'; g.lineWidth = 3; g.stroke();
  g.fillStyle = '#1e1d1b';                                  // the bolt
  g.beginPath(); g.moveTo(68, 30); g.lineTo(55, 50); g.lineTo(63, 50); g.lineTo(59, 60); g.lineTo(73, 40); g.lineTo(65, 40); g.closePath(); g.fill();
  g.font = 'bold 10px sans-serif'; g.textAlign = 'center';
  g.fillStyle = '#8a4a35'; g.fillText('ВЫСОКОЕ', 64, 77); g.fillText('НАПРЯЖЕНИЕ', 64, 89);
  const r = rng(11);
  for (let i = 0; i < 40; i++) { g.fillStyle = `rgba(90,58,38,${0.15 + r() * 0.25})`; g.fillRect(r() * 128, r() * 96, 2 + r() * 8, 2 + r() * 4); }
  return toTexture(c);
}

// The steel door: guard-green paint worn through to rust along the bottom and the edges.
function doorTexture() {
  const c = document.createElement('canvas');
  c.width = 64; c.height = 128;
  const g = c.getContext('2d');
  const r = rng(21);
  g.fillStyle = '#4a4f3f'; g.fillRect(0, 0, 64, 128);
  g.fillStyle = '#41463a'; g.fillRect(6, 8, 52, 112);                // pressed panel
  g.strokeStyle = '#2f4a2e'; g.lineWidth = 2; g.strokeRect(6, 8, 52, 112);
  for (let i = 0; i < 40; i++) { g.fillStyle = `rgba(90,58,38,${0.25 + r() * 0.4})`; g.fillRect(r() * 64, 70 + r() * 58, 2 + r() * 8, 2 + r() * 10); }
  streaks(g, r, 0, 64, 0, { count: 8, len: [20, 70], color: '40,22,14', alpha: [0.2, 0.4] });
  return toTexture(c);
}

// One thin wire as a chain of small dark boxes, sagging like a catenary (a parabola is
// close enough). Returns box geometries already in world space.
function wireGeoms(a, b, sagPerM, parts = []) {
  const len = a.distanceTo(b);
  const sag = Math.min(0.8, len * sagPerM);
  const N = Math.max(4, Math.round(len / 2.5));
  const prev = a.clone();
  const m = new THREE.Matrix4(), up = new THREE.Vector3(0, 1, 0);
  for (let i = 1; i <= N; i++) {
    const t = i / N;
    const p = a.clone().lerp(b, t);
    p.y -= 4 * sag * t * (1 - t);
    const mid = prev.clone().add(p).multiplyScalar(0.5);
    const seg = prev.distanceTo(p);
    const geo = new THREE.BoxGeometry(0.028, 0.028, seg + 0.01);
    m.lookAt(mid, p, up);
    m.setPosition(mid);
    geo.applyMatrix4(m);
    parts.push(geo);
    prev.copy(p);
  }
  return parts;
}

// A porcelain insulator: a pin and three ribbed discs. Origin at its foot.
function insulator() {
  const g = new THREE.Group();
  g.add(at(cyl(0.025, 0.025, 0.12, COL.steel, 5), 0, 0.06, 0));
  for (let i = 0; i < 3; i++) g.add(at(cyl(0.05 + 0.02 * (2 - i) + 0.01, 0.07 + 0.02 * (2 - i), 0.05, COL.porcelain, 8), 0, 0.1 + i * 0.065, 0));
  return g;
}

/** Returns { group, colliders (Box3), navBoxes, sightBoxes, keepClear ([x, z, radius] for the groves) }. */
export function createSubstation(opts = {}) {
  const S = { ...SUBSTATION, ...opts };
  const group = new THREE.Group();
  const station = new THREE.Group();
  station.position.set(S.x, 0, S.z);
  group.add(station);
  const { w, l, h } = S;

  // ---- the brick body: east/west faces are l wide, north/south faces w wide ----
  const walls = [
    lambert(0xffffff, { map: wallTexture(l, h, 31, { plaster: [0.4, 0.5, 1.1, 1.0] }) }),   // +x east: fallen plaster
    lambert(0xffffff, { map: wallTexture(l, h, 32) }),                                       // -x west: the door side
    lambert(COL.tar),                                                                       // roof (plain tar paper)
    lambert(COL.plinth),
    lambert(0xffffff, { map: wallTexture(w, h, 33) }),                                       // +z north
    lambert(0xffffff, { map: wallTexture(w, h, 34) }),                                       // -z south: the vent
  ];
  station.add(at(new THREE.Mesh(new THREE.BoxGeometry(w, h, l), walls), 0, h / 2, 0));
  // plinth: a slightly wider stone course at the foot
  station.add(at(box(w + 0.12, 0.3, l + 0.12, COL.plinth), 0, 0.15, 0));
  // tar-paper roof slab on top, with a rusty drip edge round it
  station.add(at(box(w + 0.3, 0.1, l + 0.3, COL.tar), 0, h + 0.05, 0));
  const edge = (ww, dd, x, z) => station.add(at(box(ww, 0.14, dd, COL.rust), x, h + 0.07, z));
  edge(w + 0.34, 0.06, 0, (l + 0.3) / 2); edge(w + 0.34, 0.06, 0, -(l + 0.3) / 2);
  edge(0.06, l + 0.3, (w + 0.3) / 2, 0); edge(0.06, l + 0.3, -(w + 0.3) / 2, 0);

  // ---- the door (west face, a little off-centre), its warning sign, a louvre above ----
  const dz = -0.5;
  const doorMat = lambert(0xffffff, { map: doorTexture() });
  station.add(at(box(0.07, 2.1, 1.05, doorMat), -w / 2 - 0.035, 1.05 + 0.15, dz));
  station.add(at(box(0.09, 2.2, 0.08, COL.steel), -w / 2 - 0.04, 1.25, dz - 0.55));    // frame
  station.add(at(box(0.09, 2.2, 0.08, COL.steel), -w / 2 - 0.04, 1.25, dz + 0.55));
  station.add(at(box(0.09, 0.08, 1.18, COL.steel), -w / 2 - 0.04, 2.34, dz));
  station.add(at(box(0.05, 0.05, 0.14, COL.black), -w / 2 - 0.09, 1.2, dz + 0.4));      // handle
  const signMat = new THREE.MeshLambertMaterial({ map: signTexture() });
  const sign = box(0.02, 0.42, 0.55, signMat);
  station.add(at(sign, -w / 2 - 0.09, 1.65, dz));                                       // on the door
  // a louvre above the door: dark opening with steel slats
  station.add(at(box(0.04, 0.3, 0.9, COL.black), -w / 2 - 0.02, 2.65, dz));
  for (let k = 0; k < 4; k++) station.add(at(box(0.07, 0.025, 0.96, COL.steel), -w / 2 - 0.045, 2.54 + k * 0.07, dz));
  // south-wall vent: dark opening with slats
  station.add(at(box(0.9, 0.5, 0.05, COL.black), 0.3, 0.9, -l / 2 - 0.02));
  for (let i = 0; i < 6; i++) station.add(at(box(0.96, 0.03, 0.07, COL.steel), 0.3, 0.7 + i * 0.075, -l / 2 - 0.045));
  station.add(at(box(1.0, 0.04, 0.08, COL.steel), 0.3, 1.16, -l / 2 - 0.045));
  station.add(at(box(1.0, 0.04, 0.08, COL.steel), 0.3, 0.64, -l / 2 - 0.045));

  // ---- earth strap: a rusty steel band down the east wall, into a short rod ----
  station.add(at(box(0.02, h - 0.1, 0.06, COL.rust), w / 2 + 0.02, h / 2 + 0.05, 1.2));
  station.add(at(box(0.04, 0.04, 0.06, COL.rust), w / 2 + 0.03, 0.15, 1.2));

  // ---- the roof gantry on the north edge: two uprights, a crossbar, three insulators ----
  const GZ = l / 2 - 0.35, GY = h + 0.1;
  const attach = [];
  for (const sx of [-1, 1]) station.add(at(box(0.08, 0.8, 0.08, COL.steel), sx * 1.1, GY + 0.4, GZ));
  station.add(at(box(2.4, 0.08, 0.1, COL.steel), 0, GY + 0.75, GZ));
  for (const x of [-0.8, 0, 0.8]) {
    const ins = insulator();
    ins.position.set(x, GY + 0.79, GZ);
    station.add(ins);
    attach.push(new THREE.Vector3(S.x + x, GY + 0.79 + 0.3, S.z + GZ));
  }

  // ---- the line: wooden poles and the wires between them ----
  const poles = new THREE.Group();
  poles.userData.acoustic = 'wood';
  const P = S.poles.map(([x, z]) => new THREE.Vector3(x, 0, z));
  const stationPt = new THREE.Vector3(S.x, 0, S.z);
  const geoms = [];
  const attachAt = [];                    // per pole: its three insulator tips in world space
  P.forEach((p, i) => {
    const prev = i > 0 ? P[i - 1] : p.clone().add(new THREE.Vector3(0, 0, 10));
    const next = i < P.length - 1 ? P[i + 1] : stationPt;
    const dirIn = p.clone().sub(prev).setY(0).normalize();
    const dirOut = next.clone().sub(p).setY(0).normalize();
    const head = dirIn.clone().add(dirOut).normalize();
    const arm = new THREE.Vector3(head.z, 0, -head.x);        // crossarm runs across the line
    const pole = new THREE.Group();
    pole.position.copy(p);
    pole.rotation.y = Math.atan2(-arm.z, arm.x);              // local +x -> arm
    poles.add(pole);
    // trunk: tapered, sunk straight in the ground
    pole.add(at(cyl(0.085, 0.14, S.poleH, COL.wood, 7), 0, S.poleH / 2, 0));
    pole.add(at(box(1.8, 0.1, 0.1, COL.wood), 0, S.poleH - 0.45, 0));
    for (const sx of [-1, 1]) {         // two angled braces under the crossarm
      const br = box(0.06, 0.8, 0.06, COL.wood);
      br.position.set(sx * 0.4, S.poleH - 0.8, 0);
      br.rotation.z = sx * 0.7;
      pole.add(br);
    }
    pole.updateMatrix();
    const tips = [];
    for (const [lx, ly] of [[-0.75, S.poleH - 0.4], [0.75, S.poleH - 0.4], [0, S.poleH]]) {
      const ins = insulator();
      ins.position.set(lx, ly, 0);
      pole.add(ins);
      tips.push(new THREE.Vector3(lx, ly + 0.3, 0).applyMatrix4(pole.matrix));
    }
    attachAt.push(tips);
  });

  // wires: match the three conductors by their sideways position across each span
  const connect = (A, B, from, to) => {
    const d = to.clone().sub(from).setY(0).normalize();
    const side = new THREE.Vector3(d.z, 0, -d.x);
    const sortBy = (arr) => arr.slice().sort((u, v) => u.dot(side) - v.dot(side));
    const sa = sortBy(A), sb = sortBy(B);
    for (let k = 0; k < 3; k++) wireGeoms(sa[k], sb[k], S.sagPerM, geoms);
  };
  for (let i = 0; i < P.length - 1; i++) connect(attachAt[i], attachAt[i + 1], P[i], P[i + 1]);
  connect(attachAt[P.length - 1], attach, P[P.length - 1], stationPt);

  // a guy wire from the last pole's top down to a concrete anchor, pulling away from the station
  const lastP = P[P.length - 1];
  const away = lastP.clone().sub(stationPt).setY(0).normalize();
  const anchor = lastP.clone().addScaledVector(away, 3.4);
  wireGeoms(new THREE.Vector3(lastP.x, S.poleH - 1.2, lastP.z), new THREE.Vector3(anchor.x, 0.15, anchor.z), 0, geoms);
  poles.add(at(box(0.5, 0.2, 0.5, COL.concrete), anchor.x, 0.1, anchor.z));

  const wires = new THREE.Mesh(mergeGeometries(geoms), lambert(COL.black));
  wires.userData.noMerge = true;       // stays one mesh of its own
  wires.userData.groundOnly = true;    // takes shadows but never casts them (depot.js decides this)
  wires.frustumCulled = false;         // the box is long; skip a wrong cull
  group.add(wires, poles);

  // ---- solid, nav and sight boxes ----
  const colliders = [], navBoxes = [], sightBoxes = [];
  const sx0 = S.x - w / 2 - 0.1, sx1 = S.x + w / 2 + 0.1, sz0 = S.z - l / 2 - 0.1, sz1 = S.z + l / 2 + 0.1;
  colliders.push(new THREE.Box3(new THREE.Vector3(sx0, 0, sz0), new THREE.Vector3(sx1, h + 0.2, sz1)));
  navBoxes.push({ x0: sx0 - 0.2, z0: sz0 - 0.2, x1: sx1 + 0.2, z1: sz1 + 0.2 });
  sightBoxes.push({ x0: sx0, z0: sz0, x1: sx1, z1: sz1 });
  const keepClear = [[S.x, S.z, 4.2]];
  for (const p of P) {
    colliders.push(new THREE.Box3(new THREE.Vector3(p.x - 0.2, 0, p.z - 0.2), new THREE.Vector3(p.x + 0.2, S.poleH, p.z + 0.2)));
    navBoxes.push({ x0: p.x - 0.5, z0: p.z - 0.5, x1: p.x + 0.5, z1: p.z + 0.5 });
    keepClear.push([p.x, p.z, 1.2]);
  }
  colliders.push(new THREE.Box3(new THREE.Vector3(anchor.x - 0.25, 0, anchor.z - 0.25), new THREE.Vector3(anchor.x + 0.25, 0.3, anchor.z + 0.25)));
  keepClear.push([anchor.x, anchor.z, 1.0]);

  station.userData.acoustic = 'brick';
  return { group, colliders, navBoxes, sightBoxes, keepClear };
}
