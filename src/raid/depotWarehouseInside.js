// Inside the goods shed: flaking whitewashed brick, a concrete floor gone to dirt, the
// wooden roof trusses, moonlight through the holes in the roof and the broken panes.
// Somebody has been sleeping here: a rotten mattress in the corner with empty bottles
// round it and a burnt-out fire drum. Stacks of old Soviet freight crates (green paint or
// bare planks, stencilled НЕ КАНТОВАТЬ, ВЕРХ and arrows), a heap of scrap, an oil drum.
//
// Built in the shed's local frame (see depotWarehouse.js): DX, DZ the outer half sizes,
// T the wall thickness. Returns the meshes plus boxes (local) for bumping and steering.
import * as THREE from 'three';
import { rng, toTexture, interiorWallTexture } from './depotTextures.js';
import { createDrum, createScrapHeap } from './depotJunk.js';

const COL = {
  wood: 0x332c24, woodLight: 0x4a3f2e, reveal: 0x6e3a2a, ash: 0x2b2926, rust: 0x5a3a26,
  bottleGreen: 0x3d5a3a, bottleBrown: 0x4a3324, bottleClear: 0x8f948c, blanket: 0x41463a,
};
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);

function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  return [c, c.getContext('2d')];
}

// The floor: cracked concrete under a layer of dirt, pigeon droppings, rubble, a dark
// patch where the roof leaks.
export function floorTexture(W, D, seed) {
  const PX = 10;
  const [c, g] = canvas(Math.round(W * PX), Math.round(D * PX));
  const r = rng(seed);
  g.fillStyle = '#4e4c46';
  g.fillRect(0, 0, c.width, c.height);
  for (let i = 0; i < 700; i++) {
    g.fillStyle = `rgba(${['43,37,32', '91,84,67', '95,93,86'][Math.floor(r() * 3)]},${0.2 + r() * 0.4})`;
    g.fillRect(r() * c.width, r() * c.height, 1 + r() * 6, 1 + r() * 6);
  }
  g.strokeStyle = 'rgba(20,22,15,0.6)';
  for (let i = 0; i < 14; i++) {
    g.beginPath();
    let x = r() * c.width, y = r() * c.height;
    g.moveTo(x, y);
    for (let k = 0; k < 6; k++) { x += (r() - 0.5) * 30; y += (r() - 0.5) * 30; g.lineTo(x, y); }
    g.stroke();
  }
  for (let i = 0; i < 4; i++) {   // wet patches under the roof holes
    const x = r() * c.width, y = r() * c.height, rad = 10 + r() * 20;
    const grad = g.createRadialGradient(x, y, 1, x, y, rad);
    grad.addColorStop(0, 'rgba(20,22,15,0.6)'); grad.addColorStop(1, 'rgba(20,22,15,0)');
    g.fillStyle = grad; g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
  }
  for (let i = 0; i < 160; i++) {   // droppings
    g.fillStyle = 'rgba(168,164,151,0.7)';
    g.fillRect(r() * c.width, r() * c.height, 1, 1);
  }
  return toTexture(c);
}

// A rotten mattress: dirty cream ticking with faded blue-grey stripes, brown stains,
// mould, a torn corner showing the yellowed stuffing.
function mattressTexture(seed) {
  const [c, g] = canvas(64, 128);
  const r = rng(seed);
  g.fillStyle = '#8f8a78';
  g.fillRect(0, 0, 64, 128);
  for (let x = 2; x < 64; x += 8) { g.fillStyle = 'rgba(90,102,112,0.55)'; g.fillRect(x, 0, 2, 128); }
  for (let i = 0; i < 7; i++) {
    const x = r() * 64, y = r() * 128, rad = 6 + r() * 16;
    const grad = g.createRadialGradient(x, y, 1, x, y, rad);
    grad.addColorStop(0, `rgba(${r() < 0.5 ? '74,63,46' : '91,84,67'},0.8)`);
    grad.addColorStop(0.7, 'rgba(74,63,46,0.35)');
    grad.addColorStop(1, 'rgba(74,63,46,0)');
    g.fillStyle = grad; g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
  }
  for (let i = 0; i < 60; i++) { g.fillStyle = 'rgba(61,66,50,0.6)'; g.fillRect(r() * 64, r() * 128, 2, 2); }   // mould
  g.fillStyle = '#7a6c44';                                                                                   // the tear
  g.beginPath(); g.moveTo(44, 100); g.lineTo(62, 96); g.lineTo(60, 124); g.lineTo(50, 118); g.closePath(); g.fill();
  g.strokeStyle = 'rgba(30,29,27,0.6)'; g.lineWidth = 1;
  g.stroke();
  return toTexture(c);
}

