// The guard's dog. Boxes and cylinders only, like everything else.
// He is old, lean and his ribs show. One ear stands, one is folded.
// The dog is not decoration: his nose does not need line of sight, which is why
// hiding behind a crate stops the man but not the dog.

import * as THREE from 'three';
import { GUARD_COLORS as C } from '../data/guards.js';

const materials = new Map();
function mat(color) {
  if (!materials.has(color)) {
    materials.set(color, new THREE.MeshLambertMaterial({ color, flatShading: true }));
  }
  return materials.get(color);
}

function box(w, h, d, color) {
  return new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat(color));
}

function leg(x, z, len) {
  const pivot = new THREE.Group();
  pivot.position.set(x, 0.36, z);
  const m = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.028, len, 6), mat(C.dog));
  m.position.y = -len / 2;
  pivot.add(m);
  const paw = box(0.07, 0.05, 0.10, C.boots);
  paw.position.set(0, -len - 0.01, -0.01);
  pivot.add(paw);
  return pivot;
}

export function createDog() {
  const dog = new THREE.Group();
  const body = new THREE.Group();
  dog.add(body);

  const trunk = box(0.24, 0.24, 0.62, C.dog);
  trunk.position.y = 0.48;
  body.add(trunk);

  // Ribs: thin strips a shade darker. Cheap, and they tell you he is not fed.
  for (const side of [-1, 1]) {
    for (let i = 0; i < 3; i++) {
      const rib = box(0.015, 0.17, 0.035, C.dogMuzzle);
      rib.position.set(side * 0.123, 0.47, -0.10 + i * 0.09);
      body.add(rib);
    }
  }

  const haunch = new THREE.Mesh(new THREE.SphereGeometry(0.15, 8, 6), mat(C.dog));
  haunch.position.set(0, 0.47, 0.26);
  haunch.scale.set(0.85, 1, 0.9);
  body.add(haunch);

  const legs = [
    leg(-0.095, -0.22, 0.32),
    leg(0.095, -0.22, 0.32),
    leg(-0.095, 0.24, 0.32),
    leg(0.095, 0.24, 0.32),
  ];
  legs.forEach((l) => body.add(l));

  // Head on its own pivot: it drops to sniff and comes up to bark, and that is the
  // player's warning that the dog has your scent before the man knows anything.
  const headPivot = new THREE.Group();
  headPivot.position.set(0, 0.54, -0.30);
  const neck = box(0.15, 0.15, 0.16, C.dog);
  neck.position.z = 0.04;
  headPivot.add(neck);
  const head = box(0.19, 0.17, 0.20, C.dog);
  head.position.set(0, 0.015, -0.11);
  headPivot.add(head);
  const muzzle = box(0.10, 0.09, 0.17, C.dogMuzzle);
  muzzle.position.set(0, -0.035, -0.26);
  headPivot.add(muzzle);
  const nose = box(0.05, 0.04, 0.03, C.boots);
  nose.position.set(0, -0.02, -0.35);
  headPivot.add(nose);
  for (const side of [-1, 1]) {
    const eye = box(0.025, 0.025, 0.02, C.boots);
    eye.position.set(side * 0.062, 0.045, -0.20);
    headPivot.add(eye);
  }
  // One ear up, one folded over.
  const earUp = new THREE.Mesh(new THREE.ConeGeometry(0.045, 0.12, 5), mat(C.dog));
  earUp.position.set(-0.07, 0.13, -0.07);
  earUp.rotation.z = 0.18;
  headPivot.add(earUp);
  const earDown = box(0.04, 0.11, 0.06, C.dog);
  earDown.position.set(0.075, 0.09, -0.07);
  earDown.rotation.z = -0.75;
  headPivot.add(earDown);

  const collar = new THREE.Mesh(new THREE.CylinderGeometry(0.085, 0.085, 0.035, 8), mat(C.belt));
  collar.rotation.x = Math.PI / 2;
  collar.position.set(0, 0.0, 0.06);
  headPivot.add(collar);
  const ring = box(0.03, 0.03, 0.012, C.brass);
  ring.position.set(0, -0.08, 0.06);
  headPivot.add(ring);

  body.add(headPivot);

  const tailPivot = new THREE.Group();
  tailPivot.position.set(0, 0.52, 0.32);
  tailPivot.rotation.x = -0.9;                       // carried low. He is not a happy dog
  const tail = new THREE.Mesh(new THREE.CylinderGeometry(0.022, 0.012, 0.30, 6), mat(C.dog));
  tail.position.y = 0.15;
  tailPivot.add(tail);
  body.add(tailPivot);

  dog.userData = {
    parts: { body, legs, headPivot, tailPivot },
    phase: Math.random() * 6.28,
  };
  return dog;
}

// mode: 'idle' | 'walk' | 'sniff' | 'run' | 'bark' | 'lie'
export function animateDog(dog, dt, mode) {
  const u = dog.userData;
  const p = u.parts;
  const speed = mode === 'run' ? 11 : mode === 'walk' ? 5.5 : mode === 'sniff' ? 3 : 0;
  u.phase += dt * speed;
  u.breath = (u.breath ?? 0) + dt;
  const s = Math.sin(u.phase);
  p.body.position.set(0, 0, 0);

  // Diagonal pairs, like a real trot.
  p.legs[0].rotation.x = s * (mode === 'run' ? 0.85 : 0.45);
  p.legs[3].rotation.x = s * (mode === 'run' ? 0.85 : 0.45);
  p.legs[1].rotation.x = -s * (mode === 'run' ? 0.85 : 0.45);
  p.legs[2].rotation.x = -s * (mode === 'run' ? 0.85 : 0.45);

  if (mode === 'sniff') {
    p.headPivot.rotation.x = 0.55;                   // nose to the ground
    p.headPivot.rotation.y = Math.sin(u.phase * 0.8) * 0.45;
    p.tailPivot.rotation.z = Math.sin(u.phase * 1.4) * 0.25;
  } else if (mode === 'bark') {
    p.headPivot.rotation.x = -0.35 + Math.abs(Math.sin(u.phase * 4)) * 0.2;
    p.headPivot.rotation.y = 0;
    p.body.position.z = Math.abs(Math.sin(u.phase * 4)) * 0.05;
  } else if (mode === 'lie') {
    // Lying down: front legs stretched forward, back legs tucked, chin low, slow breathing.
    p.body.position.y = -0.27 + Math.sin(u.breath * 1.4) * 0.006;
    p.legs[0].rotation.x = p.legs[1].rotation.x = 1.45;
    p.legs[2].rotation.x = p.legs[3].rotation.x = -1.45;
    p.headPivot.rotation.x = 0.32;
    p.headPivot.rotation.y = 0.15;
    p.tailPivot.rotation.z = 0;
  } else if (mode === 'run') {
    p.headPivot.rotation.x = -0.1;
    p.headPivot.rotation.y = 0;
    p.body.position.y = Math.abs(s) * 0.05;
    p.tailPivot.rotation.z = 0;
  } else {
    p.headPivot.rotation.x = 0.05;
    p.headPivot.rotation.y = 0;
    p.body.position.y = 0;
    p.body.position.z = 0;
  }
}
