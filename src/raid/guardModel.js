// The OKT railway guard, built from boxes and cylinders only — no model files.
// Two body variants, because at this polygon count "ruined by life" has to come from
// proportions, the face and the walk. See docs/NPC_RAILWAY_GUARD.md.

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

function at(mesh, x, y, z) {
  mesh.position.set(x, y, z);
  return mesh;
}

// Every number is in metres, so the guard stands next to a 1.7 m player correctly.
// Heads are deliberately a touch large for the body: it reads better at a distance and
// leaves room for a face you can actually see.
const VARIANTS = {
  // The swollen one: barrel torso wider than the hips, small-looking head, thin legs.
  kaban: {
    skin: C.skinSwollen, skinShade: C.skinSwollenShade,
    hipY: 0.78, legLen: 0.74, legR: 0.105, legSpread: 0.135,
    boot: [0.17, 0.12, 0.30],
    torso: [0.62, 0.68, 0.44], torsoY: 1.12,
    belly: 0.25, bellyY: 1.02, bellyZ: 0.17,
    armLen: 0.62, armR: 0.085, shoulderY: 1.40, shoulderX: 0.345,
    neckY: 1.49, neckR: 0.085, neckH: 0.10,
    headR: 0.158, headY: 1.64, headStretch: 1.0,
    capR: 0.172, capTilt: -0.13,
    hollow: false,
  },
  // The dried one: narrow, taller, coat hanging like on a hanger, cap too big.
  suchar: {
    skin: C.skinDried, skinShade: C.skinDriedShade,
    hipY: 0.86, legLen: 0.82, legR: 0.080, legSpread: 0.110,
    boot: [0.155, 0.11, 0.29],
    torso: [0.44, 0.74, 0.28], torsoY: 1.23,
    belly: 0, bellyY: 0, bellyZ: 0,
    armLen: 0.70, armR: 0.070, shoulderY: 1.54, shoulderX: 0.250,
    neckY: 1.63, neckR: 0.062, neckH: 0.14,
    headR: 0.136, headY: 1.80, headStretch: 1.24,
    capR: 0.186, capTilt: 0.08,
    hollow: true,
  },
};

// A limb that swings from its top end: the mesh hangs below an empty pivot, so
// rotating the pivot rotates the limb around the hip or shoulder, not its middle.
function limb(radius, length, color) {
  const pivot = new THREE.Group();
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius * 0.88, length, 8), mat(color));
  mesh.position.y = -length / 2;
  pivot.add(mesh);
  return pivot;
}

// --- the face -------------------------------------------------------------
// A drinker's face, spelled out in small flat shapes: a bulbous red nose, burst
// capillaries across the cheeks, heavy bags under narrow eyes, and days of stubble.
// Nothing here is subtle, because at 1.8 m away in fog subtle is invisible.
function buildFace(parent, v) {
  const R = v.headR;

  // Brow ridge, low and heavy, so the eyes read as half-shut rather than wide.
  parent.add(at(box(R * 1.36, R * 0.17, R * 0.34, v.skinShade), 0, R * 0.36, R * 0.74));
  for (const s of [-1, 1]) {
    parent.add(at(box(R * 0.44, R * 0.11, R * 0.16, C.stubble), s * R * 0.40, R * 0.29, R * 0.84));
    // Narrow eye, sunk under the ridge.
    parent.add(at(box(R * 0.24, R * 0.10, R * 0.08, C.eye), s * R * 0.40, R * 0.15, R * 0.90));
    // The bag underneath: the single most legible sign of a man who does not sleep.
    parent.add(at(box(R * 0.40, R * 0.17, R * 0.10, v.skinShade), s * R * 0.40, R * 0.01, R * 0.88));
  }

  // Bulbous nose in two lumps, redder than the rest of him.
  const nose = new THREE.Mesh(new THREE.SphereGeometry(R * 0.30, 8, 6), mat(C.nose));
  at(nose, 0, R * 0.08, R * 0.92);
  parent.add(nose);
  const tip = new THREE.Mesh(new THREE.SphereGeometry(R * 0.23, 7, 5), mat(C.noseTip));
  at(tip, 0, -R * 0.10, R * 1.00);
  parent.add(tip);

  // Cheeks: burst capillaries on the swollen one, sunken hollows on the dried one.
  for (const s of [-1, 1]) {
    if (v.hollow) {
      parent.add(at(box(R * 0.34, R * 0.52, R * 0.10, v.skinShade), s * R * 0.60, -R * 0.12, R * 0.66));
    } else {
      parent.add(at(box(R * 0.42, R * 0.30, R * 0.08, C.capillaries), s * R * 0.62, -R * 0.10, R * 0.68));
    }
    // Ears, slightly too big and sticking out. The cap rests on them.
    parent.add(at(box(R * 0.12, R * 0.34, R * 0.22, v.skin), s * R * 1.00, R * 0.02, 0));
  }

  // Slack, downturned mouth and a few days of stubble over the jaw.
  parent.add(at(box(R * 0.52, R * 0.10, R * 0.07, C.mouth), 0, -R * 0.44, R * 0.84));
  const jaw = new THREE.Mesh(new THREE.SphereGeometry(R * 0.72, 9, 6), mat(C.stubble));
  jaw.scale.set(1.0, 0.42, 0.72);
  at(jaw, 0, -R * 0.58, R * 0.34);
  parent.add(jaw);
}

