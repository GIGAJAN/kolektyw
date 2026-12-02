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

// Stove level 3, the smelting furnace: a steel collar and hood on top of the brick, rivets,
// an induction coil of copper wire round the chimney foot, and a thick black cable down to the floor.
function smeltingFurnace(stove) {
  const g = new THREE.Group();
  const top = 0.96;
  const steel = new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 0.5, metalness: 0.6 });
  const copper = new THREE.MeshStandardMaterial({ color: 0xc87533, roughness: 0.35, metalness: 0.85 });
  const cable = new THREE.MeshStandardMaterial({ color: 0x14160f, roughness: 0.8 });
  for (const z of [-0.37, 0.37]) addBox(g, 0.78, 0.07, 0.03, 0, 0.55, z, steel); // steel straps round the brick
  for (const y of [0.15, 0.75]) addBox(g, 0.03, 0.06, 0.78, 0.36, y, 0, steel); // front straps (clear of the hatch)
  for (const x of [-0.3, 0, 0.3]) addBox(g, 0.04, 0.04, 0.04, x, 0.55, 0.39, iron); // rivets
  const hood = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.36, 0.22, 4, 1), steel); // square hood
  hood.rotation.y = Math.PI / 4;
  hood.position.set(0, top + 0.17, 0);
  hood.castShadow = true;
  g.add(hood);
  const coil = new THREE.Mesh(new THREE.TorusGeometry(0.13, 0.018, 6, 18), copper);
  coil.rotation.x = Math.PI / 2;
  coil.position.set(0, top + 0.4, 0);
  g.add(coil);
  const coil2 = coil.clone();
  coil2.position.y += 0.07;
  g.add(coil2);
  addBox(g, 0.03, 0.9, 0.03, -0.1, 0.45, 0.4, cable); // cable down the side
  addBox(g, 0.35, 0.03, 0.03, -0.1, 0.02, 0.5, cable); // along the floor to the generator
  stove.add(g);
}

// Bench level 3, the motorised stripper: a guard-green motor box with two steel feed rollers and a black cable.
function motorStripper(bench) {
  const H = 0.86;
  const g = new THREE.Group();
  g.position.set(0.4, H, -0.05);
  const green = new THREE.MeshStandardMaterial({ color: 0x4a4f3f, roughness: 0.8 });
  const cable = new THREE.MeshStandardMaterial({ color: 0x14160f, roughness: 0.8 });
  addBox(g, 0.34, 0.2, 0.26, 0, 0.1, 0, green); // motor housing
  addBox(g, 0.1, 0.14, 0.1, -0.2, 0.07, 0, iron); // gearbox
  for (const y of [0.22, 0.28]) {
    const roller = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.2, 10), iron);
    roller.rotation.x = Math.PI / 2;
    roller.position.set(0.1, y, 0);
    g.add(roller);
  }
  addBox(g, 0.02, 0.05, 0.02, 0.1, 0.22, 0.14, brick); // red start lever
  addBox(g, 0.03, 0.9, 0.03, 0.24, -0.43, 0.29, cable); // cable down the table leg
  bench.add(g);
}

// Electronics bench level 2: a coil of solder wire and a flux tin next to the board.
function solderingKit(bench) {
  const g = new THREE.Group();
  g.position.set(-0.42, 0.84, 0.2); // bench model's own table height
  const grey = new THREE.MeshStandardMaterial({ color: 0x8f8d84, roughness: 0.5, metalness: 0.6 });
  const spool = new THREE.Mesh(new THREE.TorusGeometry(0.04, 0.014, 6, 14), grey);
  spool.rotation.x = Math.PI / 2;
  spool.position.set(0.1, 0.02, 0);
  g.add(spool);
  addBox(g, 0.07, 0.03, 0.07, -0.05, 0.015, 0.02, iron);
  bench.add(g);
}

