// A cable that RUNS along a surface instead of lying coiled on the floor (#288): along a wall on little
// brackets, out of a groove in the plaster, down an outside wall or a pole, out of a machine, over a heap
// of rubble, through a trench. Same items and bag weights as the coils (src/raid/cableModels.js).
//
// Local frame of the model: +X along the surface, +Y up, +Z out of the surface (wall kinds).
// The floor kinds (trench, rubble) lie in the X/Z plane. cableSpots.js turns and positions the model.
import * as THREE from 'three';
import { CABLE_SPOTS as C } from '../data/cableSpots.js';
import { finishCableModel } from './cableModels.js';

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.85, ...extra });
// Sheath colour, radius and the metal at the cut ends, as in cableModels.js (radii a bit thinner than the coils).
const STYLE = {
  extension_cord: { sheath: 0xd9792b, r: 0.016, core: 0xc87533 },
  telephone_cable: { sheath: 0x7d8086, r: 0.022, core: 0xc87533 },
  power_cable_copper: { sheath: 0x1c1c1c, r: 0.035, core: 0xc87533 },
  power_cable_aluminium: { sheath: 0x1c1c1c, r: 0.035, core: 0xb8bcc0 },
  coax_cable: { sheath: 0xe6e3d6, r: 0.016, core: 0xc87533 },
  lead_sheathed_cable: { sheath: 0x55585a, r: 0.055, core: 0xc87533 },
  catenary_wire: { sheath: 0xb8662e, r: 0.02, core: 0xd98a4a },
};
const CLIP = 0x2b2d27;     // little steel brackets
const GROOVE = 0x332c24;   // the dark channel cut in the plaster
const SOIL = 0x4a3f2e, DIRT = 0x332c24;
const RUBBLE = [0x5f5d56, 0x8f8d84, 0x332c24];

export const hasRunStyle = (itemId) => !!STYLE[itemId];

const P = (x, y, z) => new THREE.Vector3(x, y, z);
const UP = new THREE.Vector3(0, 1, 0);

// The route of the cable in the local frame. L: length along the surface (vertical kinds: the vertical drop).
function route(kind, L, h, mirror, r, peak) {
  const o = r + C.wallGap;       // centre of the cable off the surface
  const s = mirror ? -1 : 1;
  switch (kind) {
    case 'inWall': // pops out of the plaster at both ends, the middle lies in the groove
      return [P(-s * L / 2, h - 0.12, o + 0.05), P(-s * (L / 2 - 0.25), h, o * 0.9), P(s * (L / 2 - 0.25), h, o * 0.9), P(s * L / 2, h - 0.1, o + 0.05)];
    case 'facade': // along the eaves, then down the outside wall, the end flapping loose
      return [P(-s * 0.4, h + L, o), P(0, h + L, o), P(0, h, o), P(s * 0.12, h - 0.3, o + 0.06)];
    case 'overhead': // down a pole from the line above
      return [P(0, h + L, o), P(0, h, o), P(s * 0.1, h - 0.35, o + 0.14)];
    case 'trench': { // wriggles along the bottom of the furrow
      const pts = [];
      for (let x = -L / 2, i = 0; x <= L / 2 + 0.01; x += 0.35, i++) pts.push(P(x, r + 0.015, 0.05 * Math.sin(i * 1.3)));
      return pts;
    }
    case 'rubble': // climbs over the heap and comes out the other side
      return [P(-L / 2, r, 0), P(-L / 4, peak * 0.6, 0.05), P(0.1, peak, -0.02), P(L / 4, peak * 0.55, 0.06), P(L / 2, r, 0)];
    case 'machine': // out of the machine's side and down, with the plug end hanging
      return [P(-s * L / 2, h, o), P(s * L / 2, h, o), P(s * L / 2, h - 0.45, o + 0.04)];
    default: // wall: a straight run, the end drops down
      return [P(-s * L / 2, h, o), P(s * L / 2, h, o), P(s * L / 2, h - 0.55, o)];
  }
}

// Small deterministic random (so the heap looks the same for everyone in a multiplayer room).
function lcg(seed) {
  let s = (seed >>> 0) || 1;
  return () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296);
}

