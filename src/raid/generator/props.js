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
    brick: m(0x8a4a35), copper: m(0xc87533, { roughness: 0.5, metalness: 0.4 }), tile: m(0x7f8a82), screen: m(0x14160f), concrete: m(0x8f8d84), moss: m(0x8a9174), rust: m(0x5a3a26),
    wood: m(0x5a4632), metal: m(0x3e443f, { roughness: 0.6, metalness: 0.5 }),
    straw: m(extra.straw ?? 0x7a6c44), coat: m(0x4a4f3f),
    greenLamp: m(0x3d5a3a, { emissive: 0x3d5a3a, emissiveIntensity: 0.9 }),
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

// What you aim at (an invisible box over the front), where your eyes are inside, and where you step out.
function hideSpot(g, w, h, d, text) {
  const hit = new THREE.Mesh(B(w, h - 0.1, 0.1), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.set(0, h / 2, d / 2 + 0.05);
  g.add(hit);
  return { hit, inside: new THREE.Vector3(0, 1.6, 0), out: new THREE.Vector3(0, 0, d / 2 + 0.6), text };
}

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
    // It climbs along the wall (not out into the room), so a narrow stairwell stays passable.
    const g = new THREE.Group();
    const steps = 8;
    for (let i = 0; i < steps; i++) {
      const h = 0.22 * (i + 1);
      add(g, B(0.3, h, 1.4), M.concrete, -1.05 + i * 0.3, h / 2, 0);
    }
    return { group: g, w: 2.4, d: 1.4, h: 1.76, solid: true, top: false };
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

  // ---- Panel block ----
  fridge(rng, M) {
    const g = new THREE.Group();
    add(g, B(0.65, 1.55, 0.65), M.concrete, 0, 0.775, 0);
    add(g, B(0.65, 0.03, 0.02), M.metal, 0, 1.05, 0.33); // seam between the two doors
    add(g, B(0.03, 0.4, 0.04), M.metal, 0.25, 1.3, 0.34);
    return { group: g, w: 0.65, d: 0.65, h: 1.55, solid: true, top: false };
  },
  tv(rng, M) {
    // An old tube TV on a wooden stand.
    const g = new THREE.Group();
    add(g, B(0.7, 0.5, 0.45), M.wood, 0, 0.25, 0);
    add(g, B(0.62, 0.48, 0.5), M.metal, 0, 0.74, 0);
    add(g, B(0.46, 0.34, 0.02), M.screen, -0.04, 0.74, 0.26);
    return { group: g, w: 0.7, d: 0.5, h: 0.98, solid: true, top: false };
  },
  radio(rng, M) {
    const g = new THREE.Group();
    add(g, B(0.7, 0.04, 0.4), M.wood, 0, 0.7, 0);
    for (const x of [-0.3, 0.3]) add(g, B(0.04, 0.7, 0.36), M.wood, x, 0.35, 0);
    add(g, B(0.4, 0.22, 0.2), M.coat, 0, 0.83, 0);
    add(g, B(0.1, 0.1, 0.02), M.concrete, -0.1, 0.83, 0.11);
    return { group: g, w: 0.7, d: 0.4, h: 0.95, solid: true, top: false };
  },
  // You can hide in a wardrobe (#152, src/raid/hiding.js): hide = where you stand inside and step out.
  wardrobe(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.2, 1.9, 0.55), M.wood, 0, 0.95, 0);
    add(g, B(0.02, 1.7, 0.02), M.metal, 0, 0.95, 0.28);
    return { group: g, w: 1.2, d: 0.55, h: 1.9, solid: true, top: false, hide: hideSpot(g, 1.2, 1.9, 0.55, 'Schowaj się w szafie') };
  },
  // A tall steel locker with vent slits at the top: a hiding place in offices and bunkers (#152).
  locker(rng, M) {
    const g = new THREE.Group();
    add(g, B(0.6, 1.95, 0.5), M.metal, 0, 0.975, 0);
    for (let i = 0; i < 4; i++) add(g, B(0.36, 0.015, 0.01), M.screen, 0, 1.6 + i * 0.05, 0.255); // vents
    add(g, B(0.03, 0.14, 0.04), M.concrete, 0.22, 1.05, 0.26); // handle
    return { group: g, w: 0.6, d: 0.5, h: 1.95, solid: true, top: false, hide: hideSpot(g, 0.6, 1.95, 0.5, 'Schowaj się w szafce') };
  },
  bathtub(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.7, 0.55, 0.75), M.tile, 0, 0.275, 0);
    add(g, B(1.5, 0.04, 0.55), M.screen, 0, 0.56, 0);
    return { group: g, w: 1.7, d: 0.75, h: 0.55, solid: true, top: false };
  },
  // Wiring pulled out of the wall: cables hanging from a gash, a loop on the floor.
  wiring(rng, M) {
    const g = new THREE.Group();
    for (let i = 0; i < 3; i++) {
      const len = rng.range(0.8, 1.6);
      add(g, new THREE.CylinderGeometry(0.015, 0.015, len, 5), i === 1 ? M.copper : M.rust, (i - 1) * 0.12, 2.2 - len / 2, 0.02);
    }
    add(g, B(0.6, 0.35, 0.03), M.concrete, 0, 2.25, -0.04); // the hole in the plaster
    return { group: g, w: 0.6, d: 0.1, h: 2.4, solid: false, top: false };
  },
  // A neighbour's door: you can't open it, but they can hear you through it.
  residentDoor(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.0, 2.1, 0.1), M.wood, 0, 1.05, 0);
    add(g, B(0.12, 0.08, 0.02), M.straw, 0, 1.6, 0.06); // number plate
    add(g, B(0.03, 0.03, 0.02), M.metal, 0, 1.85, 0.06); // peephole
    add(g, B(0.2, 0.01, 0.4), M.coat, 0, 0.02, 0.35); // doormat
    return { group: g, w: 1.0, d: 0.12, h: 2.1, solid: true, top: false, tag: 'resident' };
  },

  // ---- Telephone exchange ----
  // Cable tray at head height, stuffed with thin cable.
  cableTray(rng, M) {
    const g = new THREE.Group();
    add(g, B(2.2, 0.06, 0.4), M.metal, 0, 2.0, 0);
    for (let i = 0; i < 6; i++) {
      add(g, B(2.1, 0.07, 0.07), i % 2 ? M.copper : M.rust, 0, 2.08, -0.15 + i * 0.06);
    }
    for (const x of [-0.9, 0.9]) add(g, B(0.04, 0.2, 0.3), M.metal, x, 1.9, 0);
    return { group: g, w: 2.2, d: 0.4, h: 0.0, solid: false, top: false };
  },
  drum(rng, M) {
    // A cable drum on its side with a bit of cable left on it.
    const g = new THREE.Group();
    add(g, new THREE.CylinderGeometry(0.45, 0.45, 0.08, 10), M.wood, 0, 0.45, -0.25).rotation.x = Math.PI / 2;
    add(g, new THREE.CylinderGeometry(0.45, 0.45, 0.08, 10), M.wood, 0, 0.45, 0.25).rotation.x = Math.PI / 2;
    add(g, new THREE.CylinderGeometry(0.3, 0.3, 0.42, 10), M.rust, 0, 0.45, 0).rotation.x = Math.PI / 2;
    return { group: g, w: 0.9, d: 0.6, h: 0.9, solid: true, top: false };
  },
  // One relay rack: a tall steel frame full of small dark relay boxes.
  rack(rng, M) {
    const g = new THREE.Group();
    add(g, B(0.9, 2.1, 0.5), M.metal, 0, 1.05, 0);
    for (let y = 0.3; y < 2; y += 0.3) add(g, B(0.78, 0.2, 0.04), M.screen, 0, y, 0.26);
    add(g, B(0.05, 1.9, 0.05), M.copper, 0.42, 1.0, 0.29); // loose wire down the front
    return { group: g, w: 0.9, d: 0.5, h: 2.1, solid: true, top: false };
  },
  // ---- Radar base ----
  // A control console: a low steel desk with a slanted panel of dark screens, dials and a green lamp.
  console(rng, M) {
    const g = new THREE.Group();
    add(g, B(1.8, 0.8, 0.7), M.metal, 0, 0.4, 0);
    const panel = add(g, B(1.7, 0.7, 0.08), M.metal, 0, 1.05, -0.12);
    panel.rotation.x = -0.35;
    for (const x of [-0.45, 0.45]) {
      const scr = add(g, B(0.5, 0.35, 0.03), M.screen, x, 1.1, -0.07);
      scr.rotation.x = -0.35;
    }
    add(g, B(0.04, 0.04, 0.03), M.greenLamp, 0.8, 1.2, -0.03);
    add(g, B(1.2, 0.04, 0.2), M.concrete, 0, 0.82, 0.2); // a keyboard strip of dull keys
    return { group: g, w: 1.8, d: 0.7, h: 1.4, solid: true, top: false };
  },
};
