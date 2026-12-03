// Coal in the goods yard: a big irregular heap of black coal tipped beside the storage
// track with a shovel left stuck in it and lumps rolled off, and an old open coal wagon
// (a gondola, полувагон) heaped with the same. Low-poly: lumpy icospheres with a dark
// colour per face (coal blacks and ballast grey), nothing shiny.
import * as THREE from 'three';
import { rng, rustyPaintTexture } from './depotTextures.js';

const COAL = [0x14160f, 0x14160f, 0x1e1d1b, 0x1e1d1b, 0x2b2d27];
const COL = { rust: 0x5a3a26, steel: 0x2b2d27, black: 0x1e1d1b, wood: 0x4a3f2e, wheel: 0x14160f, rib: 0x4a3f2e };
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof m === 'number' ? lambert(m) : m);

// One shared material: colours live in the vertices, one per face.
let coalMat = null;
const coalMaterial = () => coalMat || (coalMat = new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true }));

// A lumpy mound: an icosphere with its points pushed about, squashed flat, cut off at the
// ground, every face tinted a different coal black.
function lump(r, radius, sx, sy, sz, detail = 1, rough = 0.28) {
  let geo = new THREE.IcosahedronGeometry(radius, detail);
  const p = geo.attributes.position;
  const jitter = new Map();
  for (let i = 0; i < p.count; i++) {
    const key = `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
    if (!jitter.has(key)) jitter.set(key, 1 + (r() - 0.5) * 2 * rough);
    const k = jitter.get(key);
    // a heap, not a spike: the top is rounded off to a lumpy shoulder
    const y0 = p.getY(i);
    const top = y0 > 0.55 ? 0.55 + (y0 - 0.55) * 0.35 : y0;
    p.setXYZ(i, p.getX(i) * k * sx, Math.max(-0.05, top * k * sy), p.getZ(i) * k * sz);
  }
  geo.computeVertexNormals();
  const col = new Float32Array(p.count * 3), c = new THREE.Color();
  for (let f = 0; f < p.count; f += 3) {
    c.set(COAL[Math.floor(r() * COAL.length)]);
    for (let k = 0; k < 3; k++) col.set([c.r, c.g, c.b], (f + k) * 3);
  }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  return new THREE.Mesh(geo, coalMaterial());
}

/** The heap: about 4 m across, 1.5 m high (about 4.2 x 3 m on the ground), a shovel in it, lumps rolled off. */
export function createCoalHeap(seed = 61) {
  const g = new THREE.Group();
  const r = rng(seed);
  g.add(at(lump(r, 1, 1.8, 2.1, 1.45, 3, 0.2), 0, 0, 0));
  g.add(at(lump(r, 1, 1.1, 1.3, 1.0, 1, 0.22), 1.1, 0, 0.45));
  g.add(at(lump(r, 1, 0.95, 1.0, 0.9, 1, 0.22), -1.0, 0, -0.7));
  g.add(at(lump(r, 1, 0.8, 0.7, 0.8, 1, 0.3), 0.4, 0, -1.2));
  // lumps that rolled off and the black spill round the foot
  for (let i = 0; i < 20; i++) {
    const a = r() * Math.PI * 2, d = 1.7 + r() * 1.3, s = 0.07 + r() * 0.16;
    const m = lump(r, s, 1, 0.7 + r() * 0.4, 1, 0, 0.35);
    m.rotation.y = r() * 3;
    g.add(at(m, Math.cos(a) * d * 1.15, 0.03, Math.sin(a) * d * 0.9));
  }
  // a shovel left stuck in the side: wooden handle, rusty steel blade
  const shovel = new THREE.Group();
  shovel.add(at(box(0.045, 1.35, 0.045, COL.wood), 0, 0.68, 0));
  shovel.add(at(box(0.3, 0.03, 0.3, COL.rust), 0, -0.02, 0.1));
  shovel.add(at(box(0.1, 0.04, 0.05, COL.steel), 0, 1.38, 0));            // the D handle's grip
  shovel.position.set(-0.5, 0.55, 1.05);
  shovel.rotation.set(-0.5, 0.4, 0.28);
  g.add(shovel);
  return g;
}

/** An open coal wagon (gondola) heaped with coal, standing on rails along local z, 8.4 m long. */
export function createCoalWagon(seed = 71) {
  const g = new THREE.Group();
  const r = rng(seed);
  const L = 8.4, W = 2.9, FLOOR = 0.95, SIDE = 1.35;
  const tex = rustyPaintTexture('#5a3a26', seed, { amount: 1.4 });
  tex.wrapS = THREE.RepeatWrapping;
  tex.repeat.set(3, 1);
  const paint = new THREE.MeshLambertMaterial({ map: tex });
  const steel = lambert(COL.steel), ribMat = lambert(COL.rib), wheelMat = lambert(COL.wheel);
  g.add(at(box(W + 0.06, 0.24, L + 0.2, steel), 0, FLOOR, 0));                              // underframe
  for (const s of [-1, 1]) {
    g.add(at(box(0.07, SIDE, L, paint), s * (W / 2), FLOOR + 0.12 + SIDE / 2, 0));           // side walls
    g.add(at(box(0.12, 0.09, L + 0.02, steel), s * (W / 2), FLOOR + 0.12 + SIDE, 0));        // top angle
    for (let k = -3.5; k <= 3.6; k += 1.05) g.add(at(box(0.06, SIDE, 0.12, ribMat), s * (W / 2 + 0.05), FLOOR + 0.12 + SIDE / 2, k));
    g.add(at(box(0.05, 0.1, L - 1.5, steel), s * (W / 2 + 0.05), FLOOR + 0.12 + SIDE * 0.55, 0));
  }
  for (const s of [-1, 1]) {
    g.add(at(box(W, SIDE, 0.07, paint), 0, FLOOR + 0.12 + SIDE / 2, s * L / 2));             // end walls
    g.add(at(box(W, 0.09, 0.12, steel), 0, FLOOR + 0.12 + SIDE, s * L / 2));
    for (const bx of [-0.9, 0.9]) {                                                           // buffers
      const b = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.14, 0.4, 10), steel);
      b.rotation.x = Math.PI / 2;
      g.add(at(b, bx, 1.05, s * (L / 2 + 0.3)));
    }
    // a bogie each end: dark frame, four wheels
    g.add(at(box(2.3, 0.3, 2.0, steel), 0, 0.55, s * 2.9));
    for (const wx of [-1.2, 1.2]) for (const dz of [-0.65, 0.65]) {
      const w = new THREE.Mesh(new THREE.CylinderGeometry(0.42, 0.42, 0.12, 12), wheelMat);
      w.rotation.z = Math.PI / 2;
      g.add(at(w, wx, 0.42, s * 2.9 + dz));
    }
  }
  // the coal inside, heaped over the rim in the middle and thinner at the ends
  g.add(at(lump(r, 1, 1.5, 1.0, 4.1, 2, 0.15), 0, FLOOR + 1.1, 0));
  g.add(at(lump(r, 1, 1.4, 0.8, 1.6, 1, 0.2), 0, FLOOR + 1.1, 2.6));
  // a few lumps on the rail bed under the doors
  for (let i = 0; i < 6; i++) g.add(at(lump(r, 0.1 + r() * 0.1, 1, 0.7, 1, 0, 0.3), (r() - 0.5) * 3.4, 0.05, (r() - 0.5) * 8));
  g.userData.length = L + 1.2;
  return g;
}
