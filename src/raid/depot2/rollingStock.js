// Wagons for the new depot (#311): one wagon is three merged shapes (body, steel, wheels); every wagon
// on the map is an instance of those, so a whole train costs three draws. Wagons stand along x.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { BUILD_COLORS as C } from '../../data/depot2.js';
import { mat } from './kit.js';

const LENGTH = 10, WIDTH = 2.8, FLOOR = 0.85;

function boxGeo(cx, cy, cz, sx, sy, sz) {
  const g = new THREE.BoxGeometry(sx, sy, sz);
  g.translate(cx, cy, cz);
  return g;
}
function wheelGeo(cx, cz) {
  const g = new THREE.CylinderGeometry(0.42, 0.42, 0.12, 10);
  g.rotateX(Math.PI / 2); // axle across the track
  g.translate(cx, 0.42, cz);
  return g;
}

/** kind: 'box' (covered, oxide red), 'rusty' (graveyard), 'coal' (open, heaped). Returns [{ geo, color }]. */
export function wagonParts(kind) {
  const open = kind === 'coal';
  const body = [], steel = [], wheels = [];
  if (open) {
    const L = 8.4;
    body.push(boxGeo(0, 1.65, 0, L, 1.3, WIDTH));
    steel.push(boxGeo(0, FLOOR + 0.06, 0, L + 0.4, 0.22, WIDTH + 0.06));
  } else {
    body.push(boxGeo(0, (FLOOR + 3.5) / 2, 0, LENGTH, 3.5 - FLOOR - 0.2, WIDTH));
    steel.push(boxGeo(0, 3.46, 0, LENGTH + 0.1, 0.12, WIDTH + 0.1), boxGeo(0, FLOOR + 0.06, 0, LENGTH + 0.2, 0.22, WIDTH + 0.06));
  }
  const half = open ? 4.2 : LENGTH / 2;
  for (const e of [-1, 1]) {
    for (const s of [-0.9, 0.9]) steel.push(boxGeo(e * (half + 0.25), 1.05, s, 0.4, 0.28, 0.28)); // buffers
    steel.push(boxGeo(e * 3.6, 0.55, 0, 2.2, 0.35, 2.4)); // bogie frame
    for (const dz of [-1.2, 1.2]) for (const dx of [-0.65, 0.65]) wheels.push(wheelGeo(e * 3.6 + dx, dz));
  }
  const parts = [{ geo: mergeGeometries(body), color: kind === 'rusty' ? C.rust : open ? C.rust : C.wagon },
    { geo: mergeGeometries(steel), color: C.steel }, { geo: mergeGeometries(wheels), color: C.coal }];
  if (open) parts.push({ geo: boxGeo(0, 2.38, 0, 7.8, 0.3, 2.5), color: C.coal }); // the heap
  return parts;
}

/**
 * items: [{ kind, x, z }] on straight tracks along x. Adds instances to the zone and a collider for each
 * wagon (from the floor gap up, so you can crawl under like in the old depot).
 */
export function placeWagons(zone, items) {
  const byKind = new Map();
  for (const it of items) {
    if (!byKind.has(it.kind)) byKind.set(it.kind, []);
    byKind.get(it.kind).push(it);
    const half = it.kind === 'coal' ? 4.4 : 5.1;
    zone.wall(it.x - half, it.x + half, FLOOR, it.kind === 'coal' ? 2.5 : 3.5, it.z - 1.4, it.z + 1.4);
  }
  for (const [kind, list] of byKind) {
    for (const part of wagonParts(kind)) zone.instances(part.geo, part.color, list.map((it) => ({ x: it.x, y: 0, z: it.z })), true);
  }
}

// ---- Aged wagons for the rolling-stock graveyard (#313). The kinds above are left alone. ----
const DARK = 0x3e3022;   // old, soot-dark rust (the stash's dark brown in the palette)
const PLANK = 0x5a4632;  // weathered planks
const GAUGE_HALF = 0.76;

