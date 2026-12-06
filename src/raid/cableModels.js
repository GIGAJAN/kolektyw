// Simple 3D shapes for each cable type from data/items.js.
// Each call makes its own materials, so highlighting one cable doesn't light up the others.
import * as THREE from 'three';
import { ITEMS } from '../data/items.js';

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...extra });

function coil(color, thickness, loops = 3) {
  const g = new THREE.Group();
  const m = mat(color);
  for (let i = 0; i < loops; i++) {
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.2 + i * 0.015, thickness, 6, 28), m);
    ring.rotation.x = Math.PI / 2;
    ring.position.set(i * 0.02, thickness + i * thickness * 1.6, i * 0.015);
    g.add(ring);
  }
  return g;
}

// A straight piece of cable lying on the floor, with the metal showing at both ends.
function straight(length, radius, sheath, core) {
  const g = new THREE.Group();
  const body = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius, length, 12), mat(sheath));
  body.rotation.z = Math.PI / 2;
  body.position.y = radius;
  g.add(body);
  for (const side of [-1, 1]) {
    const end = new THREE.Mesh(
      new THREE.CylinderGeometry(radius * 0.7, radius * 0.7, 0.02, 12),
      mat(core, { metalness: 0.7, roughness: 0.4 })
    );
    end.rotation.z = Math.PI / 2;
    end.position.set(side * (length / 2 + 0.01), radius, 0);
    end.userData.coreColor = core; // revealCore() shows this colour after inspecting
    g.add(end);
  }
  return g;
}

const MODELS = {
  extension_cord: () => {
    const g = coil(0xd9792b, 0.018);
    const plug = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.04, 0.05), mat(0xe8e4d8));
    plug.position.set(0.26, 0.02, 0.05);
    g.add(plug);
    return g;
  },
  telephone_cable: () => {
    const g = new THREE.Group();
    for (let i = 0; i < 6; i++) {
      const strand = straight(1.2, 0.022, 0x7d8086, 0xc87533);
      strand.position.set(0, (i % 2) * 0.035, (i - 2.5) * 0.04);
      g.add(strand);
    }
    return g;
  },
  power_cable_copper: () => straight(1.6, 0.05, 0x1c1c1c, 0xc87533),
  power_cable_aluminium: () => straight(1.6, 0.05, 0x1c1c1c, 0xb8bcc0),
  coax_cable: () => coil(0xe6e3d6, 0.012, 4),
  lead_sheathed_cable: () => straight(1.4, 0.075, 0x55585a, 0xc87533),
  motor_winding: () => {
    const g = new THREE.Group();
    const copper = new THREE.Mesh(
      new THREE.CylinderGeometry(0.15, 0.15, 0.22, 20),
      mat(0xb8662e, { metalness: 0.7, roughness: 0.35 })
    );
    copper.position.y = 0.11;
    const core = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.07, 0.26, 12), mat(0x6d7072, { metalness: 0.6 }));
    core.position.y = 0.13;
    g.add(copper, core);
    return g;
  },
  catenary_wire: () => straight(2.2, 0.02, 0xb8662e, 0xd98a4a),
};

export function createCableModel(itemId) {
  const make = MODELS[itemId];
  if (!make) throw new Error(`No 3D model for item: ${itemId}`);
  return finishCableModel(make(), itemId);
}

// Shared by the coil models above and the runs along walls (cableRuns.js): item id, a roomy hit box, taped ends.
export function finishCableModel(model, itemId) {
  model.userData.itemId = itemId;

  // Invisible box around the cable, a bit bigger than it, so you can aim at
  // the middle of a coil (or just near a thin wire) and still grab it.
  const bounds = new THREE.Box3().setFromObject(model).expandByScalar(0.06);
  const size = bounds.getSize(new THREE.Vector3());
  const hitBox = new THREE.Mesh(
    new THREE.BoxGeometry(size.x, size.y, size.z),
    new THREE.MeshBasicMaterial({ visible: false })
  );
  bounds.getCenter(hitBox.position);
  model.add(hitBox);

  // Look-alike cables (see looksLike in items.js) have taped-up ends, so you
  // can't see the metal until you cut one open with F.
  if (ITEMS[itemId].looksLike) {
    model.traverse((o) => {
      if (o.userData.coreColor !== undefined) {
        o.material.color.set(0x161616);
        o.material.metalness = 0;
        o.material.roughness = 0.9;
      }
    });
  }
  return model;
}

// After inspecting: the cut ends show the real metal (copper orange, aluminium silver).
export function revealCore(model) {
  model.userData.inspected = true;
  model.traverse((o) => {
    if (o.userData.coreColor !== undefined) {
      o.material.color.set(o.userData.coreColor);
      o.material.metalness = 0.7;
      o.material.roughness = 0.4;
    }
  });
}
