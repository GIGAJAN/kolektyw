// Graveyard clutter (#313): stacks of wheelsets and sleepers (solid cover, one collider each), bushes and tall weeds
// (soft, you walk through them). Everything repeated is an InstancedMesh.
import * as THREE from 'three';
import { BUILD_COLORS as C, GRAVEYARD as G, TRACKS as T, MAP } from '../../data/depot2.js';

const PLANK = 0x5a4632;

export function buildProps(zone, r, wagonItems, opts = {}) {
  const solids = []; // footprints, so bushes stay out of them
  const stack = (x, z, hx, hz, top) => { zone.wall(x - hx, x + hx, 0, top, z - hz, z + hz); solids.push([x - hx, x + hx, z - hz, z + hz]); };

  // Wheelsets lying on their sides, 3 below, 2 on top; the axle runs across the stack.
  const discs = [], axles = [];
  for (const [sx, sz, turn] of G.wheelStacks) {
    const ry = turn ? Math.PI / 2 : 0, c = Math.cos(ry), s = Math.sin(ry);
    const sets = [[-1.05, 0.5], [0, 0.5], [1.05, 0.5], [-0.52, 1.38], [0.52, 1.38]];
    for (const [lx, y] of sets) {
      const x = sx + lx * c, z = sz - lx * s; // turned a quarter: (lx, 0) -> (0, -lx)
      axles.push({ x, y, z, ry });
      for (const k of [-1, 1]) discs.push({ x: x + k * 0.8 * s, y, z: z + k * 0.8 * c, ry });
    }
    stack(sx, sz, turn ? 1.1 : 1.6, turn ? 1.6 : 1.1, 1.95);
  }
  zone.instances(new THREE.CylinderGeometry(0.5, 0.5, 0.14, 10).rotateX(Math.PI / 2), C.coal, discs, true);
  zone.instances(new THREE.CylinderGeometry(0.07, 0.07, 1.8, 6).rotateX(Math.PI / 2), C.rust, axles);

  // Sleeper stacks: 11 layers of 4 planks, each a little off, so the pile looks tipped and sorry.
  const sleepers = [];
  for (const [sx, sz, turn] of G.sleeperStacks) {
    const ry = turn ? Math.PI / 2 : 0, c = Math.cos(ry), s = Math.sin(ry);
    for (let layer = 0; layer < 11; layer++) {
      const jx = (r() - 0.5) * 0.12, jz = (r() - 0.5) * 0.2;
      for (let k = 0; k < 4; k++) {
        const lx = -0.51 + k * 0.34 + jx, lz = jz;
        sleepers.push({ x: sx + lx * c + lz * s, y: 0.09 + layer * 0.175, z: sz - lx * s + lz * c, ry, sx: 0.26, sy: 0.16, sz: 2.6 });
      }
    }
    stack(sx, sz, turn ? 1.4 : 0.85, turn ? 0.85 : 1.4, 1.95);
  }
  zone.instances(new THREE.BoxGeometry(1, 1, 1), PLANK, sleepers, true);

  // A footprint test for bushes: wagons (and everything in `solids`) stay free.
  const wagonBlocks = wagonItems.map((w) => [w.x - 5.5, w.x + 5.5, w.z - 2, w.z + 2]);
  const loco = [G.loco.x0 - 1, G.loco.x1 + 2, G.loco.z - 2, G.loco.z + 2];
  const blocked = (x, z, m) => [...solids, ...wagonBlocks, loco].some(([a, b, c, d]) => x > a - m && x < b + m && z > c - m && z < d + m);

  // Bushes: low, wide, dark. Growing along the old tracks and in the aisles.
  const bushA = [], bushB = [];
  for (let i = 0, n = 0; n < G.bushes && i < 600; i++) {
    const tr = T.graveyard[Math.floor(r() * 3)];
    const x = tr.fromX + 4 + r() * (MAP.maxX - tr.fromX - 6), z = tr.z + (r() < 0.5 ? -1 : 1) * (2.4 + r() * 4.5);
    if (blocked(x, z, 0.8)) continue;
    const s = 0.8 + r() * 0.8;
    (n % 2 ? bushA : bushB).push({ x, y: 0.45 * s, z, ry: r() * 3, sx: 1.3 * s, sy: 0.8 * s, sz: 1.2 * s });
    n++;
  }
  const bush = new THREE.IcosahedronGeometry(1, 0);
  if (!opts.noBushes) { // depot 6 (Godot, #558) grows its own card bushes; the random numbers above are still drawn so the weeds keep their spots
    zone.instances(bush, C.leaf, bushA, true);
    zone.instances(bush, C.leaf2, bushB, true);
  }

  // Tall weeds: a tuft of three thin cones, between the rails and along the track edges; some dry (wood brown).
  const tuft = [new THREE.ConeGeometry(0.16, 1.3, 4).translate(0, 0.65, 0), new THREE.ConeGeometry(0.13, 1.0, 4).rotateZ(0.3).translate(0.1, 0.5, 0.1),
    new THREE.ConeGeometry(0.13, 1.1, 4).rotateZ(-0.35).translate(-0.1, 0.55, -0.05)];
  const weedGeo = mergeSimple(tuft);
  const green = [], dry = [];
  for (let i = 0, n = 0; n < G.weeds && i < 1200; i++) {
    const tr = T.graveyard[i % 3];
    const x = tr.fromX + 1 + r() * (MAP.maxX - tr.fromX), z = tr.z + (r() - 0.5) * (r() < 0.5 ? 1.2 : 7);
    if (blocked(x, z, 0.4) && Math.abs(z - tr.z) > 1.0) continue; // between the rails, even under wagons
    const s = 0.7 + r() * 0.9;
    const spot = { x, y: 0.1, z, ry: r() * 3, sx: s, sy: s * (0.8 + r() * 0.8), sz: s }, isGreen = r() < 0.65;
    if (!opts.noWeeds) (isGreen ? green : dry).push(spot); // depot 6 (Godot, #558) grows PS1 weed cards; same draws, same count
    n++;
  }
  if (green.length) zone.instances(weedGeo, C.leaf2, green);
  if (dry.length) zone.instances(weedGeo, C.wood, dry);
}

function mergeSimple(geos) {
  // the three cones have the same attributes: concatenate them by hand (no extra import needed)
  const g = new THREE.BufferGeometry(), keys = ['position', 'normal', 'uv'];
  const parts = geos.map((x) => x.toNonIndexed());
  for (const k of keys) {
    const len = parts.reduce((a, p) => a + p.attributes[k].array.length, 0), size = parts[0].attributes[k].itemSize, arr = new Float32Array(len);
    let o = 0;
    for (const p of parts) { arr.set(p.attributes[k].array, o); o += p.attributes[k].array.length; }
    g.setAttribute(k, new THREE.BufferAttribute(arr, size));
  }
  return g;
}
