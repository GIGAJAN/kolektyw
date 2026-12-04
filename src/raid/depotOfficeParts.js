// Shared bits of the depot's administration office (depotOffice.js and friends): the palette,
// tiny mesh helpers, a grey-brick texture, and the wall builder that cuts holes (doors and
// windows) out of a wall and puts the green-and-cream painted skin on its inside.
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';

// Moodboard colours only (docs/MOODBOARD.md): the guards' hut brick, lamperia green, whitewash,
// worn sofa, plank wood, steel, the exchange's dark floors, the bathroom tile grey-green.
export const COL = {
  brick: 0x85837b, mortar: 0x5f5d56, concrete: 0x8f8d84, concreteDark: 0x7a7870,
  tar: 0x2a2926, tarSeam: 0x1e1d1b,
  green: 0x4f6b4c, greenLine: 0x2f4a2e, cream: 0xb5b1a0, tile: 0x7f8a82,
  plank: 0x5a4632, plankDark: 0x41352a, plankMid: 0x4a3f2e,
  steel: 0x2b2d27, guardGreen: 0x4a4f3f, rust: 0x5a3a26, glass: 0x3a4448, alu: 0xa7adaf,
  floorDark: 0x3a3d36, sofa: 0x5b3a30, sofaWorn: 0x4a2f27, paper: 0xcdb98a, ink: 0x26221b, yellow: 0xb39a4a,
  brickRed: 0x94543c, relay: 0x5e6660, cloth: 0x41463a,
};

const mats = new Map();
// One flat-shaded Lambert material per colour (so mergeStatic bakes them together).
export function mat(color, extra) {
  const key = extra ? null : color;
  if (key !== null && mats.has(key)) return mats.get(key);
  const m = new THREE.MeshLambertMaterial({ color, flatShading: true, ...extra });
  if (key !== null) mats.set(key, m);
  return m;
}

/** A box from its min/max corners. */
export function slab(parent, m, x0, x1, y0, y1, z0, z1) {
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0), typeof m === 'number' ? mat(m) : m);
  mesh.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
  parent.add(mesh);
  return mesh;
}

/** A box from its centre and size. */
export function put(parent, m, w, h, d, x, y, z) {
  return slab(parent, m, x - w / 2, x + w / 2, y - h / 2, y + h / 2, z - d / 2, z + d / 2);
}

export function cylinder(parent, color, rt, rb, h, x, y, z, seg = 8) {
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(rt, rb, h, seg), mat(color));
  mesh.position.set(x, y, z);
  parent.add(mesh);
  return mesh;
}

export function canvasTex(w, h, draw, { repeat = false } = {}) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c);
  t.magFilter = THREE.NearestFilter;   // crisp, low-poly
  t.colorSpace = THREE.SRGBColorSpace;
  if (repeat) t.wrapS = t.wrapT = THREE.RepeatWrapping;
  return t;
}

// Grey silicate brick (the same as the guards' hut), 0.5 x 0.3 m per tile.
export const BRICK_TILE = { u: 0.5, v: 0.3 };
let brickMat = null;
export function brickMaterial() {
  if (!brickMat) {
    const brickTex = canvasTex(64, 32, (g) => {
      g.fillStyle = '#5f5d56'; g.fillRect(0, 0, 64, 32);
      const shades = ['#85837b', '#7f7d75', '#8b8981', '#7a786f'];
      for (let row = 0; row < 4; row++) {
        const off = row % 2 ? 16 : 0;
        for (let i = -1; i < 3; i++) { g.fillStyle = shades[(row * 3 + i + 4) % shades.length]; g.fillRect(off + i * 32 + 1, row * 8 + 1, 30, 6); }
      }
    }, { repeat: true });
    brickMat = mat(0xffffff, { map: brickTex });
  }
  return brickMat;
}

// Floor boards (boards run along z), 1 x 1 m per tile.
export const BOARD_TILE = { u: 1, v: 1 };
let boardMat = null;
export function boardMaterial() {
  if (!boardMat) {
    const boardTex = canvasTex(32, 32, (g) => {
      g.fillStyle = '#41352a'; g.fillRect(0, 0, 32, 32);
      for (let i = 0; i < 4; i++) { g.fillStyle = ['#5a4632', '#4f3d2b', '#5a4632', '#54422f'][i]; g.fillRect(i * 8 + 1, 0, 6, 32); }
      g.fillStyle = '#332c24';
      for (const [x, y] of [[4, 9], [12, 22], [20, 5], [28, 16]]) g.fillRect(x, y, 1, 3);   // knots and nails
    }, { repeat: true });
    boardMat = mat(0xffffff, { map: boardTex });
  }
  return boardMat;
}