// A Soviet freight crate's side: planks, two dark battens, stencils. painted: faded
// green paint (most of the army-surplus ones), else bare grey wood.
export function crateTexture(seed, painted) {
  const [c, g] = canvas(128, 72);
  const r = rng(seed);
  const base = painted ? ['#4a4f3f', '#434934', '#3d4232'][Math.floor(r() * 3)] : ['#5a4632', '#5b5443'][Math.floor(r() * 2)];
  g.fillStyle = base;
  g.fillRect(0, 0, 128, 72);
  for (let y = 0; y < 72; y += 12) {       // plank seams and grain
    g.fillStyle = 'rgba(20,18,14,0.6)'; g.fillRect(0, y, 128, 1);
    for (let k = 0; k < 6; k++) { g.fillStyle = 'rgba(20,18,14,0.18)'; g.fillRect(r() * 128, y + 2 + r() * 8, 10 + r() * 30, 1); }
  }
  if (painted) {                           // paint worn off the edges, bare wood showing
    for (let i = 0; i < 14; i++) { g.fillStyle = 'rgba(90,70,50,0.6)'; g.fillRect(r() * 128, r() < 0.5 ? r() * 6 : 66 + r() * 6, 4 + r() * 14, 2 + r() * 3); }
  }
  g.fillStyle = 'rgba(20,18,14,0.75)';     // corner battens
  g.fillRect(0, 0, 7, 72); g.fillRect(121, 0, 7, 72);
  // stencils, black, partly gone
  g.fillStyle = painted ? 'rgba(20,20,18,0.75)' : 'rgba(30,29,27,0.7)';
  g.font = 'bold 9px monospace';
  g.textAlign = 'left';
  const roll = r();
  if (roll < 0.4) { g.fillText('НЕ КАНТОВАТЬ', 14, 22); g.fillText('БРУТТО 46 КГ', 14, 58); }
  else if (roll < 0.75) { g.fillText('ВЕРХ', 18, 40); g.fillText(`№ ${100 + Math.floor(r() * 899)}-${Math.floor(r() * 90 + 10)}`, 60, 58); }
  else { g.fillText('ОСТОРОЖНО', 18, 22); g.fillText('ГОСТ 2991-85', 18, 58); }
  // the up arrows (two, side by side) and a stencilled rain umbrella's dome
  const ax = 98, ay = 18;
  for (const dx of [0, 10]) {
    g.fillRect(ax + dx - 1, ay + 6, 3, 14);
    g.beginPath(); g.moveTo(ax + dx - 5, ay + 7); g.lineTo(ax + dx + 0.5, ay); g.lineTo(ax + dx + 6, ay + 7); g.fill();
  }
  if (r() < 0.5) { g.beginPath(); g.arc(103, 56, 7, Math.PI, 0); g.fill(); g.fillRect(102, 56, 2, 8); }
  for (let i = 0; i < 40; i++) { g.fillStyle = 'rgba(30,29,27,0.25)'; g.fillRect(r() * 128, r() * 72, 2 + r() * 4, 1 + r() * 3); }
  return toTexture(c);
}

/**
 * The inner skin of a segment: a whitewashed plane per face looking in, the openings mirrored,
 * and brick reveals through the wall's thickness round each opening. faces / layout as in
 * the outer walls; a flat-topped segment has GABLE 0.
 */