function cylAlongX(r, len, cx, cy, cz, seg = 10) {
  const g = new THREE.CylinderGeometry(r, r, len, seg);
  g.rotateZ(Math.PI / 2);
  g.translate(cx, cy, cz);
  return g;
}
// Wheels sit on the rails (gauge 1.52), axle across the track.
function agedBogies(steel, wheels, withBogies) {
  if (!withBogies) return;
  for (const e of [-1, 1]) {
    steel.push(boxGeo(e * 3.6, 0.55, 0, 2.2, 0.3, 1.9));
    for (const dx of [-0.65, 0.65]) for (const s of [-1, 1]) {
      const g = new THREE.CylinderGeometry(0.42, 0.42, 0.12, 10);
      g.rotateX(Math.PI / 2); g.translate(e * 3.6 + dx, 0.42, s * GAUGE_HALF);
      wheels.push(g);
    }
  }
}
function agedBuffers(steel, half) {
  for (const e of [-1, 1]) for (const s of [-0.9, 0.9]) steel.push(boxGeo(e * (half + 0.25), 1.05, s, 0.4, 0.28, 0.28));
}

// A covered wagon with a door gone (a dark hole), a torn roof patch and a plank hanging off the side.
function oldBoxParts(red, bogies) {
  const body = [boxGeo(0, (FLOOR + 3.5) / 2, 0, LENGTH, 3.5 - FLOOR - 0.2, WIDTH)];
  const steel = [boxGeo(0, 3.46, 0, LENGTH + 0.1, 0.12, WIDTH + 0.1), boxGeo(0, FLOOR + 0.06, 0, LENGTH + 0.2, 0.22, WIDTH + 0.06)];
  const dark = [boxGeo(0.6, 2.0, 1.43, 3.2, 2.0, 0.06), boxGeo(-1.4, 2.2, -1.43, 1.4, 1.5, 0.06), boxGeo(2.2, 3.54, 0.3, 2.4, 0.04, 1.4)];
  const wheels = [];
  agedBuffers(steel, LENGTH / 2); agedBogies(steel, wheels, bogies);
  const door = new THREE.BoxGeometry(1.7, 2.0, 0.1); // the door, hanging by one corner
  door.rotateZ(0.12); door.translate(-1.9, 1.95, 1.47);
  body.push(door);
  return [{ geo: mergeGeometries(body), color: red ? C.wagon : C.rust }, { geo: mergeGeometries(steel), color: bogies ? C.steel : DARK },
    { geo: mergeGeometries(dark.concat(wheels)), color: C.coal }];
}
// An open wagon: low sides with a missing board, a dented end, rubbish inside.
function openParts() {
  const L = 8.6, body = [], steel = [boxGeo(0, FLOOR + 0.06, 0, L + 0.4, 0.22, WIDTH + 0.06)], wheels = [];
  body.push(boxGeo(-L / 2 + 0.05, 1.5, 0, 0.1, 1.3, WIDTH), boxGeo(L / 2 - 0.05, 1.5, 0, 0.1, 1.0, WIDTH));
  body.push(boxGeo(0, 1.3, -WIDTH / 2 + 0.05, L, 0.9, 0.1), boxGeo(-2.9, 2.0, -WIDTH / 2 + 0.05, 2.6, 0.5, 0.1), boxGeo(2.9, 2.0, -WIDTH / 2 + 0.05, 2.6, 0.5, 0.1));
  body.push(boxGeo(0, 1.3, WIDTH / 2 - 0.05, L, 0.9, 0.1), boxGeo(-2.0, 2.0, WIDTH / 2 - 0.05, 4.4, 0.5, 0.1), boxGeo(3.4, 2.0, WIDTH / 2 - 0.05, 1.4, 0.5, 0.1));
  agedBuffers(steel, L / 2); agedBogies(steel, wheels, true);
  const junk = [boxGeo(-1.5, 1.2, 0.2, 3.2, 0.5, 1.6), boxGeo(2.2, 1.1, -0.3, 2.0, 0.3, 1.4)];
  return [{ geo: mergeGeometries(body), color: C.rust }, { geo: mergeGeometries(steel), color: C.steel },
    { geo: mergeGeometries(wheels), color: C.coal }, { geo: mergeGeometries(junk), color: DARK }];
}
// A flat wagon: plank deck, stakes, a load of old rails under a rotten sheet.
function flatParts() {
  const steel = [boxGeo(0, FLOOR + 0.06, 0, LENGTH + 0.2, 0.22, WIDTH + 0.06)], wheels = [];
  for (const x of [-4.6, -2.3, 0, 2.3, 4.6]) for (const s of [-1, 1]) steel.push(boxGeo(x, 1.6, s * 1.35, 0.12, 1.1, 0.12)); // stakes
  agedBuffers(steel, LENGTH / 2); agedBogies(steel, wheels, true);
  const load = [boxGeo(-0.6, 1.5, -0.4, 6.8, 1.1, 1.2), boxGeo(1.4, 1.95, 0.5, 5.0, 0.8, 1.0)];
  return [{ geo: boxGeo(0, 0.98, 0, LENGTH, 0.12, WIDTH - 0.1), color: PLANK }, { geo: mergeGeometries(steel), color: C.steel },
    { geo: mergeGeometries(wheels), color: C.coal }, { geo: mergeGeometries(load), color: C.rust }];
}
// A tank wagon: a lying drum on a frame, bands, a dome, a ladder.
function tankParts() {
  const drum = cylAlongX(1.3, 8.4, 0, FLOOR + 1.5, 0, 10);
  const steel = [boxGeo(0, FLOOR + 0.06, 0, LENGTH + 0.2, 0.22, WIDTH + 0.06), cylAlongX(0.45, 1.2, 0.5, FLOOR + 2.95, 0, 8)], wheels = [];
  for (const x of [-3, 0, 3]) steel.push(cylAlongX(1.34, 0.14, x, FLOOR + 1.5, 0, 10));
  steel.push(boxGeo(-1.5, FLOOR + 1.5, 1.38, 0.1, 2.4, 0.5)); // ladder
  agedBuffers(steel, LENGTH / 2); agedBogies(steel, wheels, true);
  return [{ geo: drum, color: C.rust }, { geo: mergeGeometries(steel), color: C.steel }, { geo: mergeGeometries(wheels), color: C.coal }];
}