// Electronics bench level 3, the full repair bench: a hot-air station (green box with a warm
// display, hose and nozzle) and a second small lamp's worth of tidy tools.
function repairStation(bench) {
  const g = new THREE.Group();
  g.position.set(0.0, 0.84, -0.12);
  const green = new THREE.MeshStandardMaterial({ color: 0x4a4f3f, roughness: 0.8 });
  const display = new THREE.MeshBasicMaterial({ color: 0xffe3a8 });
  addBox(g, 0.22, 0.12, 0.16, 0.12, 0.06, 0, green);
  addBox(g, 0.07, 0.03, 0.005, 0.12, 0.08, 0.083, display);
  const knob = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.014, 0.015, 8), iron);
  knob.rotation.x = Math.PI / 2;
  knob.position.set(0.19, 0.04, 0.085);
  g.add(knob);
  const hose = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.008, 0.28, 6), iron);
  hose.rotation.z = Math.PI / 2 - 0.2;
  hose.position.set(-0.08, 0.04, 0.06);
  g.add(hose);
  bench.add(g);
}

// Chemical lab level 2: glass flasks and a beaker (pale glass) on the table, and a little spirit burner.
function glassSet(lab) {
  const g = new THREE.Group();
  g.position.set(0.1, 0.84, -0.15);
  const glass = new THREE.MeshStandardMaterial({ color: 0xc8d6e8, transparent: true, opacity: 0.35, roughness: 0.1 });
  const liquid = new THREE.MeshStandardMaterial({ color: 0x8a9174, transparent: true, opacity: 0.7, roughness: 0.3 });
  const flask = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.09, 0.2, 14), glass);
  flask.position.set(0, 0.1, 0);
  g.add(flask);
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 0.1, 10), glass);
  neck.position.set(0, 0.25, 0);
  g.add(neck);
  const fill = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.088, 0.07, 14), liquid);
  fill.position.set(0, 0.04, 0);
  g.add(fill);
  const beaker = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.12, 12), glass);
  beaker.position.set(0.22, 0.06, 0.05);
  g.add(beaker);
  addBox(g, 0.1, 0.05, 0.1, -0.2, 0.025, 0, iron); // burner stand
  lab.add(g);
}

// Chemical lab level 3, the fume hood: a steel cabinet with a glass front over the tubs, an extractor
// fan on top with a duct up to the ceiling, a warm lamp inside and a thick black cable to the floor.
function fumeHood(lab) {
  const g = new THREE.Group();
  const H = 0.84;
  const steel = new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 0.5, metalness: 0.6 });
  const green = new THREE.MeshStandardMaterial({ color: 0x4a4f3f, roughness: 0.8 });
  const glass = new THREE.MeshStandardMaterial({ color: 0xc8d6e8, transparent: true, opacity: 0.18, roughness: 0.1 });
  const cable = new THREE.MeshStandardMaterial({ color: 0x14160f, roughness: 0.8 });
  addBox(g, 1.24, 0.04, 0.56, 0, H + 1.02, 0, green); // roof
  for (const x of [-0.6, 0.6]) addBox(g, 0.04, 1.0, 0.56, x, H + 0.5, 0, green); // sides
  addBox(g, 1.2, 1.0, 0.03, 0, H + 0.5, -0.28, green); // back panel
  addBox(g, 1.16, 0.7, 0.012, 0, H + 0.62, 0.285, glass); // sliding glass front, half open
  const duct = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.1, 0.4, 12), steel);
  duct.position.set(0.3, H + 1.25, 0);
  g.add(duct);
  const fan = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, 0.05, 12), steel);
  fan.position.set(0.3, H + 1.07, 0);
  g.add(fan);
  const lamp = new THREE.PointLight(0xffe3a8, 1.2, 2.2, 1.6);
  lamp.position.set(0, H + 0.85, 0.05);
  g.add(lamp);
  addBox(g, 0.03, 0.9, 0.03, 0.55, 0.45, -0.25, cable); // cable down the back leg
  lab.add(g);
}

const APPLY = [
  { station: 'stove', level: 2, target: (v) => v.stove.object, build: brickStove },
  { station: 'strippingBench', level: 2, target: (v) => v.bench.object, build: cableStripper },
  { station: 'stove', level: 3, target: (v) => v.stove.object, build: smeltingFurnace },
  { station: 'strippingBench', level: 3, target: (v) => v.bench.object, build: motorStripper },
  { station: 'electronicsBench', level: 2, target: (v) => v.electronics.object, build: solderingKit },
  { station: 'electronicsBench', level: 3, target: (v) => v.electronics.object, build: repairStation },
  { station: 'chemLab', level: 2, target: (v) => v.lab.object, build: glassSet },
  { station: 'chemLab', level: 3, target: (v) => v.lab.object, build: fumeHood },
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
