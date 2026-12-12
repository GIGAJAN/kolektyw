// The lie of the land (#311): flat ground with a hole for the drainage ditch and the culvert under the
// tracks, the ditch's banks and water, and the slab roads. groundAt() tells the player where the bottom is.
import * as THREE from 'three';
import { mat, createZone, unitBox } from './kit.js';
import { MAP, PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';
import { pits, pitDepthAt } from './pits.js';

const D = P.ditch, CU = P.culvert;
const dz0 = D.z - D.half, dz1 = D.z + D.half;           // the ditch's top edges
const cx0 = CU.x - CU.half, cx1 = CU.x + CU.half;       // the culvert's side walls
const PIT_TO = CU.pitZ;                                   // the open pit where the crawl comes out
const WATER_Y = -0.3;

/** Height of the ground: 0, or lower in the ditch and the culvert (no hall pits: depot6 has no old hall). */
function groundNoPits(x, z) {
  let h = 0;
  const inDitchX = (x >= -110 && x <= D.xs[0][1]) || (x >= D.xs[1][0] && x <= 110);
  if (inDitchX) {
    const d = Math.abs(z - D.z);
    if (d < D.half) h = Math.min(h, d <= D.half / 3 ? -D.depth : -D.depth * (D.half - d) / (D.half * 2 / 3));
  }
  if (x >= cx0 && x <= cx1 && z >= dz1 - 0.01 && z <= PIT_TO) {
    h = Math.min(h, z <= CU.z1 ? -D.depth : -D.depth * (PIT_TO - z) / (PIT_TO - CU.z1));
  }
  return h;
}

/** Height of the ground: 0, or lower in the ditch, the culvert and the works hall's inspection pits (#308). */
export function groundAt(x, z) {
  return Math.min(groundNoPits(x, z), pitDepthAt(x, z));
}

// A strip along x with the ditch's cross-section (a V with a flat bottom), as plain triangles.
function ditchStrip(xa, xb) {
  const prof = [[dz0, 0], [D.z - D.half / 3, -D.depth], [D.z + D.half / 3, -D.depth], [dz1, 0]];
  const pos = [];
  for (let i = 0; i < 3; i++) {
    const [za, ya] = prof[i], [zb, yb] = prof[i + 1];
    pos.push(xa, ya, za, xa, yb, zb, xb, ya, za, xb, ya, za, xa, yb, zb, xb, yb, zb);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.computeVertexNormals();
  return g;
}

// withPits false: depot6 (#376) reuses this ground without the old hall's pits.
export function createTerrain({ scene, colliders, withPits = true }) {
  const zone = createZone('terrain', { x0: -1e4, x1: 1e4, z0: -1e4, z1: 1e4 }, colliders);
  scene.add(zone.group);
  const E = 12; // the ground runs a little past the map edge, into the fog

  // Ground: one big flat shape; the ditch and the culvert are holes in it.
  const shape = new THREE.Shape();
  const X0 = MAP.minX - E, X1 = MAP.maxX + E, Z0 = MAP.minZ - E, Z1 = MAP.maxZ + E;
  shape.moveTo(X0, -Z0); shape.lineTo(X1, -Z0); shape.lineTo(X1, -Z1); shape.lineTo(X0, -Z1); shape.closePath();
  const hole = (pts) => { const h = new THREE.Path(); pts.forEach(([x, z], i) => (i ? h.lineTo(x, -z) : h.moveTo(x, -z))); h.closePath(); shape.holes.push(h); };
  const w = D.xs[0][1];
  hole([[-110, dz0], [w, dz0], [w, dz1], [cx1, dz1], [cx1, PIT_TO], [cx0, PIT_TO], [cx0, dz1], [-110, dz1]]);
  hole([[D.xs[1][0], dz0], [110, dz0], [110, dz1], [D.xs[1][0], dz1]]);
  if (withPits) for (const p of pits) hole([[p.x0, p.z0], [p.x1, p.z0], [p.x1, p.z1], [p.x0, p.z1]]);   // the hall's inspection pits (#308)
  const gg = new THREE.ShapeGeometry(shape);
  gg.rotateX(-Math.PI / 2);
  const ground = new THREE.Mesh(gg, mat(C.grass));
  ground.receiveShadow = true;
  ground.userData.noShadow = true; // takes shadows, never casts them (markShadowCasters skips it)
  zone.group.add(ground);

  // Ditch banks, water and the culvert.
  for (const [xa, xb] of [[-110, w], [D.xs[1][0], 110]]) {
    const bank = new THREE.Mesh(ditchStrip(xa, xb), mat(C.mud));
    bank.material = bank.material.clone(); bank.material.side = THREE.DoubleSide;
    bank.userData.noShadow = true;
    zone.group.add(bank);
    const water = new THREE.Mesh(unitBox, mat(C.water));
    water.scale.set(xb - xa, 0.02, D.half * 1.7);
    water.position.set((xa + xb) / 2, WATER_Y, D.z);
    zone.group.add(water);
  }
  const wallT = 0.15;
  zone.box(cx0, cx1, -D.depth - 0.05, -D.depth, dz1, CU.z1, C.mud);                               // floor
  const ramp = zone.box(-0.5, 0.5, -0.025, 0.025, -0.5, 0.5, C.mud, false, false);                // the floor climbs out of the pit
  ramp.scale.set(cx1 - cx0, 0.05, Math.hypot(PIT_TO - CU.z1, D.depth));
  ramp.position.set(CU.x, -D.depth / 2, (CU.z1 + PIT_TO) / 2);
  ramp.rotation.x = -Math.atan2(D.depth, PIT_TO - CU.z1);
  zone.box(cx0, cx0 + wallT, -D.depth - 0.05, 0.12, dz1, PIT_TO, C.darkConcrete);                  // side walls
  zone.box(cx1 - wallT, cx1, -D.depth - 0.05, 0.12, dz1, PIT_TO, C.darkConcrete);
  zone.box(cx0 - 0.4, cx1 + 0.4, -0.02, 0.14, CU.z0, CU.z1, C.concrete);                          // the roof: a slab at ground level
  zone.box(cx0 - 0.4, cx1 + 0.4, 0.14, 0.7, CU.z1 - 0.3, CU.z1, C.concrete);                      // headwall over the north mouth
  const water = zone.box(cx0, cx1, WATER_Y - 0.01, WATER_Y + 0.01, dz1, CU.z1 + 1.2, C.water, false, false);
  water.userData.noMerge = true;
  // Keep you inside: walls to the roof's end are low (the roof is over you); the open pit has a tall rim.
  zone.wall(cx0 - 0.2, cx0 + wallT, -D.depth - 0.1, 0.3, dz1, CU.z1);
  zone.wall(cx1 - wallT, cx1 + 0.2, -D.depth - 0.1, 0.3, dz1, CU.z1);
  zone.wall(cx0 - 0.2, cx0 + wallT, -D.depth - 0.1, 1.4, CU.z1, PIT_TO);
  zone.wall(cx1 - wallT, cx1 + 0.2, -D.depth - 0.1, 1.4, CU.z1, PIT_TO);
  zone.wall(cx0 - 0.4, cx1 + 0.4, -0.05, 0.14, CU.z0, CU.z1);             // the roof slab itself

  // Slab roads: flat boxes laid along each polyline.
  const roads = [];
  const lay = (pts, wd) => {
    for (let i = 1; i < pts.length; i++) {
      const [ax, az] = pts[i - 1], [bx, bz] = pts[i], len = Math.hypot(bx - ax, bz - az);
      roads.push({ x: (ax + bx) / 2, y: 0.02, z: (az + bz) / 2, ry: -Math.atan2(bz - az, bx - ax), sx: len + wd * 0.5, sy: 0.04, sz: wd });
    }
  };
  for (const r of P.roads) lay(r.pts, r.w);
  lay(P.carRoad, 4.5);
  const gravelRoads = roads.splice(0);
  // The loop in front of the station (blueprint v9), asphalt: a horseshoe whose bend sweeps past the station's wing,
  // S.gap metres south of it (a pavement in between), and whose two legs run south off the map into the fog.
  const S = P.stationRoad, hw = S.w / 2;
  const top = S.z1 - S.gap;                                   // the road's north edge at the bend
  const cx = (S.x0 + S.x1) / 2, ax = (S.x1 - S.x0) / 2 - hw, legTop = top - 13, bz = top - hw - legTop;
  const arch = [];
  for (let i = 0; i <= 12; i++) { const t = Math.PI * i / 12; arch.push([cx - ax * Math.cos(t), legTop + bz * Math.sin(t)]); }
  lay([[cx - ax, MAP.minZ - E], ...arch, [cx + ax, MAP.minZ - E]], S.w);
  zone.instances(unitBox, C.asphalt, roads);
  roads.splice(0, roads.length, ...gravelRoads);
  // The pavement: concrete slabs from the wing's door to the road, with a dark kerb along the road side.
  const W = S.pavement;
  zone.box(cx - W / 2, cx + W / 2, 0, 0.06, top - 0.3, S.z1, C.concrete, false, false);
  zone.box(cx - W / 2, cx + W / 2, 0, 0.1, top - 0.3, top, C.darkConcrete, false, false);
  zone.instances(unitBox, C.gravel, roads);
  zone.box(P.parking.x - 8, P.parking.x + 8, 0, 0.04, P.parking.z - 10, P.parking.z + 10, C.gravel, false, false);   // parking and turning area
  zone.box(P.office.x - 8, P.office.x + 6, 0, 0.04, P.office.z - 6, P.office.z - 5.9, C.gravel, false, false);
  return { zone, groundAt: withPits ? groundAt : groundNoPits };
}

/** Water for water.js: the ditch (both halves) and the culvert. */
export function waterZones() {
  const level = WATER_Y;
  return [
    { x0: -110, x1: D.xs[0][1], z0: dz0, z1: dz1, level, floorAt: groundAt },
    { x0: D.xs[1][0], x1: 110, z0: dz0, z1: dz1, level, floorAt: groundAt },
    { x0: cx0, x1: cx1, z0: dz1, z1: PIT_TO, level, floorAt: groundAt },
  ];
}
