// Depot 6 yard props (#376): ground patches, dock, bund wall, tanks, chimneys, shelter, containers, transformer.
import * as THREE from 'three';
import { mat } from '../depot2/kit.js';
import { wall } from '../depot2/worksKit.js';
import * as S from '../../data/depot6/shells.js';
import { TANKS, CHIMNEYS } from '../../data/depot6/buildings.js';

/** A cylinder standing (axis 'y') or lying along x, with a square collider. */
function cylinder(zone, cx, cy, cz, r, len, axis, color) {
  const g = new THREE.CylinderGeometry(r, r, len, 12);
  if (axis === 'x') g.rotateZ(Math.PI / 2);
  const m = new THREE.Mesh(g, mat(color));
  m.position.set(cx, cy, cz);
  m.castShadow = true;
  zone.group.add(m);
  const hx = axis === 'x' ? len / 2 : r, hy = axis === 'x' ? r : len / 2;
  zone.wall(cx - hx, cx + hx, cy - hy, cy + hy, cz - r, cz + r);
}

/** Flat patch on the ground, no collider. */
export function patch(zone, rect, color) {
  zone.box(rect.x0, rect.x1, 0, S.PATCH_H, rect.z0, rect.z1, S.COLOR[color], false, false);
}

/** Props by item id. zone = the item's zone. */
export function propFor(zone, it) {
  const r = it.rect, C = S.COLOR;
  switch (it.id) {
    case 'rampa': zone.box(r.x0, r.x1, 0, S.DOCK_H, r.z0, r.z1, C.concrete, true); break;
    case 'bund': {   // concrete wall round the rect, a 1.5 m gap in the middle of the south side
      const { h, t, gap } = S.BUND, m = (r.x0 + r.x1) / 2;
      wall(zone, 'x', r.x0, r.x1, r.z0, r.z0 + t, h, C.concrete, [{ a: m - gap / 2, b: m + gap / 2, top: h }]);
      wall(zone, 'x', r.x0, r.x1, r.z1 - t, r.z1, h, C.concrete);
      wall(zone, 'z', r.z0 + t, r.z1 - t, r.x0, r.x0 + t, h, C.concrete);
      wall(zone, 'z', r.z0 + t, r.z1 - t, r.x1 - t, r.x1, h, C.concrete);
      break;
    }
    case 'tankH': cylinder(zone, (r.x0 + r.x1) / 2, S.TANK_H_R, (r.z0 + r.z1) / 2, S.TANK_H_R, r.x1 - r.x0, 'x', C.rust); break;
    case 'wiata': {   // a roof on six posts, no walls; posts keep clear of the wheelset track at x -77
      const { y, t, post, rows, inset } = S.WIATA, xs = [r.x0 + inset, r.x1 - inset];
      zone.box(r.x0, r.x1, y, y + t, r.z0, r.z1, C.tar, false);
      for (let i = 0; i < rows; i++) {
        const z = r.z0 + inset + i * (r.z1 - r.z0 - 2 * inset) / (rows - 1);
        for (const x of xs) zone.box(x - post / 2, x + post / 2, 0, y, z - post / 2, z + post / 2, C.steel, true);
      }
      break;
    }
    case 'kontenery': {   // two rust containers side by side
      const m = (r.x0 + r.x1) / 2;
      zone.box(r.x0, m - 0.15, 0, S.CONTAINER_H, r.z0, r.z1, C.rust, true);
      zone.box(m + 0.15, r.x1, 0, S.CONTAINER_H, r.z0, r.z1, C.rust, true);
      break;
    }
    case 'dystr': zone.box(r.x0, r.x1, 0, S.DYSTR_H, r.z0, r.z1, C.steel, true); break;
    case 'trafo': {   // a transformer box inside a fence with a 1.2 m gap in the east side
      const { box, fenceH, fenceT, inset, gate } = S.TRAFO, mz = (r.z0 + r.z1) / 2;
      zone.box(r.x0 + inset, r.x1 - inset, 0, box, r.z0 + inset, r.z1 - inset, C.steel, true);
      wall(zone, 'x', r.x0, r.x1, r.z0, r.z0 + fenceT, fenceH, C.fence);
      wall(zone, 'x', r.x0, r.x1, r.z1 - fenceT, r.z1, fenceH, C.fence);
      wall(zone, 'z', r.z0 + fenceT, r.z1 - fenceT, r.x0, r.x0 + fenceT, fenceH, C.fence);
      wall(zone, 'z', r.z0 + fenceT, r.z1 - fenceT, r.x1 - fenceT, r.x1, fenceH, C.fence, [{ a: mz - gate / 2, b: mz + gate / 2, top: fenceH }]);
      break;
    }
    default: break;   // wegiel is a patch (handled by the caller)
  }
}

/** The three vertical tanks in the bund. */
export function tanks(zone) {
  for (const [x, z, r] of TANKS) cylinder(zone, x, S.TANK_V_H / 2, z, r, S.TANK_V_H, 'y', S.COLOR.rust);
}
/** One brick chimney (0 = boiler house, 1 = foundry cupola). */
export function chimney(zone, i) {
  const [x, z, r] = CHIMNEYS[i], h = S.CHIMNEY_H[i];
  cylinder(zone, x, h / 2, z, r, h, 'y', S.COLOR.brickDark);
}
