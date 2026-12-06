// Trees and bushes (#311, #330): the old depot's groves (birches, black locusts, shrubs; src/raid/depotTrees.js) round the map
// edge, a thicket round the car's hiding place and a few strays, kept clear of tracks, roads, yards and buildings.
// One merged mesh (one draw call); trunks are colliders, thick clumps of shrubs block the guards' eyes.
import { rng } from './kit.js';
import { createGroves } from '../depotTrees.js';
import { distanceToTracks } from './trackLayout.js';
import { MAP, PLACES as P } from '../../data/depot2.js';

export function createTrees({ scene, colliders, layout }) {
  const r = rng(77);
  const inRect = (x, z, b, m) => x > b.x0 - m && x < b.x1 + m && z > b.z0 - m && z < b.z1 + m;
  const avoid = [P.worksFence, P.yardFence, P.station, P.wing, P.stationRoad, P.platform, P.garages];
  const nearRoad = (x, z) => P.carRoad.some(([cx, cz], i, a) => i && distToSeg(x, z, a[i - 1], a[i]) < 5)
    || P.roads.some((rd) => rd.pts.some((p, i, a) => i && distToSeg(x, z, a[i - 1], p) < 5));
  const want = (x, z) => !(distanceToTracks(layout, x, z) < 6 || avoid.some((b) => inRect(x, z, b, 3)) || nearRoad(x, z)
    || Math.hypot(x - P.carSpot.x, z - P.carSpot.z) < 3.5 || Math.abs(z - P.ditch.z) < 4 || Math.hypot(x - P.waterTower.x, z - P.waterTower.z) < 6
    || Math.hypot(x - P.guardHut.x, z - P.guardHut.z) < 6 || inRect(x, z, P.signalBox, 3) || Math.abs(x - P.culvert.x) < 3 && z > -6 && z < 14);
  // Groves: a ring along the map edge, a dense one round the car (mostly shrubs: it is the hiding place), a few strays.
  const edge = [], step = 20;
  for (let x = MAP.minX + 3; x < MAP.maxX; x += step) { edge.push([x + r() * 4, MAP.minZ + 3 + r() * 3]); edge.push([x + r() * 4, MAP.maxZ - 3 - r() * 3]); }
  for (let z = MAP.minZ + 10; z < MAP.maxZ - 8; z += step) { edge.push([MAP.minX + 3 + r() * 3, z + r() * 4]); edge.push([MAP.maxX - 3 - r() * 3, z + r() * 4]); }
  const groves = edge.filter(([x, z]) => want(x, z)).map(([x, z]) => ({ x, z, rad: 4.5, trees: 2, shrubs: 3, mix: 0.5 }));
  for (let i = 0; i < 6; i++) {
    const a = i * 1.05 + r() * 0.4, d = 8 + r() * 5;
    groves.push({ x: P.carSpot.x + Math.cos(a) * d, z: P.carSpot.z + Math.sin(a) * d, rad: 4, trees: 2, shrubs: 6, mix: 0.5 });
  }
  for (let i = 0; i < 40 && groves.length < 90; i++) {
    const x = MAP.minX + 10 + r() * 180, z = MAP.minZ + 10 + r() * 176;
    if (want(x, z) && r() < 0.15) groves.push({ x, z, rad: 3, trees: 2, shrubs: 3, mix: 0.5 });
  }
  // One merged mesh per 50 m cell, so the camera skips the far ones (a single map-wide mesh is always drawn).
  const cells = new Map(), count = { n: 0 }, sightBoxes = [];
  for (const gr of groves) { const k = Math.floor(gr.x / 50) + ',' + Math.floor(gr.z / 50); (cells.get(k) ?? cells.set(k, []).get(k)).push(gr); }
  let seed = 77, tris = 0;
  for (const list of cells.values()) {
    const g = createGroves(list, (x, z) => !want(x, z), seed++);
    g.mesh.userData.acoustic = 'foliage';
    scene.add(g.mesh);
    colliders.push(...g.colliders);
    sightBoxes.push(...g.sightBoxes);
    count.n += g.colliders.length; tris += g.mesh.geometry.attributes.position.count / 3;
  }
  return { count: count.n, sightBoxes };
}

function distToSeg(x, z, a, b) {
  const bx = b[0] - a[0], bz = b[1] - a[1], u = Math.max(0, Math.min(1, ((x - a[0]) * bx + (z - a[1]) * bz) / (bx * bx + bz * bz || 1)));
  return Math.hypot(x - a[0] - bx * u, z - a[1] - bz * u);
}
