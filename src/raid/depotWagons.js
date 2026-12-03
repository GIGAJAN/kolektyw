// Freight wagons standing on the depot track (#147): a closed rusty box on two
// wheel bogies, with a low gap underneath. Standing or crouching you walk round
// them; lying down (V) you crawl under, between the bogies, and in their shadow
// a guard walks right past. Their sides block his eyes like the crates do.
// The ladder at one end is for climbing up later (#148).
import * as THREE from 'three';

const LENGTH = 10, WIDTH = 2.8, FLOOR = 0.85, ROOF = 3.6; // metres; FLOOR = the gap you crawl through
const BOGIE = { length: 2.2, width: 2.4, from: 3.6 };     // the two wheel sets, this far from the middle

// Where the wagons stand (on the main track, x = 0), and how each is turned (0 or PI).
export const WAGONS = [
  { z: 7, turn: 0 },
  { z: -13, turn: Math.PI },
];

// Returns the boxes that block you and the guards' eyes, the ladders (src/raid/ladders.js)
// and the hiding spots inside (src/raid/hiding.js).
export function addWagons(scene) {
  const flat = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
  const rust = flat(0x5a3a26), steel = flat(0x2b2d27), wheelMat = flat(0x14160f), rib = flat(0x4a3f2e);
  const colliders = [], ladders = [], spots = [];
  for (const { z, turn } of WAGONS) {
    const w = new THREE.Group();
    w.userData.acoustic = 'metal'; // acoustics (#184)
    const part = (geo, mat, x, y, zz) => { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, zz); w.add(m); return m; };
    // The box: rusty plank sides with darker ribs, a slightly curved-looking roof slab, a sliding door outline.
    part(new THREE.BoxGeometry(WIDTH, ROOF - FLOOR - 0.25, LENGTH), rust, 0, (FLOOR + 0.15 + ROOF - 0.1) / 2, 0);
    part(new THREE.BoxGeometry(WIDTH + 0.1, 0.12, LENGTH + 0.1), steel, 0, ROOF - 0.04, 0);       // roof
    part(new THREE.BoxGeometry(WIDTH + 0.06, 0.22, LENGTH + 0.2), steel, 0, FLOOR + 0.06, 0);     // underframe
    for (let k = -4; k <= 4; k += 1) for (const s of [-1, 1]) {
      part(new THREE.BoxGeometry(0.04, ROOF - FLOOR - 0.3, 0.1), rib, s * (WIDTH / 2 + 0.02), (FLOOR + ROOF) / 2, k * 1.1);
    }
    for (const s of [-1, 1]) part(new THREE.BoxGeometry(0.03, 2.1, 2.4), steel, s * (WIDTH / 2 + 0.04), FLOOR + 1.2, 0); // door
    // Bogies: a dark frame and four wheels each, close to the rails.
    for (const end of [-1, 1]) {
      const bz = end * BOGIE.from;
      part(new THREE.BoxGeometry(BOGIE.width, 0.35, BOGIE.length), steel, 0, 0.55, bz);
      for (const wx of [-1.2, 1.2]) for (const dz of [-0.65, 0.65]) {
        const wheel = part(new THREE.CylinderGeometry(0.42, 0.42, 0.12, 12), wheelMat, wx, 0.42, bz + dz);
        wheel.rotation.z = Math.PI / 2;
      }
    }
    // Buffers and a ladder up one end.
    for (const end of [-1, 1]) for (const bx of [-0.9, 0.9]) {
      const buffer = part(new THREE.CylinderGeometry(0.14, 0.14, 0.4, 10), steel, bx, 1.05, end * (LENGTH / 2 + 0.25));
      buffer.rotation.x = Math.PI / 2;
    }
    // The rails go 0.7 m over the roof, so you have something to hold stepping on and off.
    for (const lx of [0.55, 1.05]) part(new THREE.BoxGeometry(0.05, ROOF + 0.1, 0.05), steel, lx, (ROOF + 0.7 + 0.6) / 2, LENGTH / 2 + 0.08);
    for (let y = 0.9; y < ROOF; y += 0.35) part(new THREE.BoxGeometry(0.55, 0.04, 0.04), steel, 0.8, y, LENGTH / 2 + 0.08);

    // Hiding inside (#152): the sliding door on each side is left ajar. Aim at it, F, and you're in.
    const hides = [];
    for (const s of [-1, 1]) {
      const doorHit = part(new THREE.BoxGeometry(0.3, 2.1, 2.4), new THREE.MeshBasicMaterial({ visible: false }), s * (WIDTH / 2 + 0.1), FLOOR + 1.2, 0);
      hides.push({ hit: doorHit, side: s });
    }
    // What you aim at to grab the ladder: an invisible box round it (thin rails are hard to hit).
    const hit = part(new THREE.BoxGeometry(0.8, ROOF + 0.4, 0.35), new THREE.MeshBasicMaterial({ visible: false }), 0.8, (ROOF + 0.4) / 2 + 0.3, LENGTH / 2 + 0.15);

    w.position.set(0, 0, z);
    w.rotation.y = turn;
    scene.add(w);
    w.updateMatrixWorld(true);
    ladders.push({
      hit,
      base: w.localToWorld(new THREE.Vector3(0.8, 0, LENGTH / 2 + 0.45)), // you on the rungs, just outside the end wall
      exit: w.localToWorld(new THREE.Vector3(0.8, 0, LENGTH / 2 - 0.7)),  // you on the roof
      top: ROOF,
    });
    for (const h of hides) spots.push({
      hit: h.hit, look: 'crack', text: 'Schowaj się w wagonie',
      inside: w.localToWorld(new THREE.Vector3(h.side * (WIDTH / 2 + 0.16), FLOOR + 1.55, 0)), // eyes at the gap of the sliding door
      out: w.localToWorld(new THREE.Vector3(h.side * (WIDTH / 2 + 0.6), 0, 0)),
    });

    // Solid parts: the box (from the underframe up) and the two bogies. The gap between is open.
    colliders.push(new THREE.Box3(new THREE.Vector3(-WIDTH / 2, FLOOR - 0.05, z - LENGTH / 2), new THREE.Vector3(WIDTH / 2, ROOF, z + LENGTH / 2)));
    for (const end of [-1, 1]) {
      const bz = z + end * BOGIE.from;
      colliders.push(new THREE.Box3(new THREE.Vector3(-BOGIE.width / 2 - 0.1, 0, bz - BOGIE.length / 2), new THREE.Vector3(BOGIE.width / 2 + 0.1, FLOOR - 0.05, bz + BOGIE.length / 2)));
    }
  }
  return { colliders, ladders, spots };
}