// half: half length of the collider; top: its height; the collider starts at the floor (crawl under) unless the item has ground: true.
const AGED = {
  oldBox: { parts: () => oldBoxParts(false, true), half: 5.1, top: 3.55 },
  oldBoxRed: { parts: () => oldBoxParts(true, true), half: 5.1, top: 3.55 },
  open: { parts: openParts, half: 4.4, top: 2.2 },
  flat: { parts: flatParts, half: 5.1, top: 2.4 },
  tank: { parts: tankParts, half: 5.1, top: 3.7 },
  bare: { parts: () => oldBoxParts(false, false), half: 5.1, top: 3.55 }, // no bogies: it lies on the sleepers
};

/**
 * Aged wagons: items { kind, x, z, ry?, roll?, y?, ground? }. One InstancedMesh per kind and part;
 * a turned wagon gets a row of small colliders along its length (it is not axis aligned).
 */
export function placeAgedWagons(zone, items) {
  const byKind = new Map();
  const qy = new THREE.Quaternion(), qx = new THREE.Quaternion(), m4 = new THREE.Matrix4(), one = new THREE.Vector3(1, 1, 1);
  for (const it of items) {
    const def = AGED[it.kind];
    if (!byKind.has(it.kind)) byKind.set(it.kind, []);
    byKind.get(it.kind).push(it);
    const y0 = it.ground ? 0 : FLOOR, ry = it.ry ?? 0, c = Math.abs(Math.cos(ry)), s = Math.abs(Math.sin(ry));
    const pad = 0.12 + Math.abs(it.roll ?? 0) * 2;
    if (s < 0.05) { // straight (or turned half a turn): one box
      zone.wall(it.x - def.half, it.x + def.half, y0, def.top, it.z - 1.4 - pad, it.z + 1.4 + pad);
    } else {
      const n = 6, seg = def.half * 2 / n;
      for (let i = 0; i < n; i++) {
        const t = -def.half + seg * (i + 0.5), cx = it.x + t * Math.cos(ry), cz = it.z - t * Math.sin(ry);
        const hx = seg / 2 * c + (1.4 + pad) * s, hz = seg / 2 * s + (1.4 + pad) * c;
        zone.wall(cx - hx, cx + hx, y0, def.top, cz - hz, cz + hz);
      }
    }
  }
  for (const [kind, list] of byKind) {
    for (const part of AGED[kind].parts()) {
      const im = new THREE.InstancedMesh(part.geo, mat(part.color), list.length);
      list.forEach((it, i) => {
        qy.setFromAxisAngle(new THREE.Vector3(0, 1, 0), it.ry ?? 0);
        qx.setFromAxisAngle(new THREE.Vector3(1, 0, 0), it.roll ?? 0);
        m4.compose(new THREE.Vector3(it.x, it.y ?? 0, it.z), qy.clone().multiply(qx), one);
        im.setMatrixAt(i, m4);
      });
      im.instanceMatrix.needsUpdate = true;
      im.computeBoundingSphere();
      im.castShadow = true;
      im.userData.noMerge = true;
      zone.group.add(im);
    }
  }
}
