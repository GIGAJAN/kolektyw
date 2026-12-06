// Small building helpers for the station zone (#306): walls with door gaps, sloped roofs, benches, blinking-free
// indicator lamps. All boxes; everything goes through the zone, so it is merged by bake().
import * as THREE from 'three';
import { unitBox } from './kit.js';
import { mergeStatic } from '../mergeStatic.js';
import { PERF } from '../../data/depot2.js';

/**
 * A wall as pieces, with gaps for doors. axis 'x': runs along x, thin in z (b0..b1); axis 'z': runs along z, thin in x.
 * layers: [[y0, y1, colour], ...] what you see; solid: [y0, y1] one collider per piece (none if null).
 * gaps: [[from, to], ...] along the run; a lintel closes each gap from lintelY up to the top of the layers.
 */
export function wallRun(zone, { axis, a0, a1, b0, b1, layers, solid = null, gaps = [], lintelY = 2.8 }) {
  const put = (s, e, y0, y1, color) => (axis === 'x' ? zone.box(s, e, y0, y1, b0, b1, color, false, false) : zone.box(b0, b1, y0, y1, s, e, color, false, false));
  const col = (s, e) => { if (solid) (axis === 'x' ? zone.wall(s, e, solid[0], solid[1], b0, b1) : zone.wall(b0, b1, solid[0], solid[1], s, e)); };
  const pieces = [];
  let from = a0;
  for (const [g0, g1] of [...gaps].sort((p, q) => p[0] - q[0])) { if (g0 > from) pieces.push([from, g0]); from = g1; }
  if (a1 > from) pieces.push([from, a1]);
  for (const [s, e] of pieces) { for (const [y0, y1, c] of layers) put(s, e, y0, y1, c); col(s, e); }
  const top = Math.max(...layers.map((l) => l[1]));
  for (const [g0, g1] of gaps) for (const [y0, y1, c] of layers) if (y1 > lintelY) put(g0, g1, Math.max(y0, lintelY), y1, c);
}

/** A slab tilted about the x axis (a roof slope). Runs from (z0, y0) to (z1, y1) in the zy plane, x from xa to xb, thickness t above that line. */
export function slope(zone, xa, xb, z0, y0, z1, y1, t, color) {
  const len = Math.hypot(z1 - z0, y1 - y0), ang = Math.atan2(y1 - y0, z1 - z0);
  const m = zone.box(-0.5, 0.5, -0.5, 0.5, -0.5, 0.5, color, false, true);
  m.scale.set(xb - xa, t, len);
  m.rotation.x = -ang; // a slope rising towards +z turns the box's +z end up
  // centre of the slab: the middle of the line, pushed half a thickness up the slab's normal
  m.position.set((xa + xb) / 2, (y0 + y1) / 2 + (t / 2) * Math.cos(ang), (z0 + z1) / 2 - (t / 2) * Math.sin(ang));
  return m;
}

/** A plank bench: seat and (optionally) a back, along x or z. Solid, 0.5 m high so you jump over or walk round it. */
export function bench(zone, x, z, len, axis, color, back = 1) {
  const hx = axis === 'x' ? len / 2 : 0.25, hz = axis === 'x' ? 0.25 : len / 2;
  const y = zone.benchBase ?? 0;
  zone.box(x - hx, x + hx, y + 0.42, y + 0.48, z - hz, z + hz, color, false, false);
  for (const s of [-1, 1]) { // two legs
    const cx = axis === 'x' ? x + s * (hx - 0.1) : x, cz = axis === 'x' ? z : z + s * (hz - 0.1);
    const ex = axis === 'x' ? 0.04 : 0.2, ez = axis === 'x' ? 0.2 : 0.04;
    zone.box(cx - ex, cx + ex, y, y + 0.42, cz - ez, cz + ez, 0x2b2d27, false, false);
  }
  if (back) { // back rest on the -back side (back = +1: towards +z / +x)
    if (axis === 'x') zone.box(x - hx, x + hx, y + 0.5, y + 0.95, z + back * 0.22 - 0.03, z + back * 0.22 + 0.03, color, false, false);
    else zone.box(x + back * 0.22 - 0.03, x + back * 0.22 + 0.03, y + 0.5, y + 0.95, z - hz, z + hz, color, false, false);
  }
  zone.wall(x - hx, x + hx, y, y + 0.5, z - hz, z + hz);
}

const lampMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
/** Tiny glowing indicator lamps (red, green, amber), all in ONE draw. list: [{ x, y, z, c }] c = hex. No real light. */
export function indicators(zone, list, size = 0.05) {
  if (!list.length) return;
  const im = new THREE.InstancedMesh(unitBox, lampMat, list.length);
  const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3(size, size, size), p = new THREE.Vector3(), c = new THREE.Color();
  list.forEach((o, i) => { im.setMatrixAt(i, m4.compose(p.set(o.x, o.y, o.z), q, s)); im.setColorAt(i, c.set(o.c)); });
  im.instanceMatrix.needsUpdate = true;
  im.instanceColor.needsUpdate = true;
  im.computeBoundingSphere();
  im.userData.noMerge = true;
  zone.group.add(im);
}

/** Switch a separate interior zone on only when you are within `range` m of its rectangle (the shell stays in the main zone). */
export function nearOnly(zone, range) {
  zone.update = (px, pz) => {
    const r = zone.rect;
    const dx = Math.max(r.x0 - px, 0, px - r.x1), dz = Math.max(r.z0 - pz, 0, pz - r.z1);
    zone.group.visible = Math.hypot(dx, dz) < range;
  };
  return zone;
}

/**
 * Only the given colours cast a shadow (the big walls and roofs); everything else is drawn once, not twice.
 * The baked meshes in these zones don't receive shadows anyway (only the ground does), so small casters were pure cost.
 */
export function shadowsOnly(zone, hexes) {
  zone.group.traverse((o) => { if (o.isMesh && !o.isInstancedMesh) o.castShadow = hexes.includes(o.material.color?.getHex()); });
}

/** Bake a zone into bigger cells than the 12 m default: a building zone is drawn whole when you are near, so fewer, larger meshes are cheaper. */
export function bakeBig(zone, cell) {
  mergeStatic(zone.group, [], { cell, noCastBelow: PERF.noCastBelow });
}