// spot: { kind, length, h (height above the floor), mirror, peak, decor, seed }
export function createRunModel(itemId, spot) {
  const st = STYLE[itemId];
  const { kind } = spot;
  const L = spot.length ?? C.runLength[itemId] ?? 1.7;
  const g = new THREE.Group();
  const rnd = lcg(spot.seed ?? 1);
  const sheath = mat(st.sheath);
  const pts = route(kind, L, spot.h ?? 1.2, !!spot.mirror, st.r, spot.peak ?? 0.22);

  // Setting: the groove in the plaster, the trench with its two soil banks, the heap of rubble.
  const decor = spot.decor !== false;
  if (kind === 'inWall') {
    const groove = new THREE.Mesh(new THREE.BoxGeometry(L - 0.4, 0.09, 0.035), mat(GROOVE));
    groove.position.set(0, spot.h ?? 1.2, 0.0175);
    g.add(groove);
  } else if (kind === 'trench') {
    const furrow = new THREE.Mesh(new THREE.BoxGeometry(L + 0.3, 0.02, 0.34), mat(DIRT));
    furrow.position.y = 0.01;
    g.add(furrow);
    for (const side of [-1, 1]) {
      const bank = new THREE.Mesh(new THREE.BoxGeometry(L + 0.4, 0.13, 0.2), mat(SOIL));
      bank.position.set(0, 0.065, side * 0.27);
      g.add(bank);
    }
  } else if (kind === 'rubble' && decor) {
    for (let i = 0; i < 7; i++) {
      const s = 0.14 + rnd() * 0.16;
      const chunk = new THREE.Mesh(new THREE.BoxGeometry(s * 1.5, s * 0.8, s), mat(RUBBLE[i % 3]));
      chunk.position.set((rnd() - 0.5) * L * 0.8, s * 0.7 + (1 - Math.abs(i - 3) / 4) * 0.1, (rnd() - 0.5) * 0.5);
      chunk.rotation.set(rnd() * 0.4, rnd() * Math.PI, rnd() * 0.4);
      g.add(chunk);
    }
  }

  // The cable itself: a chain of cylinders, a ball at every bend.
  const dir = new THREE.Vector3(), mid = new THREE.Vector3();
  for (let i = 0; i + 1 < pts.length; i++) {
    const a = pts[i], b = pts[i + 1];
    dir.subVectors(b, a);
    const len = dir.length();
    if (len < 1e-3) continue;
    const seg = new THREE.Mesh(new THREE.CylinderGeometry(st.r, st.r, len, 7), sheath);
    seg.position.copy(mid.addVectors(a, b).multiplyScalar(0.5));
    seg.quaternion.setFromUnitVectors(UP, dir.normalize());
    g.add(seg);
    if (i > 0) {
      const joint = new THREE.Mesh(new THREE.SphereGeometry(st.r, 7, 5), sheath);
      joint.position.copy(a);
      g.add(joint);
    }
  }

  // Bare metal at the two torn ends (revealCore in cableModels.js shows the real colour after R).
  for (const [p, q] of [[pts[0], pts[1]], [pts[pts.length - 1], pts[pts.length - 2]]]) {
    const out = new THREE.Vector3().subVectors(p, q).normalize();
    const end = new THREE.Mesh(new THREE.CylinderGeometry(st.r * 0.7, st.r * 0.7, 0.02, 8), mat(st.core, { metalness: 0.7, roughness: 0.4 }));
    end.position.copy(p).addScaledVector(out, 0.01);
    end.quaternion.setFromUnitVectors(UP, out);
    end.userData.coreColor = st.core;
    g.add(end);
  }

  // Brackets holding it to a wall (not in a groove, not on the ground).
  if (kind !== 'inWall' && kind !== 'trench' && kind !== 'rubble') {
    const along = new THREE.Vector3();
    for (let i = 0; i + 1 < pts.length; i++) {
      along.subVectors(pts[i + 1], pts[i]);
      const len = along.length(), n = Math.floor(len / C.clipEvery);
      for (let k = 0; k <= n; k++) {
        if (i > 0 && k === 0) continue;      // the bend already has one
        const t = n ? Math.min(1, (k + 0.5) / (n + 1)) : 0.5;
        const clip = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.05, st.r * 2 + 0.02), mat(CLIP));
        clip.position.copy(pts[i]).addScaledVector(along, t);
        clip.position.z = st.r + C.wallGap;
        clip.rotation.z = Math.atan2(along.y, along.x);
        g.add(clip);
      }
    }
  }
  // A plug at the end of an extension cord on a machine.
  if (kind === 'machine' && itemId === 'extension_cord') {
    const plug = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.05, 0.04), mat(0xe8e4d8));
    plug.position.copy(pts[pts.length - 1]).add(P(0, -0.04, 0));
    g.add(plug);
  }

  return finishCableModel(g, itemId);
}
