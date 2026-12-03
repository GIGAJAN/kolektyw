// Putting decoration in the world: single posters/signs on walls, a signpost for open ground,
// and the three calls for generated buildings (rooms, facade, brick). Textures: ./textures.js.
import * as THREE from 'three';
import { makeBrickTexture } from '../../testRoom/textures.js';
import { SIGNS, ROOM_DECOR, FACADE, FACADE_LAMP } from '../../data/decor.js';
import { posterTexture, signTexture, calendarTexture, muralTexture, doorNumberTexture } from './textures.js';

function decal({ texture, aspect }, width, alphaTest = 0.35) {
  const mesh = new THREE.Mesh(
    new THREE.PlaneGeometry(width, width * aspect),
    new THREE.MeshStandardMaterial({ map: texture, roughness: 1, alphaTest })
  );
  return mesh;
}
export const makePoster = (variant, width = 0.7) => decal(posterTexture(variant), width);
export const makeSign = (id, width = 1.1) => decal(signTexture(SIGNS[id]), width, 0.2);
export const makeCalendar = (width = 0.32, date) => decal(calendarTexture(date), width);
// Redraws a calendar made by makeCalendar for another date (the textures are cached per date).
export function setCalendarDate(mesh, date) {
  mesh.material.map = calendarTexture(date).texture;
  mesh.material.needsUpdate = true;
}
export const makeMural = (width = 8.4) => decal(muralTexture(), width, 0.15);
export const makeDoorNumber = (n, width = 0.2) => decal(doorNumberTexture(n), width);

// Hangs a decal flat on a wall. (x, y, z) = its centre on the wall face; face = the direction
// the wall faces in the room: 'n' (+z), 's' (-z), 'e' (+x), 'w' (-x). A tiny tilt makes it look pinned by hand.
const FACE_ROT = { n: 0, s: Math.PI, e: Math.PI / 2, w: -Math.PI / 2 };
export function hang(parent, mesh, x, y, z, face, tilt = 0) {
  mesh.position.set(x, y, z);
  mesh.rotation.set(0, FACE_ROT[face], tilt);
  mesh.rotation.order = 'YXZ';
  parent.add(mesh);
  return mesh;
}

// A signpost on open ground (depot): two posts and a board with a poster or a sign on the front.
export function makeSignpost(content, turn = 0) {
  const g = new THREE.Group();
  const wood = new THREE.MeshStandardMaterial({ color: 0x5a4632, roughness: 1 });
  const wide = content.poster !== undefined ? 1.1 : 1.3;
  const board = new THREE.Mesh(new THREE.BoxGeometry(wide, 1.4, 0.06), wood);
  board.position.y = 1.9;
  g.add(board);
  for (const x of [-wide * 0.4, wide * 0.4]) {
    const post = new THREE.Mesh(new THREE.BoxGeometry(0.1, 2.7, 0.1), wood);
    post.position.set(x, 1.35, -0.06);
    g.add(post);
  }
  const m = content.poster !== undefined ? makePoster(content.poster, 0.8) : makeSign(content.sign, 1.15);
  hang(g, m, 0, 1.9, 0.04, 'n');
  g.rotation.y = turn;
  return g;
}

// ---- Generated buildings (src/raid/generator/assemble.js) ----

// Brick for the outside walls: bricks keep their size on every wall piece (UVs are scaled in metres).
let facadeMat = null;
export function facadeBrick() {
  facadeMat ??= new THREE.MeshStandardMaterial({
    map: makeBrickTexture({ colors: ['#8a4a35', '#7c4231', '#94523b', '#6f3d2e', '#85503a'], mortar: '#5f5d56', grime: 70, seed: 38 }),
    roughness: 0.95,
  });
  return facadeMat;
}
// Scales a box's texture coordinates to metres, one brick tile = 1.0 x 0.6 m.
export function tileBoxUV(geometry) {
  const { width: w, height: h, depth: d } = geometry.parameters;
  const dims = [[d, h], [d, h], [w, d], [w, d], [w, h], [w, h]]; // px, nx, py, ny, pz, nz
  const uv = geometry.attributes.uv;
  for (let i = 0; i < uv.count; i++) {
    const [a, b] = dims[Math.floor(i / 4)];
    uv.setXY(i, uv.getX(i) * a, uv.getY(i) * b / 0.6);
  }
}

