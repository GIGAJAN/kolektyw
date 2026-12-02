// What the upgrades look like in the cellar, plus the catalogue board on the
// wall that opens the shop. applyUpgradeVisuals() is safe to call any time
// (at start and after each purchase): it adds what's missing for the current level.
import * as THREE from 'three';
import { ROOM } from './room.js';
import { levelOf } from './upgrades.js';

const brick = new THREE.MeshStandardMaterial({ color: 0x8a4a35, roughness: 1 });
const soot = new THREE.MeshStandardMaterial({ color: 0x2b2725, roughness: 0.7 });
const iron = new THREE.MeshStandardMaterial({ color: 0x3c4146, roughness: 0.5, metalness: 0.7 });

function addBox(parent, sx, sy, sz, x, y, z, mat) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), mat);
  m.position.set(x, y, z);
  m.castShadow = m.receiveShadow = true;
  parent.add(m);
  return m;
}

// Stove level 2: the barrel gets bricked in (open at the front hatch) and a brick chimney.
function brickStove(stove) {
  const g = new THREE.Group();
  const top = 0.96; // just above the drum lid
  addBox(g, 0.06, top, 0.72, -0.34, top / 2, 0, brick); // back
  for (const z of [-0.34, 0.34]) addBox(g, 0.7, top, 0.06, 0, top / 2, z, brick); // sides
  addBox(g, 0.06, 0.16, 0.72, 0.33, 0.16, 0, brick); // front, below the hatch
  addBox(g, 0.06, 0.5, 0.72, 0.33, 0.71, 0, brick); // front, above the hatch
  addBox(g, 0.76, 0.06, 0.76, 0, top + 0.03, 0, soot); // soot-black slab on top
  addBox(g, 0.2, 1.1, 0.2, 0, top + 0.06 + 0.55, 0, brick); // chimney up to the ceiling pipe
  addBox(g, 0.26, 0.05, 0.26, 0, top + 1.18, 0, soot); // chimney cap
  stove.add(g);
}

// Bench level 2: a hand cable stripper (red-brick handles, iron jaws) lies by the knife.
function cableStripper(bench) {
  const H = 0.86;
  const g = new THREE.Group();
  g.position.set(0.05, H + 0.02, 0.2);
  g.rotation.y = -0.4;
  for (const z of [-0.025, 0.025]) {
    const handle = addBox(g, 0.16, 0.022, 0.026, -0.1, 0, z * 1.6, brick);
    handle.rotation.y = z * 2.5;
    addBox(g, 0.1, 0.014, 0.02, 0.06, 0, z * 0.6, iron);
  }
  addBox(g, 0.03, 0.03, 0.06, 0, 0.005, 0, iron); // pivot
  bench.add(g);
}

const APPLY = [
  { station: 'stove', level: 2, target: (v) => v.stove.object, build: brickStove },
  { station: 'strippingBench', level: 2, target: (v) => v.bench.object, build: cableStripper },
];

const applied = new WeakMap(); // object -> highest level already built on it

export function applyUpgradeVisuals(parts) {
  for (const u of APPLY) {
    const obj = u.target(parts);
    if (levelOf(u.station) >= u.level && (applied.get(obj) ?? 1) < u.level) {
      u.build(obj);
      applied.set(obj, u.level);
    }
  }
}

// A wooden notice board with pinned papers on the right wall: "Katalog ulepszeń".
export function createUpgradeBoard() {
  const g = new THREE.Group();
  g.position.set(ROOM.w / 2 - 0.04, 1.45, -3.3);
  g.rotation.y = -Math.PI / 2; // faces into the room
  const wood = new THREE.MeshStandardMaterial({ color: 0x5a4632, roughness: 0.9 });
  const paper = new THREE.MeshStandardMaterial({ color: 0xe8dfc8, roughness: 1 });
  addBox(g, 1.0, 0.7, 0.04, 0, 0, 0, wood);
  for (const [x, y, w, h, r] of [[-0.25, 0.1, 0.3, 0.38, 0.05], [0.12, 0.08, 0.28, 0.34, -0.04], [0.33, -0.15, 0.2, 0.24, 0.08], [-0.15, -0.2, 0.26, 0.16, -0.06]]) {
    const sheet = addBox(g, w, h, 0.01, x, y, 0.026, paper);
    sheet.rotation.z = r;
  }
  return g;
}
