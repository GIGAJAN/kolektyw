// Wagons for the new depot (#311): one wagon is three merged shapes (body, steel, wheels); every wagon
// on the map is an instance of those, so a whole train costs three draws. Wagons stand along x.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { BUILD_COLORS as C } from '../../data/depot2.js';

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