export function buildInnerWalls(group, { faces, layout, H, GABLE, DX, T, seed }) {
  const revealGeo = new THREE.BoxGeometry(1, 1, 1);
  const reveals = [];
  for (const [name, f] of Object.entries(faces)) {
    const gable = GABLE > 0 && (name === 'north' || name === 'south');
    const L = f.len, Lin = L - 2 * T;
    const ops = layout[name].map((o) => ({ ...o, x: L - T - (o.x + o.w) }));
    const hIn = gable ? H + (GABLE * T) / DX : H;
    const gIn = gable ? GABLE - (GABLE * T) / DX : 0;
    const tex = interiorWallTexture({ W: Lin, H: hIn, gable: gIn, openings: ops, seed: seed + name.length * 13 });
    let geo;
    if (gable) {
      geo = new THREE.ShapeGeometry(new THREE.Shape([
        new THREE.Vector2(0, 0), new THREE.Vector2(Lin, 0), new THREE.Vector2(Lin, hIn),
        new THREE.Vector2(Lin / 2, hIn + gIn), new THREE.Vector2(0, hIn),
      ]));
      tex.repeat.set(1 / Lin, 1 / (hIn + gIn));
    } else {
      geo = new THREE.PlaneGeometry(Lin, hIn);
      geo.translate(Lin / 2, hIn / 2, 0);
    }
    const wall = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ map: tex, alphaTest: 0.5 }));
    wall.position.copy(f.at(L - T, 0, -T));
    wall.rotation.y = f.rot + Math.PI;
    group.add(wall);
    // the brick reveals round each opening, through the wall's thickness
    for (const o of layout[name]) {
      const cx = o.x + o.w / 2, top = o.y + o.h + (o.arch ? o.w * 0.12 : 0);
      for (const s of [-1, 1]) reveals.push({ p: f.at(cx + s * o.w / 2, o.y + (top - o.y) / 2, -T / 2), s: [0.04, top - o.y, T], rot: f.rot });
      reveals.push({ p: f.at(cx, top, -T / 2), s: [o.w, 0.04, T], rot: f.rot });
      if (o.y > 0.1) reveals.push({ p: f.at(cx, o.y, -T / 2), s: [o.w, 0.04, T], rot: f.rot });
    }
  }
  const revealMesh = new THREE.InstancedMesh(revealGeo, lambert(COL.reveal), reveals.length);
  const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), sc = new THREE.Vector3();
  reveals.forEach((rv, i) => {
    m4.compose(rv.p, q.setFromEuler(e.set(0, rv.rot, 0)), sc.set(...rv.s));
    revealMesh.setMatrixAt(i, m4);
  });
  group.add(revealMesh);
}

/**
 * Roof trusses at the given z positions (tie beam, two rafters, king post) plus the purlins
 * and the ridge beam from z0 to z1. The old shed and the annex share the roof, so both call this.
 * brokenAt: a z where one tie beam has rotted through and hangs.
 */
export function buildTrusses(group, { DX, T, H, GABLE, zs, z0, z1, brokenAt = null }) {
  const IX = DX - T;
  const wood = lambert(COL.wood);
  const slope = Math.atan2(GABLE, DX);
  const peak = H + GABLE - 0.12;
  const rafterLen = Math.hypot(IX, peak - H);
  for (const z of zs) {
    const broken = brokenAt !== null && Math.abs(z - brokenAt) < 0.1;
    const tie = box(IX * 2, 0.2, 0.16, wood);
    if (broken) { tie.rotation.z = 0.35; tie.position.set(-1.6, H - 1.0, z); tie.scale.x = 0.55; }
    else tie.position.set(0, H - 0.05, z);
    group.add(tie);
    for (const s of [-1, 1]) {
      const raf = box(rafterLen, 0.18, 0.14, wood);
      raf.position.set(s * IX / 2, (H + peak) / 2, z);
      raf.rotation.z = -s * slope;
      group.add(raf);
    }
    if (!broken) group.add(at(box(0.14, peak - H, 0.14, wood), 0, (H + peak) / 2, z));
  }
  const len = z1 - z0, zc = (z0 + z1) / 2;
  for (const s of [-1, 1]) group.add(at(box(0.12, 0.14, len, wood), s * IX / 2, (H + peak) / 2 - 0.15, zc));
  group.add(at(box(0.16, 0.16, len, wood), 0, peak - 0.02, zc));
}