// --- the cap ----------------------------------------------------------------
// Soviet militsiya pattern rather than the railway one: tall flared crown, coloured
// band, black lacquered peak, chin cord and a cockade. It does not match the olive
// coat at all, and that is the point — he wears whatever the stores still had.
function buildCap(v) {
  const cap = new THREE.Group();
  const R = v.capR;

  const crown = new THREE.Mesh(new THREE.CylinderGeometry(R * 1.26, R * 0.98, 0.15, 12), mat(C.capCrown));
  at(crown, 0, 0.055, -0.004);
  cap.add(crown);
  const top = new THREE.Mesh(new THREE.CylinderGeometry(R * 1.26, R * 1.26, 0.012, 12), mat(C.capCrownTop));
  at(top, 0, 0.131, -0.004);
  cap.add(top);

  const band = new THREE.Mesh(new THREE.CylinderGeometry(R * 1.02, R * 1.02, 0.052, 12), mat(C.capBand));
  at(band, 0, -0.027, 0);
  cap.add(band);
  const piping = new THREE.Mesh(new THREE.CylinderGeometry(R * 1.03, R * 1.03, 0.008, 12), mat(C.brass));
  at(piping, 0, 0.001, 0);
  cap.add(piping);

  const peak = new THREE.Mesh(new THREE.CylinderGeometry(R * 1.14, R * 1.14, 0.018, 14), mat(C.capPeak));
  at(peak, 0, -0.058, R * 0.46);
  peak.scale.z = 0.72;
  cap.add(peak);

  // Chin cord strung across the front, with its two little buttons.
  const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.007, 0.007, R * 1.5, 5), mat(C.brass));
  cord.rotation.z = Math.PI / 2;
  at(cord, 0, -0.044, R * 0.92);
  cap.add(cord);
  for (const s of [-1, 1]) {
    cap.add(at(box(0.018, 0.018, 0.008, C.brass), s * R * 0.78, -0.044, R * 0.72));
  }

  // Cockade: brass surround, red centre, a small star across it.
  cap.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.026, 0.026, 0.009, 8), mat(C.brass)),
    0, 0.004, R * 1.0));
  const centre = at(new THREE.Mesh(new THREE.CylinderGeometry(0.016, 0.016, 0.011, 8), mat(C.cockade)),
    0, 0.004, R * 1.02);
  cap.add(centre);
  for (let i = 0; i < 2; i++) {
    const spike = box(0.030, 0.008, 0.004, C.brass);
    at(spike, 0, 0.004, R * 1.04);
    spike.rotation.z = i === 0 ? 0.6 : -0.6;
    cap.add(spike);
  }
  return cap;
}

