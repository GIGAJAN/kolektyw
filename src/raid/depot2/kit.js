// Small helpers shared by the new depot's zone files (#311): one material per colour, boxes with
// optional collision, zones that switch off by distance, and instanced copies.
import * as THREE from 'three';
import { mergeStatic } from '../mergeStatic.js';
import { PERF } from '../../data/depot2.js';

const mats = new Map();
/** One material per colour for the whole map (fewer shader switches). */
export function mat(hex) {
  if (!mats.has(hex)) mats.set(hex, new THREE.MeshLambertMaterial({ color: hex, flatShading: true }));
  return mats.get(hex);
}
const UNIT = new THREE.BoxGeometry(1, 1, 1);
export const unitBox = UNIT;

/** A build context for one zone: boxes go into its group; solid ones also into the colliders list. */
export function createZone(name, rect, colliders) {
  const group = new THREE.Group();
  group.name = name;
  const zone = {
    name, group, rect, colliders,
    /** box by extents; solid: blocks the player (y range as given). */
    box(x0, x1, y0, y1, z0, z1, color, solid = false, cast = true) {
      const m = new THREE.Mesh(UNIT, mat(color));
      m.scale.set(x1 - x0, y1 - y0, z1 - z0);
      m.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
      m.castShadow = cast;
      group.add(m);
      if (solid) colliders.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1)));
      return m;
    },
    /** a collision-only box (no mesh) */
    wall(x0, x1, y0, y1, z0, z1) {
      colliders.push(new THREE.Box3(new THREE.Vector3(x0, y0, z0), new THREE.Vector3(x1, y1, z1)));
    },
    /** many copies of one geometry in one draw: list of { x, y, z, ry, sx, sy, sz } */
    instances(geo, color, list, cast = false) {
      if (!list.length) return null;
      const im = new THREE.InstancedMesh(geo, mat(color), list.length);
      const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), s = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
      list.forEach((o, i) => {
        q.setFromAxisAngle(up, o.ry ?? 0);
        m4.compose(p.set(o.x, o.y ?? 0, o.z), q, s.set(o.sx ?? 1, o.sy ?? 1, o.sz ?? 1));
        im.setMatrixAt(i, m4);
      });
      im.instanceMatrix.needsUpdate = true;
      im.computeBoundingSphere();
      im.castShadow = cast;
      im.userData.noMerge = true;
      group.add(im);
      return im;
    },
    /** Bake everything static into 12 x 12 m chunks (call once, when the zone is finished). */
    bake() { mergeStatic(group, [], { cell: PERF.chunk, noCastBelow: PERF.noCastBelow }); },
    /** Switch on/off by distance to the zone's rectangle. */
    update(px, pz) {
      const r = rect;
      const dx = Math.max(r.x0 - px, 0, px - r.x1), dz = Math.max(r.z0 - pz, 0, pz - r.z1);
      group.visible = Math.hypot(dx, dz) < PERF.zoneRange;
    },
  };
  return zone;
}

/** A tiny seeded random (same map every raid). */
export function rng(seed) {
  let s = seed >>> 0;
  return () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
}

/** A fence run (concrete panels on posts) as instances plus one collider per piece. gaps: [[from, to], ...] along the run. */
export function fenceRun(zone, x0, z0, x1, z1, gaps = [], color = 0x7a7870) {
  const len = Math.hypot(x1 - x0, z1 - z0), ux = (x1 - x0) / len, uz = (z1 - z0) / len, ry = -Math.atan2(uz, ux);
  const panels = [], posts = [];
  const pieces = [];
  let from = 0;
  for (const [g0, g1] of [...gaps].sort((a, b) => a[0] - b[0]).concat([[len, len]])) {
    if (g0 > from) pieces.push([from, g0]);
    from = g1;
  }
  for (const [a, b] of pieces) {
    const n = Math.max(1, Math.round((b - a) / 3)), step = (b - a) / n;
    for (let i = 0; i < n; i++) {
      const t = a + step * (i + 0.5);
      panels.push({ x: x0 + ux * t, y: 1.1, z: z0 + uz * t, ry, sx: step - 0.12, sy: 2.0, sz: 0.14 });
    }
    for (let i = 0; i <= n; i++) {
      const t = a + step * i;
      posts.push({ x: x0 + ux * t, y: 1.2, z: z0 + uz * t, sx: 0.22, sy: 2.4, sz: 0.22 });
    }
    // one box collider per piece (runs are axis aligned)
    const ax = x0 + ux * a, az = z0 + uz * a, bx = x0 + ux * b, bz = z0 + uz * b;
    zone.wall(Math.min(ax, bx) - 0.1, Math.max(ax, bx) + 0.1, 0, 2.2, Math.min(az, bz) - 0.1, Math.max(az, bz) + 0.1);
  }
  zone.instances(UNIT, color, panels, false);
  zone.instances(UNIT, BUILD_POST, posts, false);
}
const BUILD_POST = 0x5f5d56;
