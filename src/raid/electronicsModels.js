// Simple 3D shapes for the electronics you can find on a raid (kind 'electronics'
// in src/data/items.js): a tube TV, a valve radio, circuit boards, a fridge and a
// relay block. Boxes and cylinders only. Heavy things are big and sit flat on the
// floor; small ones lie on their side. Each call makes its own materials, so
// highlighting one piece doesn't light up the others (same rule as cableModels.js).
import * as THREE from 'three';

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.85, emissive: 0x000000, ...extra });

// A box standing on y0, centred on x/z.
function addBox(g, w, h, d, material, x = 0, y0 = 0, z = 0) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), material);
  m.position.set(x, y0 + h / 2, z);
  g.add(m);
  return m;
}

// Fridge-white is dirty, yellowed: palette concrete / paper tones, no bright white.
const MODELS = {
  // Cathode-ray TV: deep wooden-grey case, bulging back, dark glass screen, two knobs.
  old_tv: () => {
    const g = new THREE.Group();
    const caseMat = mat(0x5a4632);
    addBox(g, 0.62, 0.48, 0.45, caseMat, 0, 0, 0);
    addBox(g, 0.4, 0.3, 0.3, mat(0x2b2d27), 0, 0.08, -0.33); // the tube's tail
    addBox(g, 0.46, 0.34, 0.02, mat(0x14160f, { roughness: 0.3, metalness: 0.2 }), -0.05, 0.07, 0.235); // screen
    for (const dy of [0.12, 0.28]) {
      const knob = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.03, 8), mat(0xe8dfc8));
      knob.rotation.x = Math.PI / 2;
      knob.position.set(0.25, dy, 0.235);
      g.add(knob);
    }
    return g;
  },
  // Valve radio: small wooden box, cream dial, a speaker cloth.
  old_radio: () => {
    const g = new THREE.Group();
    addBox(g, 0.36, 0.22, 0.16, mat(0x5a4632));
    addBox(g, 0.12, 0.1, 0.01, mat(0xe8dfc8), 0.1, 0.07, 0.085); // dial
    addBox(g, 0.14, 0.14, 0.01, mat(0x2b2d27), -0.08, 0.04, 0.085); // speaker cloth
    const knob = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.018, 0.03, 8), mat(0x8a4a35));
    knob.rotation.x = Math.PI / 2;
    knob.position.set(0.1, 0.03, 0.095);
    g.add(knob);
    return g;
  },
  // Plain PCB: green board with a few black chips and a copper-coloured trace.
  circuit_board: () => {
    const g = new THREE.Group();
    addBox(g, 0.26, 0.015, 0.18, mat(0x3d5a3a), 0, 0, 0);
    const chip = mat(0x14160f);
    for (const [x, z] of [[-0.06, -0.03], [0.04, 0.03], [0.08, -0.05]]) addBox(g, 0.05, 0.015, 0.03, chip, x, 0.015, z);
    addBox(g, 0.2, 0.002, 0.012, mat(0xc87533, { metalness: 0.6 }), 0, 0.015, 0.07);
    return g;
  },
  // Military board: darker green, bigger, a brass connector along one edge and a faded stencil.
  military_board: () => {
    const g = new THREE.Group();
    addBox(g, 0.34, 0.02, 0.24, mat(0x2f4a2e));
    addBox(g, 0.3, 0.025, 0.04, mat(0xe0b25a, { metalness: 0.8, roughness: 0.4 }), 0, 0, 0.14); // connector
    addBox(g, 0.1, 0.002, 0.06, mat(0xe8dfc8), -0.08, 0.02, -0.04); // stencil patch
    const chip = mat(0x14160f);
    for (const [x, z] of [[0.04, -0.05], [0.1, 0.02], [-0.05, 0.04], [0.0, 0.0]]) addBox(g, 0.06, 0.02, 0.04, chip, x, 0.02, z);
    return g;
  },
  // Fridge: a dull cream box lying on its back, handle and rusty feet showing. Heavy and awkward.
  old_fridge: () => {
    const g = new THREE.Group();
    addBox(g, 0.6, 0.6, 1.4, mat(0xcdb98a, { roughness: 0.9 }), 0, 0, 0); // lying down
    addBox(g, 0.04, 0.04, 0.5, mat(0x5f5d56), 0.0, 0.6, 0.1); // handle on the upper face
    addBox(g, 0.5, 0.08, 0.12, mat(0x5a3a26), 0, 0.0, -0.76); // rusty compressor box at the end
    return g;
  },
  // Relay block: a small dark steel box with a clear lid and silver contacts.
  relay_silver: () => {
    const g = new THREE.Group();
    addBox(g, 0.14, 0.1, 0.1, mat(0x2b2d27, { metalness: 0.4 }));
    addBox(g, 0.1, 0.03, 0.07, mat(0x8f8d84, { transparent: true, opacity: 0.6 }), 0, 0.1, 0);
    for (const x of [-0.04, 0, 0.04]) addBox(g, 0.01, 0.04, 0.01, mat(0xa7adaf, { metalness: 0.9, roughness: 0.3 }), x, 0.1, 0);
    return g;
  },
};

export function createElectronicsModel(itemId) {
  const make = MODELS[itemId];
  if (!make) throw new Error(`No 3D model for electronics: ${itemId}`);
  const model = make();
  model.userData.itemId = itemId;
  // Invisible aim box, a bit bigger than the thing (small boards are hard to hit otherwise).
  const bounds = new THREE.Box3().setFromObject(model).expandByScalar(0.08);
  const size = bounds.getSize(new THREE.Vector3());
  const hit = new THREE.Mesh(new THREE.BoxGeometry(size.x, size.y, size.z), new THREE.MeshBasicMaterial({ visible: false }));
  bounds.getCenter(hit.position);
  model.add(hit);
  return model;
}