// --- the coat, in detail -----------------------------------------------------
function buildCoatDetail(body, v) {
  const [tw, th, td] = v.torso;
  const front = td / 2 + 0.006;
  const top = v.torsoY + th / 2;

  // Collar and lapels, folded open.
  body.add(at(box(tw * 0.88, 0.05, td * 0.9, C.coatDark), 0, top - 0.015, 0));
  for (const s of [-1, 1]) {
    const lapel = box(tw * 0.26, th * 0.34, 0.016, C.coatDark);
    at(lapel, s * tw * 0.20, top - th * 0.19, front);
    lapel.rotation.z = s * 0.22;
    body.add(lapel);
  }

  // The tie is still there, knot dragged halfway down his chest.
  body.add(at(box(0.036, 0.055, 0.014, C.tieKnot), 0, top - th * 0.17, front + 0.004));
  const tie = box(0.044, th * 0.34, 0.010, C.tie);
  at(tie, 0.012, top - th * 0.38, front + 0.002);
  tie.rotation.z = -0.10;
  body.add(tie);

  // Two breast pocket flaps, one hanging open.
  for (const s of [-1, 1]) {
    const flap = box(tw * 0.22, 0.032, 0.012, C.coatDark);
    at(flap, s * tw * 0.27, v.torsoY + th * 0.12, front);
    if (s > 0) flap.rotation.x = 0.5;
    body.add(flap);
  }

  // One medal still pinned on, crooked. The rest are in a drawer at home.
  const ribbon = box(0.030, 0.020, 0.008, C.ribbon);
  at(ribbon, -tw * 0.30, v.torsoY + th * 0.26, front);
  ribbon.rotation.z = 0.35;
  body.add(ribbon);
  body.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.013, 0.013, 0.006, 7), mat(C.brass)),
    -tw * 0.30, v.torsoY + th * 0.20, front));

  // Sleeve armband with the service stripe.
  // (Added to the arms in createGuard, where the pivots are.)

  // Keys on the belt. He jingles before you ever see him.
  const keys = new THREE.Group();
  at(keys, tw * 0.30, v.hipY - 0.02, front - 0.01);
  keys.add(at(new THREE.Mesh(new THREE.CylinderGeometry(0.020, 0.020, 0.005, 8), mat(C.brass)), 0, 0, 0));
  for (let i = 0; i < 3; i++) {
    const k = box(0.008, 0.055, 0.003, C.brass);
    at(k, -0.008 + i * 0.008, -0.034, 0.002);
    k.rotation.z = (i - 1) * 0.22;
    keys.add(k);
  }
  body.add(keys);

  // A whistle he never blows, on a cord round the neck.
  const cord = box(0.006, 0.16, 0.006, C.belt);
  at(cord, -0.05, top - 0.09, front - 0.004);
  cord.rotation.z = 0.2;
  body.add(cord);
  const whistle = new THREE.Mesh(new THREE.CylinderGeometry(0.011, 0.011, 0.05, 6), mat(C.torch));
  at(whistle, -0.075, top - 0.175, front);
  whistle.rotation.x = Math.PI / 2;
  body.add(whistle);

  // The hem hangs unevenly where the lining has gone.
  body.add(at(box(tw * 1.01, 0.03, td * 1.01, C.coatDark), 0, v.torsoY - th / 2 + 0.012, 0));
}

