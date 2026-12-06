// The compound of the radar base: a concrete fence all round (the gate is
// padlocked, and there is a gap far from it), a field of half-buried mines in
// front of the bunker, a big steel lattice antenna, bare trees in the fog. Your
// car waits OUTSIDE the front fence. Numbers: types.radarBase.radar in src/data/generator.js.
// Returns the same spawn / car as yard.js, plus mines and the soldiers' route.
import * as THREE from 'three';
import { HAZARDS } from '../../data/hazards.js';
import { makeGate } from '../gates.js';

const FENCE_H = 2.4;
const OUTSIDE = 16; // walkable ground beyond the fence; an invisible wall closes it

// A beam from point a to point b (arrays [x, y, z]).
function beam(group, a, b, thick, material) {
  const va = new THREE.Vector3(...a), vb = new THREE.Vector3(...b);
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(thick, thick, va.distanceTo(vb)), material);
  mesh.position.copy(va).add(vb).multiplyScalar(0.5);
  mesh.lookAt(vb);
  mesh.userData.acoustic = 'metal'; // acoustics (#184): antenna steel
  group.add(mesh);
}

// A tapering four-legged lattice tower with a mast on top.
function buildAntenna(group, colliders, x, z, height) {
  const steel = new THREE.MeshStandardMaterial({ color: 0xa7adaf, roughness: 0.8, metalness: 0.3 });
  const sections = Math.round(height / 4);
  const half = (i) => 2.4 - (1.5 * i) / sections; // half-width at level i
  for (let i = 0; i < sections; i++) {
    const y0 = i * 4, y1 = y0 + 4, h0 = half(i), h1 = half(i + 1);
    const corner = (h, y, k) => [x + (k & 1 ? h : -h), y, z + (k & 2 ? h : -h)];
    for (let k = 0; k < 4; k++) beam(group, corner(h0, y0, k), corner(h1, y1, k), 0.16, steel); // legs
    const ring = [[0, 1], [1, 3], [3, 2], [2, 0]];
    for (const [p, q] of ring) {
      beam(group, corner(h1, y1, p), corner(h1, y1, q), 0.08, steel); // rings
      beam(group, corner(h0, y0, p), corner(h1, y1, q), 0.07, steel); // one diagonal on each face
    }
  }
  beam(group, [x, height, z], [x, height + 7, z], 0.14, steel);
  colliders.push(new THREE.Box3(new THREE.Vector3(x - 2.6, 0, z - 2.6), new THREE.Vector3(x + 2.6, 4, z + 2.6)));
}

// A half-buried mine: a dark steel disc with a rust ring and a dull brass pin.
function buildMine(group, x, z, rng) {
  const g = new THREE.Group();
  const disc = new THREE.Mesh(new THREE.CylinderGeometry(HAZARDS.mines.discRadius, HAZARDS.mines.discRadius + 0.02, 0.08, 12),
    new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 0.5, metalness: 0.6 }));
  const ring = new THREE.Mesh(new THREE.TorusGeometry(HAZARDS.mines.discRadius * 0.7, 0.012, 6, 14),
    new THREE.MeshStandardMaterial({ color: 0x5a3a26, roughness: 0.9 }));
  ring.rotation.x = Math.PI / 2;
  ring.position.y = 0.04;
  const pin = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.05, 6),
    new THREE.MeshStandardMaterial({ color: 0xe0b25a, roughness: 0.3, metalness: 0.9 }));
  pin.position.y = 0.06;
  g.add(disc, ring, pin);
  g.position.set(x, 0.015, z); // sits low: only the top shows
  g.rotation.set(rng.range(-0.1, 0.1), rng.range(0, 3), rng.range(-0.1, 0.1));
  group.add(g);
}

