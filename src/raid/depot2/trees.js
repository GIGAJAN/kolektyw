// Trees and bushes (#311): two instanced shapes (trunk, crown) scattered round the edges and the car's hiding place,
// kept clear of tracks, roads, yards and buildings. A small collider on each trunk.
import * as THREE from 'three';
import { createZone, rng } from './kit.js';
import { distanceToTracks } from './trackLayout.js';
import { MAP, PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

export function createTrees({ scene, colliders, layout }) {
  const zone = createZone('trees', { x0: -1e4, x1: 1e4, z0: -1e4, z1: 1e4 }, colliders);
  scene.add(zone.group);
  const r = rng(77);
  const inRect = (x, z, b, m) => x > b.x0 - m && x < b.x1 + m && z > b.z0 - m && z < b.z1 + m;
  const avoid = [P.worksFence, P.yardFence, P.station, P.wing, P.stationRoad, P.platform, P.garages];
  const nearRoad = (x, z) => P.carRoad.some(([cx, cz], i, a) => i && distToSeg(x, z, a[i - 1], a[i]) < 5)
    || P.roads.some((rd) => rd.pts.some((p, i, a) => i && distToSeg(x, z, a[i - 1], p) < 5));
  const trunks = [], crowns = [], crowns2 = [];
  const want = (x, z) => !(distanceToTracks(layout, x, z) < 6 || avoid.some((b) => inRect(x, z, b, 3)) || nearRoad(x, z)
    || Math.hypot(x - P.carSpot.x, z - P.carSpot.z) < 3.5 || Math.abs(z - P.ditch.z) < 4 || Math.hypot(x - P.waterTower.x, z - P.waterTower.z) < 6
    || Math.hypot(x - P.guardHut.x, z - P.guardHut.z) < 6 || inRect(x, z, P.signalBox, 3) || Math.abs(x - P.culvert.x) < 3 && z > -6 && z < 14);
  const add = (x, z, big) => {
    const s = (big ? 1.2 : 0.8) + r() * 0.5;
    trunks.push({ x, y: 1.2 * s, z, sx: 0.35 * s, sy: 2.4 * s, sz: 0.35 * s });
    crowns.push({ x, y: 3.4 * s, z, sx: 2.8 * s, sy: 3.0 * s, sz: 2.8 * s, ry: r() * 3 });
    crowns2.push({ x, y: 5.0 * s, z, sx: 1.8 * s, sy: 2.0 * s, sz: 1.8 * s, ry: r() * 3 });
    colliders.push(new THREE.Box3(new THREE.Vector3(x - 0.2 * s, 0, z - 0.2 * s), new THREE.Vector3(x + 0.2 * s, 3, z + 0.2 * s)));
  };
  // a ring of trees round the edge, a thicket round the car, a few strays
  for (let i = 0; i < 700 && trunks.length < 130; i++) {
    const edge = r() < 0.6;
    let x = MAP.minX + r() * 200, z = MAP.minZ + r() * 196;
    if (edge) { const k = r(); if (k < 0.25) x = MAP.minX + r() * 6; else if (k < 0.5) x = MAP.maxX - r() * 6; else if (k < 0.75) z = MAP.maxZ - r() * 6; else z = MAP.minZ + r() * 4; }
    const bush = Math.hypot(x - P.carSpot.x, z - P.carSpot.z) < 16;
    if (!edge && !bush && r() < 0.7) continue;
    if (want(x, z)) add(x, z, edge);
  }
  for (let i = 0; i < 40; i++) {
    const a = r() * 6.28, d = 4 + r() * 10;
    const x = P.carSpot.x + Math.cos(a) * d, z = P.carSpot.z + Math.sin(a) * d;
    if (want(x, z)) add(x, z, false);
  }
  const trunkGeo = new THREE.CylinderGeometry(0.5, 0.6, 1, 6), crownGeo = new THREE.ConeGeometry(0.5, 1, 7);
  zone.instances(trunkGeo, C.trunk, trunks);
  zone.instances(crownGeo, C.leaf, crowns);
  zone.instances(crownGeo, C.leaf2, crowns2);
  return { zone, count: trunks.length };
}

function distToSeg(x, z, a, b) {
  const bx = b[0] - a[0], bz = b[1] - a[1], u = Math.max(0, Math.min(1, ((x - a[0]) * bx + (z - a[1]) * bz) / (bx * bx + bz * bz || 1)));
  return Math.hypot(x - a[0] - bx * u, z - a[1] - bz * u);
}
