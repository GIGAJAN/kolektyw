// Props for generated rooms, boxes and cylinders only. Each builder returns
//   { group, w, d, h, solid, top }
// w = length along the wall, d = depth out from the wall, h = height.
// The group's origin is the middle of its footprint on the floor; its back is
// toward -z and its front toward +z (assemble.js turns it to face the room).
// solid: goes into the collision list. top: something small can lie on it.
import * as THREE from 'three';

export function createMaterials(extra = {}) {
  const m = (color, o = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.9, ...o });
  return {
    brick: m(0x8a4a35), screen: m(0x14160f), concrete: m(0x8f8d84), moss: m(0x8a9174), rust: m(0x5a3a26),
    wood: m(0x5a4632), metal: m(0x3e443f, { roughness: 0.6, metalness: 0.5 }),
    straw: m(extra.straw ?? 0x7a6c44), coat: m(0x4a4f3f),
    lampOn: m(0x8a4a35, { emissive: 0x8a4a35, emissiveIntensity: 0.8 }),
    floors: {}, walls: {},
    floor(color) { return (this.floors[color] ??= m(color, { roughness: 1 })); },
    wall(color) { return (this.walls[color] ??= m(color, { roughness: 1 })); },
  };
}

function add(g, geo, mat, x, y, z) {
  const mesh = new THREE.Mesh(geo, mat);
  mesh.position.set(x, y, z);
  g.add(mesh);
  return mesh;
}
const B = (w, h, d) => new THREE.BoxGeometry(w, h, d);

export const PROPS = {
  crate(rng, M) {
    const s = rng.range(0.6, 0.9), g = new THREE.Group();
    add(g, B(s, s, s), M.wood, 0, s / 2, 0);
    add(g, B(s + 0.04, 0.06, s + 0.04), M.rust, 0, s * 0.8, 0);
    return { group: g, w: s, d: s, h: s, solid: true, top: true };
  },
  barrel(rng, M) {
    const g = new THREE.Group();
    add(g, new THREE.CylinderGeometry(0.3, 0.3, 0.95, 10), M.rust, 0, 0.475, 0);
    add(g, new THREE.CylinderGeometry(0.31, 0.31, 0.05, 10), M.metal, 0, 0.6, 0);
    return { group: g, w: 0.62, d: 0.62, h: 0.95, solid: true, top: false };
  },
  desk(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.5, 0.06, 0.75), M.wood, 0, 0.77, 0);
    for (const x of [-0.7, 0.7]) add(g, B(0.06, 0.75, 0.7), M.wood, x, 0.375, 0);
    add(g, B(1.4, 0.5, 0.04), M.wood, 0, 0.5, -0.33);
    return { group: g, w: 1.5, d: 0.75, h: 0.8, solid: true, top: true };
  },
  cabinet(rng, M) {
    const g = new THREE.Group();
    add(g, B(0.9, 1.8, 0.5), M.metal, 0, 0.9, 0);
    add(g, B(0.02, 1.6, 0.02), M.concrete, 0, 0.9, 0.26);
    return { group: g, w: 0.9, d: 0.5, h: 1.8, solid: true, top: false };
  },
  shelf(rng, M) {
    const g = new THREE.Group();
    for (const x of [-0.75, 0.75]) add(g, B(0.05, 2, 0.5), M.metal, x, 1, 0);
    for (const y of [0.1, 0.8, 1.5]) add(g, B(1.55, 0.04, 0.5), M.metal, 0, y, 0);
    return { group: g, w: 1.6, d: 0.5, h: 2, solid: true, top: false };
  },
  bench(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.6, 0.06, 0.4), M.wood, 0, 0.45, 0);
    for (const x of [-0.7, 0.7]) add(g, B(0.06, 0.45, 0.36), M.wood, x, 0.225, 0);
    return { group: g, w: 1.6, d: 0.4, h: 0.5, solid: true, top: true };
  },
  hay(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.2, 0.5, 0.6), M.straw, 0, 0.25, 0);
    add(g, B(1.0, 0.4, 0.55), M.straw, 0.1, 0.7, 0);
    return { group: g, w: 1.2, d: 0.6, h: 0.9, solid: true, top: false };
  },
  rubble(rng, M) {
    const g = new THREE.Group();
    const n = rng.int(3, 5);
    for (let i = 0; i < n; i++) {
      const s = rng.range(0.15, 0.4);
      const m = add(g, B(s, s * 0.7, s * rng.range(0.7, 1.2)), rng.chance(0.5) ? M.concrete : M.brick,
        rng.range(-0.4, 0.4), s * 0.35, rng.range(-0.3, 0.3));
      m.rotation.y = rng.range(0, 3);
    }
    return { group: g, w: 1, d: 0.8, h: 0.4, solid: false, top: false };
  },
  pipes(rng, M) {
    const g = new THREE.Group();
    for (const y of [0.25, 0.7]) {
      const p = add(g, new THREE.CylinderGeometry(0.07, 0.07, 2.4, 8), M.rust, 0, y, 0);
      p.rotation.z = Math.PI / 2;
    }
    return { group: g, w: 2.4, d: 0.2, h: 0.8, solid: false, top: false };
  },
  stairs(rng, M) {
    // A stair run going up to the ceiling and blocked off: the way up is gone.
    const g = new THREE.Group();
    const steps = 8;
    for (let i = 0; i < steps; i++) {
      const h = 0.22 * (i + 1);
      add(g, B(1.4, h, 0.3), M.concrete, 0, h / 2, 1.05 - i * 0.3);
    }
    return { group: g, w: 1.4, d: 2.4, h: 1.76, solid: true, top: false };
  },
  stalls(rng, M) {
    const g = new THREE.Group();
    for (const x of [-0.9, 0, 0.9]) {
      add(g, B(0.04, 1.8, 1), M.moss, x - 0.45, 0.9, 0);
    }
    add(g, B(0.04, 1.8, 1), M.moss, 1.35, 0.9, 0);
    add(g, B(2.7, 0.5, 0.3), M.concrete, 0, 0.25, -0.3);
    return { group: g, w: 2.8, d: 1, h: 1.8, solid: true, top: false };
  },
  // The fuse box on the wall: a steel cabinet with a lever and a red lamp (the lamp goes dark when
  // the power is cut, see raid/hazards/live.js). Wall-mounted, so you can walk past it.
  fuseBox(rng, M) {
    const g = new THREE.Group();
    add(g, B(0.55, 0.75, 0.16), M.metal, 0, 1.45, 0);
    add(g, B(0.1, 0.3, 0.06), M.rust, -0.1, 1.45, 0.1);        // the lever
    const lamp = add(g, B(0.06, 0.06, 0.03), M.lampOn, 0.15, 1.65, 0.09);
    g.userData.lamp = lamp;
    return { group: g, w: 0.55, d: 0.16, h: 2, solid: false, top: false };
  },
};