// bounds: { minX, maxX, northZ } of the fence. gates: the list the location's gate system reads.
export function buildRadarYard({ group, colliders, gates, rng, doorX, bounds, cfg }) {
  const { minX, maxX, northZ } = bounds;
  const southZ = cfg.fenceDepth;
  const cx = (minX + maxX) / 2;
  const M = HAZARDS.mines;

  // Ground: packed dirt out past the fence, some grass.
  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(maxX - minX + OUTSIDE * 2, southZ - northZ + OUTSIDE * 2),
    new THREE.MeshStandardMaterial({ color: 0x5b5443, roughness: 1 })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.set(cx, 0, (northZ + southZ) / 2);
  ground.userData.acoustic = 'gravel'; // acoustics (#184): the compound is gravel and packed dirt
  group.add(ground);
  const grass = new THREE.MeshStandardMaterial({ color: 0x4f5e34, roughness: 1 });
  for (let i = 0; i < 16; i++) {
    const patch = new THREE.Mesh(new THREE.CircleGeometry(rng.range(0.8, 2.4), 10), grass);
    patch.rotation.x = -Math.PI / 2;
    patch.position.set(rng.range(minX - 8, maxX + 8), 0.005, rng.range(northZ, southZ + 10));
    group.add(patch);
  }

  // Invisible wall round the outside ground (fog hides the edge).
  const edge = (x0, x1, z0, z1) => colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 4, z1)));
  edge(minX - OUTSIDE - 1, maxX + OUTSIDE + 1, northZ - OUTSIDE - 1, northZ - OUTSIDE);
  edge(minX - OUTSIDE - 1, maxX + OUTSIDE + 1, southZ + OUTSIDE, southZ + OUTSIDE + 1);
  edge(minX - OUTSIDE - 1, minX - OUTSIDE, northZ - OUTSIDE, southZ + OUTSIDE);
  edge(maxX + OUTSIDE, maxX + OUTSIDE + 1, northZ - OUTSIDE, southZ + OUTSIDE);

  // Fence: concrete panels with a rust bar on top. Gaps are left for the gate and the hole.
  const concrete = new THREE.MeshStandardMaterial({ color: 0x8f8d84, roughness: 1 });
  const seam = new THREE.MeshStandardMaterial({ color: 0x5f5d56, roughness: 1 });
  const rust = new THREE.MeshStandardMaterial({ color: 0x5a3a26, roughness: 0.9 });
  const fence = (x0, x1, z0, z1) => {
    if (x1 - x0 < 0.2 && z1 - z0 < 0.2) return;
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, FENCE_H, z1 - z0), concrete);
    mesh.position.set((x0 + x1) / 2, FENCE_H / 2, (z0 + z1) / 2);
    group.add(mesh);
    const top = new THREE.Mesh(new THREE.BoxGeometry(Math.max(x1 - x0, 0.12), 0.08, Math.max(z1 - z0, 0.12)), rust);
    top.position.set((x0 + x1) / 2, FENCE_H + 0.04, (z0 + z1) / 2);
    group.add(top);
    colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, FENCE_H, z1)));
    const alongX = x1 - x0 > z1 - z0;
    const length = alongX ? x1 - x0 : z1 - z0;
    for (let s = 0; s <= length + 0.01; s += 2.5) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(0.22, FENCE_H + 0.12, 0.22), seam);
      post.position.set(alongX ? x0 + s : (x0 + x1) / 2, (FENCE_H + 0.12) / 2, alongX ? (z0 + z1) / 2 : z0 + s);
      group.add(post);
    }
  };

  // The padlocked gate in the front fence, somewhere near the bunker door.
  const gateX = THREE.MathUtils.clamp(doorX + rng.range(-9, 9), minX + 6, maxX - 6);
  const gw = cfg.gateWidth;
  fence(minX - 0.1, gateX - gw / 2, southZ - 0.1, southZ + 0.1);
  fence(gateX + gw / 2, maxX + 0.1, southZ - 0.1, southZ + 0.1);
  const gate = makeGate({ x: gateX, z: southZ, alongX: true, width: gw, height: FENCE_H });
  group.add(gate.group);
  colliders.push(gate.collider);
  gates.push(gate);

  // The gap: a side fence broken open on the side far from the gate.
  const gapSide = gateX < cx ? 1 : -1; // +1 = east
  const gapX = gapSide > 0 ? maxX : minX;
  const gapZ = southZ - cfg.gapZFromFront;
  fence(minX - 0.1, minX + 0.1, northZ, gapSide < 0 ? gapZ - 1.3 : southZ);
  if (gapSide < 0) fence(minX - 0.1, minX + 0.1, gapZ + 1.3, southZ);
  fence(maxX - 0.1, maxX + 0.1, northZ, gapSide > 0 ? gapZ - 1.3 : southZ);
  if (gapSide > 0) fence(maxX - 0.1, maxX + 0.1, gapZ + 1.3, southZ);
  fence(minX - 0.1, maxX + 0.1, northZ - 0.1, northZ + 0.1);
  // A fallen panel beside the hole, so it reads as "broken" and not as "forgotten".
  const slab = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.12, 1.1), concrete);
  slab.position.set(gapX - gapSide * 1.6, 0.06, gapZ + 2);
  slab.rotation.y = 0.4;
  group.add(slab);

  // Bare trees outside the fence.
  const bark = new THREE.MeshStandardMaterial({ color: 0x3b3326, roughness: 1 });
  const crown = new THREE.MeshStandardMaterial({ color: 0x3e4a2c, roughness: 1 });
  for (let i = 0; i < 24; i++) {
    const h = rng.range(7, 11);
    const side = rng.int(0, 3);
    const x = side < 2 ? rng.range(minX - OUTSIDE + 2, maxX + OUTSIDE - 2) : (side === 2 ? minX - rng.range(3, OUTSIDE - 2) : maxX + rng.range(3, OUTSIDE - 2));
    const z = side === 0 ? northZ - rng.range(3, OUTSIDE - 2) : side === 1 ? southZ + rng.range(5, OUTSIDE - 2) : rng.range(northZ, southZ);
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.22, h, 6), bark);
    trunk.position.set(x, h / 2, z);
    const top = new THREE.Mesh(new THREE.ConeGeometry(1.6, h * 0.55, 7), crown);
    top.position.set(x, h * 0.8, z);
    group.add(trunk, top);
  }

  // Antenna in the back corner, away from the gap side.
  buildAntenna(group, colliders, gapSide > 0 ? minX + 9 : maxX - 9, northZ + 9, cfg.antennaHeight);

  // The soldiers' loop, round the bunker and across the field.
  const rx0 = minX + 4, rx1 = maxX - 4, rz0 = northZ + 4, rz1 = southZ - 8;
  const route = [{ x: rx0, z: rz1 }, { x: rx1, z: rz1 }, { x: rx1, z: rz0 }, { x: rx0, z: rz0 }];
  const nearRoute = (x, z) => route.some((a, i) => {
    const b = route[(i + 1) % route.length];
    const t = Math.max(0, Math.min(1, ((x - a.x) * (b.x - a.x) + (z - a.z) * (b.z - a.z)) / ((b.x - a.x) ** 2 + (b.z - a.z) ** 2)));
    return Math.hypot(x - (a.x + t * (b.x - a.x)), z - (a.z + t * (b.z - a.z))) < M.routeClear;
  });

  // Mines in the field in front of the bunker, never on the soldiers' loop, the gate or the door.
  const mines = [];
  for (let tries = 0; mines.length < cfg.mines && tries < 600; tries++) {
    // Most of them in the strip between gate and door; the rest anywhere in the field.
    const strip = rng.chance(0.65);
    const x = strip ? rng.range(Math.min(gateX, doorX) - 6, Math.max(gateX, doorX) + 6) : rng.range(minX + 2, maxX - 2);
    const z = rng.range(2.5, southZ - 3);
    if (x < minX + 2 || x > maxX - 2) continue;
    if (nearRoute(x, z)) continue;
    if (Math.abs(x - doorX) < M.doorClear && z < 6) continue;
    if (Math.abs(x - gateX) < M.doorClear + 1 && z > southZ - 6) continue;
    if (mines.some((m) => Math.hypot(m.x - x, m.z - z) < M.spacing)) continue;
    mines.push({ x, z });
    buildMine(group, x, z, rng);
  }

  // Your car waits outside the front fence, in front of the gate.
  const carSide = rng.chance(0.5) ? 1 : -1;
  const rot = rng.range(-0.2, 0.2);
  const throughGate = { x: gateX, z: southZ - 3 };
  return {
    exits: {
      // The bike waits outside the broken side fence (the gap) and you walk in through it; the van stands right in front of the gate.
      bicycle: { x: gapX + gapSide * 2.6, z: gapZ + 0.2, rot: Math.PI / 2 + rot, toward: { x: gapX - gapSide * 3, z: gapZ } },
      lada: { x: gateX + carSide * 5.5, z: southZ + 10, rot, toward: throughGate },
      uaz: { x: gateX + carSide * 5.5, z: southZ + 10.8, rot, toward: throughGate },
    },
    mines, route,
  };
}