export function createGuard(variantName = 'kaban') {
  const v = VARIANTS[variantName] ?? VARIANTS.kaban;
  const guard = new THREE.Group();
  const body = new THREE.Group();          // bob and sway go here, so the AI can own position
  guard.add(body);

  // --- legs (tracksuit bottoms, not regulation) ---
  const legs = [];
  for (const side of [-1, 1]) {
    const leg = limb(v.legR, v.legLen, C.tracksuit);
    leg.position.set(side * v.legSpread, v.hipY, 0);
    // A white side stripe, because they are the only trousers he has left.
    const stripe = box(0.012, v.legLen * 0.92, 0.012, C.stripe);
    at(stripe, side * v.legR * 0.95, -v.legLen / 2, 0);
    leg.add(stripe);
    // The hem bunches over the boot.
    leg.add(at(new THREE.Mesh(new THREE.CylinderGeometry(v.legR * 1.22, v.legR * 1.1, 0.07, 8), mat(C.tracksuit)),
      0, -v.legLen + 0.04, 0));
    const boot = box(v.boot[0], v.boot[1], v.boot[2], C.boots);
    at(boot, 0, -v.legLen - v.boot[1] / 2 + 0.02, 0.04);   // toes forward
    leg.add(boot);
    // Boot tongue flapping: unlaced, as always.
    leg.add(at(box(v.boot[0] * 0.5, 0.05, 0.02, C.bootTongue), 0, -v.legLen - 0.01, 0.04 + v.boot[2] / 2));
    body.add(leg);
    legs.push(leg);
  }

  // --- torso: the coat ---
  const torso = box(v.torso[0], v.torso[1], v.torso[2], C.coat);
  torso.position.y = v.torsoY;
  body.add(torso);

  if (v.belly) {
    const belly = new THREE.Mesh(new THREE.SphereGeometry(v.belly, 10, 7), mat(C.sweater));
    belly.position.set(0, v.bellyY, v.bellyZ);                      // hangs over the belt
    belly.scale.set(1, 0.85, 0.8);
    body.add(belly);
  }

  const belt = box(v.torso[0] * 1.02, 0.07, v.torso[2] * 1.02, C.belt);
  belt.position.y = v.hipY + 0.06;
  body.add(belt);
  const buckle = box(0.09, 0.07, 0.02, C.brass);
  buckle.position.set(0, v.hipY + 0.06, v.torso[2] / 2 + 0.01);
  body.add(buckle);

  // One shoulder board left, the other long gone. The missing one is the whole story.
  const boardY = v.torsoY + v.torso[1] / 2 - 0.02;
  const board = box(0.13, 0.025, v.torso[2] * 0.5, C.brass);
  board.position.set(-v.torso[0] / 2 + 0.07, boardY, 0);
  body.add(board);
  const boardGone = box(0.13, 0.022, v.torso[2] * 0.5, C.coatDark);
  boardGone.position.set(v.torso[0] / 2 - 0.07, boardY, 0);
  body.add(boardGone);

  // Tarnished buttons, one missing.
  for (let i = 0; i < 2; i++) {
    const b = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.018, 0.012, 6), mat(C.brass));
    b.rotation.x = Math.PI / 2;
    b.position.set(0.03, v.torsoY + 0.16 - i * 0.17, v.torso[2] / 2 + 0.006);
    body.add(b);
  }

  buildCoatDetail(body, v);

  // The bottle in the coat pocket.
  const bottle = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.18, 7), mat(C.bottle));
  bottle.position.set(v.torso[0] / 2 - 0.08, v.hipY + 0.20, v.torso[2] / 2 - 0.02);
  bottle.rotation.z = 0.12;
  body.add(bottle);

  // --- arms: thick at the shoulder, thin at the wrist, hands slightly too big ---
  const armL = limb(v.armR, v.armLen, C.coat);
  armL.position.set(-v.shoulderX, v.shoulderY, 0);
  // The OKT armband, worn on the left sleeve.
  armL.add(at(new THREE.Mesh(new THREE.CylinderGeometry(v.armR * 1.14, v.armR * 1.14, 0.09, 8), mat(C.armband)),
    0, -v.armLen * 0.34, 0));
  armL.add(at(new THREE.Mesh(new THREE.CylinderGeometry(v.armR * 1.1, v.armR * 1.1, 0.045, 8), mat(C.cuff)),
    0, -v.armLen + 0.03, 0));
  const handL = box(v.armR * 2.1, 0.10, v.armR * 2.1, v.skin);
  handL.position.y = -v.armLen - 0.03;
  armL.add(handL);
  body.add(armL);

  const armR = limb(v.armR, v.armLen, C.coat);
  armR.position.set(v.shoulderX, v.shoulderY, 0);
  armR.add(at(new THREE.Mesh(new THREE.CylinderGeometry(v.armR * 1.1, v.armR * 1.1, 0.045, 8), mat(C.cuff)),
    0, -v.armLen + 0.03, 0));
  const handR = box(v.armR * 2.1, 0.10, v.armR * 2.1, v.skin);
  handR.position.y = -v.armLen - 0.03;
  armR.add(handR);
  // The flashlight: his only weapon, held like a club.
  const torch = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.030, 0.34, 7), mat(C.torch));
  torch.position.set(0, -v.armLen - 0.14, 0.08);
  torch.rotation.x = -0.5;
  armR.add(torch);
  body.add(armR);

  // --- neck and head: forward head, rounded shoulders. He never stands straight ---
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(v.neckR, v.neckR, v.neckH, 7), mat(v.skinShade));
  neck.position.set(0, v.neckY, 0.01);
  body.add(neck);

  const headPivot = new THREE.Group();
  headPivot.position.set(0, v.headY, 0.03);
  headPivot.rotation.x = 0.16;                                      // head carried forward
  const head = new THREE.Mesh(new THREE.SphereGeometry(v.headR, 12, 9), mat(v.skin));
  head.scale.set(1, v.headStretch, 0.95);
  headPivot.add(head);

  buildFace(headPivot, v);

  const cap = buildCap(v);
  cap.position.y = v.headR * v.headStretch * 0.80;
  cap.rotation.z = v.capTilt;
  cap.rotation.y = 0.10;
  headPivot.add(cap);
  body.add(headPivot);

  // --- the flashlight beam ---
  // Kept on its own pivot rather than on the arm: the AI sways it while he is drunk and
  // drops it to the ground while he drinks, and that sway is the main thing the player reads.
  const beamPivot = new THREE.Group();
  beamPivot.position.set(v.shoulderX * 0.6, v.shoulderY - v.armLen - 0.1, 0.12);
  const light = new THREE.SpotLight(C.beam, 26, 24, THREE.MathUtils.degToRad(32), 0.45, 1.2);
  light.position.set(0, 0, 0);
  const target = new THREE.Object3D();
  target.position.set(0, -0.45, -6);
  beamPivot.add(light, target);
  light.target = target;
  // A faint cone so the beam is visible in fog — this is how the player sees the sway.
  const cone = new THREE.Mesh(
    new THREE.ConeGeometry(1.9, 7, 12, 1, true),
    new THREE.MeshBasicMaterial({
      color: C.beam, transparent: true, opacity: 0.055, side: THREE.DoubleSide,
      depthWrite: false, blending: THREE.AdditiveBlending,
    }),
  );
  cone.rotation.x = Math.PI / 2;
  cone.position.z = -3.5;
  cone.position.y = -0.22;
  beamPivot.add(cone);
  body.add(beamPivot);

  guard.userData = {
    variant: variantName,
    height: v.headY + v.headR * v.headStretch + 0.16,
    parts: { body, legL: legs[0], legR: legs[1], armL, armR, headPivot, beamPivot, light, cone },
    phase: Math.random() * 6.28,
    sway: Math.random() * 6.28,
  };
  return guard;
}