// A box whose brick texture tiles by the metre (and carries on across neighbouring pieces).
export function tiledBox(x0, x1, y0, y1, z0, z1, tile = BRICK_TILE) {
  const w = x1 - x0, h = y1 - y0, d = z1 - z0;
  const g = new THREE.BoxGeometry(w, h, d);
  const uv = g.attributes.uv;
  // BoxGeometry faces: +x, -x, +y, -y, +z, -z; four vertices each
  const faces = [[d, h, z0, y0], [d, h, z0, y0], [w, d, x0, z0], [w, d, x0, z0], [w, h, x0, y0], [w, h, x0, y0]];
  for (let f = 0; f < 6; f++) {
    const [fu, fv, ou, ov] = faces[f];
    for (let i = 0; i < 4; i++) {
      const k = f * 4 + i;
      uv.setXY(k, uv.getX(k) * fu / tile.u + ou / tile.u, uv.getY(k) * fv / tile.v + ov / tile.v);
    }
  }
  return g;
}

/**
 * Cut holes out of a rectangle (along a, up y): returns the rectangles that are left.
 * holes: [{a0, a1, y0, y1}].
 */
export function cutRect(a0, a1, y0, y1, holes) {
  const xs = new Set([a0, a1]);
  for (const h of holes) for (const a of [h.a0, h.a1]) if (a > a0 && a < a1) xs.add(a);
  const cuts = [...xs].sort((p, q) => p - q);
  const out = [];
  for (let i = 0; i + 1 < cuts.length; i++) {
    const p = cuts[i], q = cuts[i + 1];
    if (q - p < 1e-4) continue;
    const covering = holes.filter((h) => h.a0 <= p + 1e-6 && h.a1 >= q - 1e-6).sort((m, n) => m.y0 - n.y0);
    let cursor = y0;
    for (const h of covering) {
      if (h.y0 > cursor) out.push({ a0: p, a1: q, y0: cursor, y1: Math.min(h.y0, y1) });
      cursor = Math.max(cursor, h.y1);
    }
    if (cursor < y1) out.push({ a0: p, a1: q, y0: cursor, y1 });
  }
  return out.filter((r) => r.y1 - r.y0 > 1e-4);
}

const SKIN = 0.025;
// Painted inside faces: 'inst' = green lamperia, a dark line, dirty whitewash above;
// 'tile' = grey-green tile half-height (toilet).
const STYLES = {
  inst: { low: COL.green, lowH: O.LAMPERIA, line: COL.greenLine },
  tile: { low: COL.tile, lowH: 1.5, line: COL.mortar },
};

/**
 * One wall.
 * axis 'x': runs along x at z = c; axis 'z': runs along z at x = c. a0..a1 is its span, t its thickness.
 * core: { y0, y1, ext } the bricks (ext: grey brick texture, else plain). holes: every opening
 * ({a0,a1,y0,y1,door}); the ones with door:true are also gaps in the solid boxes you bump into.
 * skins: { neg: [...], pos: [...] } painted faces; each an array of { a0, a1, style, y0, y1 }.
 * (neg is the side with lower coordinates on the other axis.)
 * collide: [y0, y1] for the bump boxes (default the core's).
 */
export function buildWall(ctx, { axis, c, a0, a1, t, core, holes = [], skins = {}, collide }) {
  const at = (r, lo, hi) => (axis === 'x' ? [r.a0, r.a1, lo, hi] : [lo, hi, r.a0, r.a1]);   // x0,x1 and z0,z1 for a rectangle across the wall
  const box = (r, n0, n1, y0 = r.y0, y1 = r.y1) => {
    const [x0, x1, z0, z1] = at(r, n0, n1);
    return [x0, x1, y0, y1, z0, z1];
  };
  // the bricks
  for (const r of cutRect(a0, a1, core.y0, core.y1, holes)) {
    const [x0, x1, y0, y1, z0, z1] = box(r, c - t / 2, c + t / 2);
    const mesh = new THREE.Mesh(core.ext ? tiledBox(x0, x1, y0, y1, z0, z1) : new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0), core.ext ? brickMaterial() : mat(COL.brick));
    mesh.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    ctx.group.add(mesh);
  }
  // what you bump into: the wall less its doorways
  const [cy0, cy1] = collide ?? [core.y0, core.y1];
  for (const r of cutRect(a0, a1, cy0, cy1, holes.filter((h) => h.door))) {
    const [x0, x1, y0, y1, z0, z1] = box(r, c - t / 2, c + t / 2);
    ctx.solid(x0, x1, y0, y1, z0, z1);
  }
  // the painted skins
  for (const [side, list] of Object.entries(skins)) {
    const n0 = side === 'neg' ? c - t / 2 - SKIN : c + t / 2;
    for (const s of list ?? []) {
      const st = STYLES[s.style];
      const layers = [[s.y0, s.y0 + st.lowH, st.low], [s.y0 + st.lowH, s.y0 + st.lowH + 0.06, st.line], [s.y0 + st.lowH + 0.06, s.y1, COL.cream]];
      for (const [ly0, ly1, color] of layers) {
        for (const r of cutRect(s.a0, s.a1, ly0, ly1, holes)) {
          const [x0, x1, y0, y1, z0, z1] = box(r, n0, n0 + SKIN);
          slab(ctx.group, color, x0, x1, y0, y1, z0, z1);
        }
      }
    }
  }
}