// Posters and signs on the inside walls of rooms. rect(room) gives the room's wall lines;
// blocked = footprints of props; T = wall thickness.
export function decorateRooms({ group, rng, rooms, rect, blocked, T }) {
  const used = [];
  const free = (room, cx, cz, half) => !room.doors.some((d) => Math.hypot(d.x - cx, d.z - cz) < half + 1.0)
    && !used.some((u) => Math.hypot(u.x - cx, u.z - cz) < half + u.half + 0.3)
    && !blocked.some((b) => cx + half > b.x0 && cx - half < b.x1 && cz + half > b.z0 && cz - half < b.z1);
  for (const room of rooms) {
    const cfg = ROOM_DECOR[room.tpl];
    if (!cfg) continue;
    const r = rect(room);
    for (const kind of ['poster', 'sign']) {
      if (!rng.chance(cfg[kind]) || (kind === 'sign' && !cfg.signs.length)) continue;
      const make = kind === 'poster' ? () => makePoster(rng.int(0, 15)) : () => makeSign(rng.pick(cfg.signs), 1.1);
      const mesh = make(), half = mesh.geometry.parameters.width / 2;
      const y = kind === 'poster' ? 1.5 : 1.9 + rng.range(-0.1, 0.1);
      for (let attempt = 0; attempt < 8; attempt++) {
        const side = rng.int(0, 3), o = T / 2 + 0.012;
        const alongX = side < 2;
        const lo = (alongX ? r.x0 : r.z0) + 0.4 + half, hi = (alongX ? r.x1 : r.z1) - 0.4 - half;
        if (hi < lo) continue;
        const t = rng.range(lo, hi);
        const [x, z, face] = alongX ? (side === 0 ? [t, r.z0 + o, 'n'] : [t, r.z1 - o, 's']) : (side === 2 ? [r.x0 + o, t, 'e'] : [r.x1 - o, t, 'w']);
        if (!free(room, x, z, half)) continue;
        hang(group, mesh, x, y, z, face, rng.range(-0.05, 0.05));
        used.push({ x, z, half });
        break;
      }
    }
  }
}

// The face of a generated building seen from the yard: a sign over the door, a lamp beside it,
// and a low gable roof over every room (type's "roof" in FACADE; 'flat' = none).
export function decorateFacade({ group, rooms, rect, doorX, H, T, type }) {
  const cfg = FACADE[type];
  if (!cfg) return;
  const o = T / 2 + 0.015;
  hang(group, makeSign(cfg.sign, 1.3), doorX, 2.6, o, 'n');
  const lamp = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.14, 0.18), new THREE.MeshBasicMaterial({ color: 0xffe3a8 }));
  lamp.position.set(doorX + 1.05, 2.55, o + 0.09);
  const light = new THREE.PointLight(FACADE_LAMP.colour, FACADE_LAMP.intensity, FACADE_LAMP.distance, 1.6);
  light.position.set(doorX + 1.05, 2.3, o + 0.6);
  group.add(lamp, light);
  if (cfg.roof !== 'gable') return;

  const sheet = new THREE.MeshStandardMaterial({ color: 0x5a3a26, roughness: 1 });
  const gable = new THREE.MeshStandardMaterial({ color: 0x8f8d84, roughness: 1, side: THREE.DoubleSide });
  const slope = 0.2, a = Math.atan(slope), eave = H + 0.12, over = 0.3;
  for (const room of rooms) {
    const r = rect(room), w = r.x1 - r.x0, d = r.z1 - r.z0, alongX = w >= d;
    const run = (alongX ? d : w) / 2 + over, len = (alongX ? w : d) + over * 2;
    const rise = run * slope, cx = (r.x0 + r.x1) / 2, cz = (r.z0 + r.z1) / 2;
    for (const s of [-1, 1]) { // the two slopes
      const slab = new THREE.Mesh(new THREE.BoxGeometry(alongX ? len : run / Math.cos(a), 0.1, alongX ? run / Math.cos(a) : len), sheet);
      const off = (run / 2) * s;
      slab.position.set(alongX ? cx : cx + off, eave + rise / 2, alongX ? cz + off : cz);
      if (alongX) slab.rotation.x = a * s; else slab.rotation.z = -a * s; // both slopes rise toward the ridge
      group.add(slab);
    }
    const tri = new THREE.Shape([new THREE.Vector2(-run + over, 0), new THREE.Vector2(run - over, 0), new THREE.Vector2(0, rise - over * slope)]);
    for (const s of [-1, 1]) { // the triangle closing each end
      const end = new THREE.Mesh(new THREE.ShapeGeometry(tri), gable);
      end.position.set(alongX ? cx + s * (w / 2) : cx, eave, alongX ? cz : cz + s * (d / 2));
      if (alongX) end.rotation.y = Math.PI / 2;
      group.add(end);
    }
  }
}