// Walk cycle plus the two things that make him recognisable before you see his face:
// an uneven step from the bad knee, and a slow drunk sway that never stops.
export function animateGuard(guard, dt, moving, speedScale = 1) {
  const u = guard.userData;
  const p = u.parts;
  u.phase += dt * (moving ? 4.6 * speedScale : 0);
  u.sway += dt;

  const s = Math.sin(u.phase);
  p.legL.rotation.x = s * 0.52;
  p.legR.rotation.x = -s * 0.30;          // the bad knee swings less
  p.armL.rotation.x = -s * 0.34;
  p.armR.rotation.x = s * 0.18;           // the torch arm barely moves

  // The dip is deeper on the bad leg, so the limp reads from a distance and in footsteps.
  const dip = Math.max(0, -s) * 0.030 + Math.max(0, s) * 0.012;
  p.body.position.y = -dip;
  p.body.rotation.z = Math.sin(u.sway * 1.25) * 0.038;
  p.body.rotation.x = Math.sin(u.sway * 0.7) * 0.016;
  // The head lolls a beat behind the body — he is not entirely in command of it.
  p.headPivot.rotation.z = Math.sin(u.sway * 1.25 - 0.7) * 0.055;
  p.headPivot.rotation.y = Math.sin(u.sway * 0.55) * 0.10;
}

// angleDeg sweeps the beam sideways; dropDeg points it at the ground while he drinks.
export function aimBeam(guard, angleDeg, dropDeg = 0) {
  const b = guard.userData.parts.beamPivot;
  b.rotation.y = THREE.MathUtils.degToRad(angleDeg);
  b.rotation.x = THREE.MathUtils.degToRad(dropDeg);
}

export function setBeamOn(guard, on) {
  guard.userData.parts.light.visible = on;
  guard.userData.parts.cone.visible = on;
}
