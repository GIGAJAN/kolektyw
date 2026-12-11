// Depot 6 roofs (#376): flat slab, gable (ridge along the longer side) and sawtooth (one mesh per hall).
import * as THREE from 'three';
import { mat } from '../depot2/kit.js';
import { lookup } from './walls6.js';
import * as S from '../../data/depot6/shells.js';

/** A triangle/sawtooth profile pts [[u, y]...] pushed along x (profile in the z-y plane) or along z (profile in x-y). */
function extrude(pts, axis, a0, a1) {
  const g = new THREE.ExtrudeGeometry(new THREE.Shape(pts.map(([u, y]) => new THREE.Vector2(u, y))), { depth: a1 - a0, bevelEnabled: false });
  if (axis === 'x') { g.rotateY(-Math.PI / 2); g.translate(a1, 0, 0); }   // local z -> world -x, profile x -> world z
  else g.translate(0, 0, a0);
  return g;
}

function add(zone, geo, color, noMerge = false) {
  const m = new THREE.Mesh(geo, mat(color));
  m.castShadow = true;
  if (noMerge) m.userData.noMerge = true;
  zone.group.add(m);
  return m;
}

/** Teeth ridges run along x, the glazed vertical face looks to +z (north). One mesh for the whole roof. */
function saw(zone, r, color) {
  const { pitch, rise, glassT } = S.SAW, len = r.z1 - r.z0, n = Math.max(1, Math.round(len / pitch)), p = len / n, t = S.ROOF_FLAT_T;
  const pts = [[r.z0, r.h + t]];
  for (let i = 1; i <= n; i++) {
    const z = r.z0 + i * p;
    pts.push([z, r.h + rise]);
    pts.push(i < n ? [z, r.h + t] : [z, r.h]);
  }
  pts.push([r.z0, r.h]);
  add(zone, extrude(pts, 'x', r.x0, r.x1), color, true);
  const wt = r.T;
  for (let i = 1; i <= n; i++) {   // glass strip on each vertical face
    const z = r.z0 + i * p;
    zone.box(r.x0 + wt, r.x1 - wt, r.h + t, r.h + rise, z, z + glassT, S.COLOR.glass, false, false);
  }
}

function gable(zone, r, color) {
  const w = r.x1 - r.x0, d = r.z1 - r.z0, y = r.h, up = y + S.GABLE_RISE;
  if (d >= w) add(zone, extrude([[r.x0, y], [r.x1, y], [(r.x0 + r.x1) / 2, up]], 'z', r.z0, r.z1), color);
  else add(zone, extrude([[r.z0, y], [r.z1, y], [(r.z0 + r.z1) / 2, up]], 'x', r.x0, r.x1), color);
}

/** One roof per rectangle, by the item's kind in data (default flat 0.25 m slab). */
export function roofFor(zone, r) {
  const kind = lookup(S.ROOF, r.id) ?? (r.item.roof === 'saw' ? 'saw' : 'flat');
  const color = S.COLOR[lookup(S.ROOF_COLOR, r.id) ?? 'tar'];
  if (kind === 'saw') saw(zone, r, color);
  else if (kind === 'gable') gable(zone, r, color);
  else zone.box(r.x0, r.x1, r.h, r.h + S.ROOF_FLAT_T, r.z0, r.z1, color, false);
}
