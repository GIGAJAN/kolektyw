// The generator (#90): stands in the back-right corner once you buy it. Petrol (level 1) is a small
// frame with a fuel can and a pull cord; diesel (level 2) is a bigger guard-green block with a
// stack. A fuel sight tube on the side shows what is left; look at it and press E for the numbers.
// The fuel logic is in power.js, prices in src/data/upgrades.js.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { ROOM } from './room.js';
import { levelOf } from './upgrades.js';
import { fuelLeft, tankSize, isPowered } from './power.js';
import { createWorkUI } from './workUI.js';

const POS = { x: ROOM.w / 2 - 0.75, z: -ROOM.d / 2 + 0.55 };

// Builds the generator, adds it to `scene`, its collision box to `solids`.
// Returns { object, update(dt), reset() }. `.running` is true while it has fuel (the hum in cellarAudio).
export function createGenerator(scene, camera, isPlaying, solids = []) {
  const g = new THREE.Group();
  g.position.set(POS.x, 0, POS.z);
  g.rotation.y = 0.15;
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...extra });
  const green = mat(0x4a4f3f), steel = mat(0x2b2d27, { metalness: 0.6, roughness: 0.5 }), rust = mat(0x8a4a35), brass = mat(0xe0b25a, { metalness: 0.6, roughness: 0.4 });
  const add = (parent, geo, m, x, y, z) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  };
  const box = (parent, sx, sy, sz, m, x, y, z) => add(parent, new THREE.BoxGeometry(sx, sy, sz), m, x, y, z);

  // Level 1, petrol: tube frame on little feet, engine block, a rust-red fuel can on top, pull cord.
  const petrol = new THREE.Group();
  for (const x of [-0.3, 0.3]) for (const z of [-0.2, 0.2]) box(petrol, 0.04, 0.4, 0.04, steel, x, 0.2, z);
  box(petrol, 0.7, 0.04, 0.5, steel, 0, 0.38, 0);
  box(petrol, 0.5, 0.3, 0.4, green, -0.05, 0.55, 0);
  box(petrol, 0.22, 0.2, 0.3, rust, 0.22, 0.62, 0); // fuel can
  add(petrol, new THREE.CylinderGeometry(0.035, 0.035, 0.04, 8), steel, 0.22, 0.74, 0);
  box(petrol, 0.08, 0.08, 0.1, steel, -0.35, 0.55, 0.15); // pull-cord housing
  g.add(petrol);

  // Level 2, diesel: heavier closed block, a stack with a rain cap, and a thicker frame.
  const diesel = new THREE.Group();
  box(diesel, 0.95, 0.08, 0.6, steel, 0, 0.1, 0);
  box(diesel, 0.85, 0.55, 0.52, green, 0, 0.42, 0);
  box(diesel, 0.8, 0.05, 0.5, steel, 0, 0.72, 0);
  for (let i = 0; i < 4; i++) box(diesel, 0.04, 0.3, 0.012, steel, 0.12 + i * 0.07, 0.45, 0.27); // vents
  add(diesel, new THREE.CylinderGeometry(0.04, 0.04, 0.5, 8), steel, -0.3, 0.98, -0.15);
  add(diesel, new THREE.CylinderGeometry(0.07, 0.04, 0.03, 8), steel, -0.3, 1.24, -0.15);
  diesel.visible = false;
  g.add(diesel);

  // Fuel sight tube on the front-right of the block: a dark tube with a brass column of fuel in it.
  const gauge = new THREE.Group();
  gauge.position.set(0.36, 0.45, 0.28);
  box(gauge, 0.05, 0.3, 0.02, steel, 0, 0, 0);
  const fuelBar = box(gauge, 0.03, 0.28, 0.024, brass, 0, 0, 0.004);
  const lampMat = new THREE.MeshBasicMaterial({ color: 0x8a4a35 });
  add(gauge, new THREE.SphereGeometry(0.018, 8, 6), lampMat, 0, 0.2, 0.01); // green = has fuel, rust = empty
  g.add(gauge);

  const solid = new THREE.Mesh(new THREE.BoxGeometry(1.0, 1.0, 0.7), new THREE.MeshBasicMaterial({ visible: false }));
  solid.position.y = 0.5;
  g.add(solid);
  g.userData.solids = [solid];
  g.visible = false;
  scene.add(g);
  g.updateMatrixWorld(true);
  solids.push(solid);

  const ui = createWorkUI({ text: '#e8dfc8', border: '#8f8d84', fill: '#e0b25a' });
  const use = createInteraction(camera, g, {
    text: 'Sprawdź generator',
    maxDistance: 2.4,
    onUse() {
      if (levelOf('generator') < 1) return;
      const fuel = fuelLeft();
      const kind = levelOf('generator') >= 2 ? 'diesla' : 'benzynowy';
      ui.message(`Agregat ${kind}: ${fuel.toFixed(1)} / ${tankSize()} l paliwa.` +
        (isPowered() ? '' : ' Zbiornik pusty: maszyny elektryczne chodzą po staremu.'), isPowered() ? '#e8dfc8' : '#ff8a6a');
    },
  });

  let shown = -1;
  return {
    object: g,
    get running() { return isPowered(); },
    update() {
      const lvl = levelOf('generator');
      if (lvl !== shown) {
        shown = lvl;
        g.visible = lvl >= 1;
        petrol.visible = lvl === 1;
        diesel.visible = lvl >= 2;
        // Both versions carry the sight tube; the diesel one is bigger, so move it out.
        gauge.position.set(lvl >= 2 ? 0.46 : 0.36, lvl >= 2 ? 0.45 : 0.45, lvl >= 2 ? 0.27 : 0.2);
      }
      if (!g.visible) { use.reset(); return; }
      const share = tankSize() > 0 ? Math.max(0.02, fuelLeft() / tankSize()) : 0.02;
      fuelBar.scale.y = share;
      fuelBar.position.y = -0.14 + 0.14 * share;
      lampMat.color.set(isPowered() ? 0x9fdc7a : 0x8a4a35);
      if (isPlaying()) use.update(); else use.reset();
    },
    reset() { use.reset(); },
  };
}