/**
 * DX, DZ: the shed's outer half sizes; H the eaves, GABLE the rise; T the walls' thickness.
 * faces: depotWarehouse's FACES; layout: its openings per face (cut right through).
 */
export function createWarehouseInside({ DX, DZ, H, GABLE, T, faces, layout, floorY = 0, seed = 77 }) {
  const group = new THREE.Group();
  const r = rng(seed);
  const solids = [], navBoxes = [];
  const IX = DX - T, IZ = DZ - T;

  buildInnerWalls(group, { faces, layout, H, GABLE, DX, T, seed });
  // wall plates along the tops of the long walls, closing the gap up to the roof
  for (const s of [-1, 1]) group.add(at(box(T + 0.05, 0.35, DZ * 2, COL.reveal), s * (DX - T / 2), H + 0.1, 0));

  // ---- floor ----
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(IX * 2, IZ * 2), new THREE.MeshLambertMaterial({ map: floorTexture(IX * 2, IZ * 2, seed + 1) }));
  floor.rotation.x = -Math.PI / 2;
  floor.position.y = floorY + 0.02;
  floor.userData.groundOnly = true;
  group.add(floor);

  // ---- roof trusses: tie beam, two rafters, king post; purlins and a ridge beam ----
  const zs = [];
  for (let z = -DZ + 3; z <= DZ - 3 + 1e-6; z += 3) zs.push(z);
  buildTrusses(group, { DX, T, H, GABLE, zs, z0: -DZ, z1: DZ, brokenAt: -3 });

  // Everything standing on the floor goes in this group, lifted to the floor's height.
  const stuff = new THREE.Group();
  stuff.position.y = floorY;
  group.add(stuff);

  // ---- somebody's corner: a mattress, a blanket, bottles, a fire drum (south-west) ----
  const mat = new THREE.Mesh(new THREE.BoxGeometry(1.9, 0.14, 0.9, 6, 1, 3), new THREE.MeshLambertMaterial({ map: mattressTexture(seed + 2) }));
  {
    // sagging in the middle, one corner curled up
    const p = mat.geometry.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), zz = p.getZ(i);
      p.setY(i, p.getY(i) - 0.03 * Math.cos((x / 0.95) * Math.PI / 2) + (x > 0.7 && zz > 0.3 ? 0.06 : 0));
    }
    mat.geometry.computeVertexNormals();
  }
  const MX = -IX + 1.1, MZ = -IZ + 0.6;
  mat.rotation.y = 0.07;
  stuff.add(at(mat, MX, 0.09, MZ));
  const blanket = box(1.0, 0.06, 0.8, COL.blanket);
  blanket.rotation.set(0.05, 0.5, 0.08);
  stuff.add(at(blanket, MX + 0.4, 0.19, MZ + 0.05));
  // empty bottles: green, brown, clear; standing, lying, one broken
  const glassClear = lambert(COL.bottleClear, { transparent: true, opacity: 0.6 });
  const glass = [lambert(COL.bottleGreen), lambert(COL.bottleBrown), glassClear];
  for (let i = 0; i < 11; i++) {
    const b = new THREE.Group();
    const m = glass[Math.floor(r() * 3)];
    b.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.2, 7), m), 0, 0.1, 0));
    b.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.035, 0.09, 6), m), 0, 0.245, 0));
    const lying = r() < 0.55;
    const x = MX - 0.9 + r() * 2.4, z = MZ + 0.55 + r() * 0.9;
    if (lying) { b.rotation.set(0, r() * 6, Math.PI / 2); b.position.set(x, 0.06, z); }
    else b.position.set(x, 0.02, z);
    stuff.add(b);
  }
  // a burnt-out drum they made a fire in, with ash round its foot
  const fire = new THREE.Group();
  fire.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.29, 0.29, 0.88, 12, 1, true), lambert(COL.rust, { side: THREE.DoubleSide })), 0, 0.44, 0));
  fire.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.27, 0.27, 0.05, 12), lambert(COL.ash)), 0, 0.6, 0));
  const ash = new THREE.Mesh(new THREE.CircleGeometry(0.7, 10), lambert(COL.ash));
  ash.rotation.x = -Math.PI / 2;
  fire.add(at(ash, 0, 0.025, 0));
  for (let i = 0; i < 4; i++) {   // charred sticks
    const st = box(0.05, 0.05, 0.5, 0x1e1d1b);
    st.rotation.set(0, r() * 3, 0.2);
    fire.add(at(st, (r() - 0.5) * 0.8, 0.04, (r() - 0.5) * 0.8));
  }
  fire.position.set(MX + 1.9, 0, MZ + 1.3);
  stuff.add(fire);
  solids.push(new THREE.Box3(new THREE.Vector3(MX + 1.6, 0, MZ + 1.0), new THREE.Vector3(MX + 2.2, 0.9, MZ + 1.6)));

  // ---- an oil drum, a lying one, and a heap of scrap ----
  for (const [x, z, lying, s] of [[IX - 0.6, -IZ + 1.4, false, 3], [IX - 1.3, -IZ + 0.9, true, 4], [-IX + 0.6, 2.6, false, 5]]) {
    const d = createDrum(seed + s, { lying, dent: s === 4 ? 0.12 : 0 });
    if (lying) d.rotation.y = 0.5;
    stuff.add(at(d, x, 0, z));
    solids.push(new THREE.Box3(new THREE.Vector3(x - 0.45, 0, z - 0.45), new THREE.Vector3(x + 0.45, 0.9, z + 0.45)));
  }
  const heap = createScrapHeap(seed + 6, 1.2);
  stuff.add(at(heap, 2.6, 0, 1.6));
  solids.push(new THREE.Box3(new THREE.Vector3(1.8, 0, 0.8), new THREE.Vector3(3.4, 0.8, 2.4)));
  navBoxes.push({ x0: 1.8, z0: 0.8, x1: 3.4, z1: 2.4 });

  // ---- stacks of crates in the north half ----
  const crateMats = [];
  for (let i = 0; i < 6; i++) crateMats.push(new THREE.MeshLambertMaterial({ map: crateTexture(seed + 40 + i, i < 4) }));
  const CW = 1.1, CH = 0.6, CD = 0.75;
  const stacks = [[IX - 0.7, IZ - 1.0, 3, 2], [IX - 0.7, IZ - 3.0, 2, 2], [-IX + 0.7, IZ - 1.2, 3, 2], [-IX + 0.8, IZ - 3.6, 1, 1], [0.4, IZ - 0.6, 2, 2]];
  for (const [sx, sz, high, rows] of stacks) {
    for (let k = 0; k < rows; k++) {
      for (let j = 0; j < high; j++) {
        const c = box(CW, CH, CD, crateMats[Math.floor(r() * crateMats.length)]);
        c.rotation.y = (r() - 0.5) * 0.12;
        c.position.set(sx + (r() - 0.5) * 0.08, CH / 2 + j * CH, sz - k * (CD + 0.02) + (r() - 0.5) * 0.06);
        stuff.add(c);
      }
    }
    const z0 = sz - (rows - 1) * (CD + 0.02) - CD / 2, z1 = sz + CD / 2;
    solids.push(new THREE.Box3(new THREE.Vector3(sx - CW / 2 - 0.05, 0, z0 - 0.05), new THREE.Vector3(sx + CW / 2 + 0.05, high * CH, z1 + 0.05)));
    navBoxes.push({ x0: sx - CW / 2, z0, x1: sx + CW / 2, z1 });
  }
  // one fallen off, lying on its side, lid split
  const fallen = box(CW, CH, CD, crateMats[1]);
  fallen.rotation.set(0, 0.7, Math.PI / 2);
  stuff.add(at(fallen, -IX + 2.0, CD / 2 - 0.05, IZ - 2.6));
  solids.push(new THREE.Box3(new THREE.Vector3(-IX + 1.55, 0, IZ - 3.1), new THREE.Vector3(-IX + 2.45, 0.7, IZ - 2.1)));

  for (const b of solids) { b.min.y += floorY; b.max.y += floorY; }
  return { group, solids, navBoxes };
}
