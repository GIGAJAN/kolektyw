// Depot 6 ground (#376): ground patches, roads, paths, fences with gates, trees. Numbers: src/data/depot6/areas.js.
// Heights: depot2's own gravel roads top out at 0.04, so patches sit at 0.05, roads at 0.07, paths at 0.09 (no z-fighting).
import * as THREE from 'three';
import { createZone, fenceRun, rng, unitBox } from '../depot2/kit.js';
import { createGroves } from '../depotTrees.js';
import { FENCES, ROADS, PATHS, AREAS, TREES } from '../../data/depot6/areas.js';

const COL = { works: 0x5b5443, yardGround: 0x8f8d84, thicket: 0x383d2e, allotment: 0x434934, asphalt: 0x3e3e3a, path: 0x5b5443, post: 0x7a7870, panel: 0x8f8d84, bush: 0x383d2e };
const TOP = { area: 0.05, road: 0.07, path: 0.09 };
const MAP_RECT = { x0: -110, x1: 110, z0: -45, z1: 165 };

// A polyline of axis-aligned runs as flat boxes (corners overlap by half a width).
function strip(zone, pts, w, top, color) {
  for (let i = 1; i < pts.length; i++) {
    const [ax, az] = pts[i - 1], [bx, bz] = pts[i], h = w / 2;
    zone.box(Math.min(ax, bx) - h, Math.max(ax, bx) + h, 0, top, Math.min(az, bz) - h, Math.max(az, bz) + h, color, false, false);
  }
}

function createAreas(scene, colliders) {
  const zone = createZone('ground6', MAP_RECT, colliders);
  scene.add(zone.group);
  const r = rng(376);
  for (const a of AREAS) {
    const c = COL[a.kind];
    if (!c) continue; // cemetery (depot2's graveyard is there) and ditch (depot2's terrain) draw themselves
    const { x0, x1, z0, z1 } = a.rect;
    zone.box(x0, x1, 0, TOP.area, z0, z1, c, false, false);
    if (a.kind === 'thicket') { // a few low bushes so the patch is not a plain rectangle
      for (let i = 0; i < 7; i++) {
        const w = 1.2 + r() * 1.6, d = 1.2 + r() * 1.6;
        const x = x0 + 2 + r() * (x1 - x0 - 4), z = z0 + 1.5 + r() * (z1 - z0 - 3);
        zone.box(x - w / 2, x + w / 2, TOP.area, TOP.area + 0.5 + r() * 0.4, z - d / 2, z + d / 2, COL.bush, false, false);
      }
    }
  }
  for (const rd of ROADS) {
    if (rd.rect) zone.box(rd.rect.x0, rd.rect.x1, 0, TOP.road, rd.rect.z0, rd.rect.z1, COL.asphalt, false, false);
    else strip(zone, rd.pts, rd.w, TOP.road, COL.asphalt);
  }
  for (const p of PATHS) strip(zone, p.pts, p.w, TOP.path, COL.path);
  zone.bake();
  return zone;
}

// Where a gate sits along a fence segment: [from, to] in metres from the segment's start.
function gapsFor(fence, a, b) {
  const len = Math.hypot(b[0] - a[0], b[1] - a[1]), ux = (b[0] - a[0]) / len, uz = (b[1] - a[1]) / len;
  const along = (p) => (p[0] - a[0]) * ux + (p[1] - a[1]) * uz;
  const across = (p) => Math.abs(-(p[0] - a[0]) * uz + (p[1] - a[1]) * ux);
  const out = [];
  for (const g of fence.gates) {
    if (g.span) {
      if (across(g.span[0]) < 0.05 && across(g.span[1]) < 0.05) out.push({ g, from: along(g.span[0]), to: along(g.span[1]) });
    } else if (across(g.at) < 0.05 && along(g.at) > 0 && along(g.at) < len) {
      out.push({ g, from: along(g.at) - g.w / 2, to: along(g.at) + g.w / 2 });
    }
  }
  return out.map((o) => ({ ...o, from: Math.max(0, Math.min(o.from, o.to)), to: Math.min(len, Math.max(o.from, o.to)) }));
}

function createFence(scene, colliders, fence) {
  const xs = fence.pts.map((p) => p[0]), zs = fence.pts.map((p) => p[1]);
  const zone = createZone('fence6-' + fence.id, { x0: Math.min(...xs), x1: Math.max(...xs), z0: Math.min(...zs), z1: Math.max(...zs) }, colliders);
  scene.add(zone.group);
  const r = rng(fence.id.length * 7 + 5);
  for (let i = 1; i < fence.pts.length; i++) {
    const a = fence.pts[i - 1], b = fence.pts[i], len = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const ux = (b[0] - a[0]) / len, uz = (b[1] - a[1]) / len;
    const gaps = gapsFor(fence, a, b);
    fenceRun(zone, a[0], a[1], b[0], b[1], gaps.map((o) => [o.from, o.to]), COL.post);
    for (const { g, from, to } of gaps) {
      if (g.kind === 'hole') { // a back way in: no posts, broken panel bits on the ground
        for (let k = 0; k < 4; k++) {
          const t = from + (to - from) * r(), off = (r() - 0.5) * 1.6, w = 0.5 + r() * 0.6;
          const x = a[0] + ux * t - uz * off, z = a[1] + uz * t + ux * off;
          const m = zone.box(-0.5, 0.5, 0, 1, -0.5, 0.5, COL.panel, false, false);
          m.position.set(x, 0.07 + r() * 0.05, z);
          m.scale.set(w, 0.12, 0.4 + r() * 0.3);
          m.rotation.set((r() - 0.5) * 0.3, r() * Math.PI, (r() - 0.5) * 0.3);
        }
      } else { // two gate posts just beside the opening, taller than the fence
        for (const t of [from - 0.2, to + 0.2]) zone.box(a[0] + ux * t - 0.18, a[0] + ux * t + 0.18, 0, 2.7, a[1] + uz * t - 0.18, a[1] + uz * t + 0.18, COL.post, false, false);
      }
    }
  }
  return zone;
}

function createTrees6(scene, colliders) {
  // One merged mesh per 50 m cell so the camera skips far ones; one tree each (src/raid/depotTrees.js draws it).
  const cells = new Map();
  for (const [x, z] of TREES) {
    const k = Math.floor(x / 50) + ',' + Math.floor(z / 50);
    (cells.get(k) ?? cells.set(k, []).get(k)).push({ x, z, rad: 0.3, trees: 1, shrubs: 0, mix: 0.5 });
  }
  const meshes = [], sightBoxes = [];
  let seed = 376, count = 0;
  for (const list of cells.values()) {
    const g = createGroves(list, () => false, seed++);
    g.mesh.userData.acoustic = 'foliage';
    scene.add(g.mesh);
    meshes.push(g.mesh);
    colliders.push(...g.colliders);
    sightBoxes.push(...g.sightBoxes);
    count += g.colliders.length;
  }
  return { meshes, sightBoxes, count };
}

export function createGround6({ scene, colliders }) {
  const areas = createAreas(scene, colliders);
  const fences = FENCES.map((f) => createFence(scene, colliders, f));
  const trees = createTrees6(scene, colliders);
  const zones = [areas, ...fences];
  return {
    zones, trees,
    dispose() {
      // Geometry only: the materials are depot2's shared colour cache, and the unit box is shared too.
      for (const z of zones) {
        z.group.traverse((o) => { if (o.geometry && o.geometry !== unitBox) o.geometry.dispose(); });
        scene.remove(z.group);
      }
      for (const m of trees.meshes) { m.geometry.dispose(); scene.remove(m); }
    },
  };
}
