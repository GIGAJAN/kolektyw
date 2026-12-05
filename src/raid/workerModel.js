// The railway worker (pracownik kolei), built from boxes and cylinders only.
// DRAFT: used by tools/worker-room.html so far, not by the raid. See docs/NPC_RAILWAY_WORKER.md.
//
// Same approach as guardModel.js (flat Lambert colours, a few boxes per feature), copied
// rather than imported so the guard file stays untouched. Orientation: the model faces +z.
// Empty hands on purpose: nothing he carries may read as a weapon.

import * as THREE from 'three';
import { WORKER_COLORS as C, rollWorkerLook } from '../data/railWorker.js';

const materials = new Map();
function mat(color) {
  if (!materials.has(color)) {
    materials.set(color, new THREE.MeshLambertMaterial({ color, flatShading: true }));
  }
  return materials.get(color);
}
const box = (w, h, d, color) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat(color));
const cyl = (rT, rB, h, color, seg = 8) => new THREE.Mesh(new THREE.CylinderGeometry(rT, rB, h, seg), mat(color));
function at(mesh, x, y, z) { mesh.position.set(x, y, z); return mesh; }
function shade(color, k) { return new THREE.Color(color).multiplyScalar(k).getHex(); }
function mix(a, b, t) { return new THREE.Color(a).lerp(new THREE.Color(b), t).getHex(); }

function mulberry32(a) {
  return () => {
    a |= 0; a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// A limb hangs from its pivot, so rotating the pivot swings it from the hip or shoulder.
function limb(radius, length, color) {
  const pivot = new THREE.Group();
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius * 0.9, length, 8), mat(color));
  mesh.position.y = -length / 2;
  pivot.add(mesh);
  return pivot;
}

// --- the face -----------------------------------------------------------------
// An ordinary tired man of 40-55. Same trick as the guard: features sit on the curved
// surface of the head, in units of the head radius R, so nothing floats or sinks.
// Features are big and few, so five men in a line differ at 5-10 m: head, jaw, nose,
// brows, facial hair, ears, glasses, hair. Warm, never a caricature (moodboard section 9).
function buildFace(parent, R, sy, L) {
  const surf = (x, y) => 0.95 * R * Math.sqrt(Math.max(0.05, 1 - (x / R) ** 2 - (y / (R * sy)) ** 2));
  const put = (mesh, xr, yr, lift = 0) => {
    const x = xr * R, y = yr * R * sy;
    mesh.position.set(x, y, surf(x, y) + lift * R);
    mesh.rotation.y += Math.asin(THREE.MathUtils.clamp(xr, -0.9, 0.9)) * 0.6;
    parent.add(mesh);
    return mesh;
  };
  const b = (w, h, d, color) => box(w * R, h * R, d * R, color);
  const ball = (r, color, w = 8, h = 6) => new THREE.Mesh(new THREE.SphereGeometry(r * R, w, h), mat(color));
  const hairCol = L.hair;
  const greyCol = C.greyHair;
  const ruddyCol = mix(L.skin, C.ruddy, 0.45);
  const browCol = { thin: shade(L.hair, 0.8), bushy: L.hair, grey: greyCol, dark: C.darkHair, joined: shade(L.hair, 0.7) }[L.brows];
  const browH = { thin: 0.05, bushy: 0.20, grey: 0.15, dark: 0.14, joined: 0.13 }[L.brows];

  for (const s of [-1, 1]) {
    put(b(0.40, 0.22, 0.10, L.skinShade), s * 0.38, 0.14);                 // eye socket in shadow
    put(b(0.26, 0.10, 0.06, C.eyeWhite), s * 0.38, 0.14, 0.04);
    put(b(0.10, 0.09, 0.04, C.eye), s * 0.38, 0.14, 0.075);
    put(b(0.32, 0.07, 0.08, L.skin), s * 0.38, 0.20, 0.06);               // upper lid
    const brow = put(b(L.brows === 'bushy' ? 0.48 : 0.40, browH, L.brows === 'bushy' ? 0.17 : 0.12, browCol), s * 0.40, 0.31, 0.07);
    brow.rotation.z = s * L.browTilt;
    if (L.old > 0.5) put(b(0.30, 0.07, 0.07, L.skinShade), s * 0.38, 0.03, 0.05);   // bags
    if (L.old > 0.25) {
      for (const k of [-1, 1]) {                                          // crow's feet
        const line = put(b(0.14, 0.022, 0.03, L.skinShade), s * 0.70, 0.14 + k * 0.05, 0.01);
        line.rotation.z = s * k * 0.35;
      }
    }
    if (L.old > 0.4) put(b(0.04, 0.26, 0.04, L.skinShade), s * 0.30, -0.28, 0.05);   // smile line
    if (L.ruddy) put(b(0.30, 0.20, 0.05, ruddyCol), s * 0.52, -0.10, 0.03);          // red cheeks
    // Ears: some stick out. Hair at the temples, under the hard hat.
    const ear = box(R * 0.12, R * 0.34 * L.earScale, R * 0.22 * L.earScale, L.skin);
    if (L.earsStick) ear.rotation.y = s * 0.55;
    parent.add(at(ear, s * R * (L.earsStick ? 1.04 : 1.0), R * 0.02 * sy, 0));
    parent.add(at(box(R * 0.14, R * (L.bald ? 0.26 : 0.34), R * (L.bald ? 0.26 : 0.46), hairCol), s * R * 0.93, R * 0.28 * sy, -R * 0.10));
    if (L.hairKind === 'saltPepper') {                                    // light flecks over the temples
      parent.add(at(box(R * 0.16, R * 0.10, R * 0.20, greyCol), s * R * 0.94, R * 0.38 * sy, -R * 0.02));
    }
    if (L.glasses) {                                                       // thin dark frames, two lenses
      const fr = C.glassesFrame;
      put(b(0.40, 0.026, 0.04, fr), s * 0.38, 0.26, 0.11);
      put(b(0.40, 0.026, 0.04, fr), s * 0.38, 0.02, 0.11);
      put(b(0.026, 0.24, 0.04, fr), s * 0.18, 0.14, 0.11);
      put(b(0.026, 0.24, 0.04, fr), s * 0.58, 0.14, 0.11);
      put(b(0.024, 0.024, 0.60, fr), s * 0.80, 0.18, -0.10);              // the arm back to the ear
    }
  }
  if (L.glasses) put(b(0.20, 0.026, 0.04, C.glassesFrame), 0, 0.17, 0.11);   // bridge
  if (L.brows === 'joined') put(b(0.22, 0.12, 0.10, browCol), 0, 0.30, 0.08);

  // Nose: small, long, wide and flat, or a big red drinker's nose.
  const nose = { small: { s: 0.75, len: 0.30, wide: 1 }, long: { s: 0.95, len: 0.44, wide: 0.85 },
    wide: { s: 1.0, len: 0.28, wide: 1.6 }, red: { s: 1.3, len: 0.32, wide: 1.15 } }[L.nose];
  const noseCol = L.nose === 'red' ? mix(L.skin, C.ruddy, 0.7) : L.skin;
  const n = nose.s;
  put(b(0.16 * n, nose.len, 0.14, L.skin), 0, 0.14 - (nose.len - 0.30) * 0.5, 0.06);
  const tipY = -0.07 - (nose.len - 0.30) * 0.9;
  const bulb = put(ball(0.23 * n, noseCol), 0, tipY, 0.13 * n + (nose.len - 0.30) * 0.5);
  bulb.scale.x = nose.wide;
  for (const s of [-1, 1]) {
    put(ball(0.11 * n, noseCol, 6, 5), s * 0.14 * n * nose.wide, tipY - 0.08, 0.09);
    put(b(0.06, 0.035, 0.05, C.nostril), s * 0.07 * nose.wide, tipY - 0.19, 0.15 * n);
  }

  // Jaw: narrow, square or round.
  const stub = L.faceHair === 'greyStubble' ? mix(L.skin, greyCol, 0.55) : mix(L.skin, C.stubble, 0.5);
  const jawCol = L.faceHair === 'stubble' || L.faceHair === 'greyStubble' ? stub : L.skin;
  if (L.jaw === 'square') {
    parent.add(at(box(R * 1.18, R * 0.46 * sy, R * 0.72, jawCol), 0, -R * 0.62 * sy, R * 0.22));
  } else {
    const jaw = ball(0.72, jawCol, 9, 6);
    if (L.jaw === 'narrow') { jaw.scale.set(0.72, 0.55, 0.70); parent.add(at(jaw, 0, -R * 0.66 * sy, R * 0.30)); }
    else { jaw.scale.set(1.12, 0.50, 0.80); parent.add(at(jaw, 0, -R * 0.58 * sy, R * 0.28)); }   // round
  }
  if (L.faceHair === 'stubble' || L.faceHair === 'greyStubble') {
    for (const s of [-1, 1]) put(b(0.26, 0.20, 0.04, stub), s * 0.50, -0.25, 0.02);
    put(b(0.40, 0.08, 0.05, stub), 0, -0.31, 0.09);
  }
  // Moustache: thin, or the big walrus one with drooping ends.
  const mc = L.hairGrey ? shade(hairCol, 0.9) : shade(hairCol, 0.75);
  if (L.faceHair === 'moustache') put(b(0.44, 0.07, 0.12, mc), 0, -0.33, 0.09);
  if (L.faceHair === 'walrus') {
    put(b(0.84, 0.20, 0.17, mc), 0, -0.34, 0.09);
    for (const s of [-1, 1]) {
      const end = put(b(0.15, 0.36, 0.13, mc), s * 0.40, -0.50, 0.05);
      end.rotation.z = s * 0.12;
    }
  }
  // Short full beard: along the jaw, round the chin, up the cheeks.
  if (L.faceHair === 'beard') {
    const bc = L.hairGrey ? greyCol : shade(hairCol, 0.85);
    put(b(1.0, 0.34, 0.26, bc), 0, -0.64, 0.12);
    for (const s of [-1, 1]) put(b(0.22, 0.52, 0.14, bc), s * 0.62, -0.30, 0.0);
    put(b(0.50, 0.08, 0.10, bc), 0, -0.36, 0.09);                      // a moustache growing into it
  }
  // Mouth: a plain level line and a lower lip.
  put(b(0.36, 0.04, 0.05, C.mouth), 0, -0.46, 0.04);
  put(b(0.26, 0.05, 0.05, mix(L.skin, C.mouth, 0.3)), 0, -0.52, 0.04);
  // Heavier build or a round jaw: a soft double chin.
  if (L.build === 'belly' || L.jaw === 'round') {
    const chin = ball(0.6, L.skinShade);
    chin.scale.set(1.0, L.build === 'belly' ? 0.4 : 0.28, 0.7);
    parent.add(at(chin, 0, -R * 0.86 * sy, R * 0.26));
  }
  // Hair across the back of the head, so from behind he is still somebody. (A bald back: bare skin.)
  if (!L.bald) parent.add(at(box(R * 1.55, R * 0.62, R * 0.42, hairCol), 0, R * 0.10 * sy, -R * 0.82));
  else parent.add(at(box(R * 1.2, R * 0.16, R * 0.2, hairCol), 0, -R * 0.20 * sy, -R * 0.84));   // just a fringe at the nape
}

// Hard hat: a low dome, a short all-round brim, a peak, one ridge. Faded and dull.
function buildHat(R, sy, L) {
  const colour = L.hatKind === 'white' ? C.hatWhite : C.hatOrange;
  const hat = new THREE.Group();
  const Rh = R * 1.12;
  const dome = new THREE.Mesh(new THREE.SphereGeometry(Rh, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), mat(colour));
  dome.scale.set(1, 1, 1.1);
  hat.add(dome);
  const brim = cyl(Rh * 1.1, Rh * 1.1, 0.012, colour, 14);
  brim.scale.z = 1.12;
  hat.add(at(brim, 0, 0.004, 0));
  hat.add(at(cyl(Rh * 1.0, Rh * 1.0, 0.018, C.hatBand, 14), 0, -0.004, 0));      // the dark sweatband under the rim
  const peak = box(Rh * 1.3, 0.012, Rh * 0.55, colour);
  peak.rotation.x = 0.16;
  hat.add(at(peak, 0, 0.0, Rh * 1.22));
  hat.add(at(box(Rh * 0.20, 0.016, Rh * 1.2, shade(colour, 0.92)), 0, Rh * 0.985, 0));   // ridge
  for (const s of [-1, 1]) hat.add(at(box(0.012, 0.03, Rh * 1.0, shade(colour, 0.94)), s * Rh * 0.52, Rh * 0.85, 0));
  hat.position.y = R * sy * 0.55;
  hat.rotation.z = L.hatTilt;
  return hat;
}

// --- pose channels -----------------------------------------------------------
// Every frame we compute a target for each channel and ease towards it, so poses blend
// into each other and into the walk without a snap.
const CHANNELS = ['legL', 'legR', 'kneeL', 'kneeR', 'spread', 'armL', 'armR', 'armOut', 'armROut', 'leanX', 'leanY', 'leanZ',
  'bob', 'headX', 'headY', 'headZ'];

export function createWorker(seed) {
  const rng = seed === undefined ? Math.random : mulberry32(seed);
  const L = rollWorkerLook(rng);
  const H = L.height;
  const worker = new THREE.Group();
  const body = new THREE.Group();            // bob goes here
  worker.add(body);
  const upper = new THREE.Group();           // pivots at the hips: leaning, turning, swaying
  const hipY = 0.51 * H;                     // hip height about half the body: a normal adult
  upper.position.y = hipY;
  body.add(upper);
  const U = (y) => y - hipY;                 // absolute height -> height inside `upper`

  const W = L.build === 'thin' ? 0.40 : L.build === 'average' ? 0.44 : 0.47;      // jacket width: broad shoulders
  const D = L.build === 'thin' ? 0.23 : L.build === 'average' ? 0.26 : 0.32;      // jacket depth: the belly is simply a deeper jacket
  const R = 0.113, sy = 1.12 * L.headLength; // head radius, stretch
  const headY = H - 0.20;                    // a longer torso: the head sits higher over the hips
  const torsoTop = headY - R * sy - 0.03;
  const shoulderY = torsoTop - 0.055;
  const torsoBot = hipY - 0.07;
  const torsoH = torsoTop - torsoBot;
  const armLen = shoulderY - hipY + 0.04;
  const armR = 0.052;

  // --- legs: baggy quilted trousers (thick thigh, slimmer shin) over chunky boots, knees a little bent ---
  // Two segments: thigh pivots at the hip, shin at the knee. At rest the thigh leans forward by REST and the
  // shin back by the same, so the ankle ends up exactly ANKLE above the floor (lengths are scaled by the cos).
  const ANKLE = 0.115;                               // ankle joint height above the floor
  const REST = 0.14;                                 // rest knee bend, radians
  const drop = hipY - ANKLE;                         // hip to ankle, straight down
  const seg = drop / (2 * Math.cos(REST));           // thigh = shin length
  const legs = [], knees = [], feet = [];
  for (const side of [-1, 1]) {
    const leg = new THREE.Group();
    leg.position.set(side * 0.115, hipY, 0);
    const thigh = new THREE.Mesh(new THREE.CylinderGeometry(0.125, 0.10, seg, 8), mat(C.trousers));
    thigh.position.y = -seg / 2;
    leg.add(thigh);
    for (const f of [0.3, 0.62]) leg.add(at(cyl(0.131 - f * 0.025, 0.131 - f * 0.025, 0.012, C.quilt, 8), 0, -seg * f, 0));   // a touch wider than the thigh there, or it hides inside   // quilting
    const knee = new THREE.Group();
    knee.position.y = -seg;
    knee.add(at(new THREE.Mesh(new THREE.SphereGeometry(0.105, 8, 6), mat(C.trousers)), 0, 0, 0.01));           // baggy knee
    const shin = new THREE.Mesh(new THREE.CylinderGeometry(0.098, 0.088, seg, 8), mat(C.trousers));
    shin.position.y = -seg / 2;
    knee.add(shin);
    knee.add(at(cyl(0.104, 0.10, 0.20, C.boots, 8), 0, -seg + 0.10, 0));                    // boot shaft
    knee.add(at(cyl(0.118, 0.108, 0.07, C.trousers, 8), 0, -seg + 0.215, 0));               // trousers bunched over the top
    const foot = new THREE.Group();                                                          // kept level with the floor
    foot.position.y = -seg;
    foot.add(at(box(0.15, 0.09, 0.32, C.boots), 0, -0.0675 + 0.0125, 0.06));                 // chunky foot
    foot.add(at(box(0.154, 0.028, 0.325, C.bootSole), 0, -ANKLE + 0.014, 0.06));             // sole
    knee.add(foot);
    leg.add(knee);
    body.add(leg);
    legs.push(leg); knees.push(knee); feet.push(foot);
  }

  // --- torso: the kufajka, quilted ---
  const flare = box(W + 0.03, 0.16, D + 0.03, C.coat);                                      // the hem flares a little
  upper.add(at(flare, 0, U(torsoBot + 0.08), 0));
  const chest = box(W, torsoH - 0.12, D, C.coat);
  upper.add(at(chest, 0, U(torsoBot + 0.12 + (torsoH - 0.12) / 2), 0));
  // Quilt lines: thin darker bands showing on the sides only. Front and back are under the vest, so the bands stay
  // inside the chest there (D - 0.01): if they poked out they would flicker through the vest at a distance.
  for (let y = torsoBot + 0.2; y < torsoTop - 0.03; y += 0.09) {
    upper.add(at(box(W + 0.008, 0.012, D - 0.01, C.quilt), 0, U(y), 0));
  }
  // Collar and neck.
  const neck = cyl(0.05, 0.052, 0.10, L.skinShade, 7);
  upper.add(at(neck, 0, U(headY - R * sy - 0.005), 0.01));
  upper.add(at(cyl(0.085, 0.10, 0.055, C.coat, 8), 0, U(torsoTop + 0.012), 0));

  // --- hi-vis vest over the jacket: front and back panels, shoulder straps, two dull stripes ---
  const vTop = torsoTop + 0.005, vBot = hipY + 0.10, vH = vTop - vBot;
  for (const sgn of [-1, 1]) {
    const zc = sgn * (D / 2 + 0.012);
    upper.add(at(box(W + 0.012, vH, 0.02, C.vest), 0, U(vBot + vH / 2), zc));
    // Horizontal reflective stripes, and the two braces going up to the shoulders.
    upper.add(at(box(W + 0.016, 0.042, 0.012, C.reflect), 0, U(vBot + vH * 0.30), zc + sgn * 0.009));
    upper.add(at(box(W + 0.016, 0.042, 0.012, C.reflect), 0, U(vBot + vH * 0.72), zc + sgn * 0.009));
    // Each layer stands a few mm proud of the one under it (vest, braces, stripes): faces in the same plane flicker.
    for (const s of [-1, 1]) upper.add(at(box(0.045, vH, 0.012, C.reflect), s * W * 0.27, U(vBot + vH / 2), zc + sgn * 0.005));
  }
  for (const s of [-1, 1]) {
    upper.add(at(box(0.07, 0.02, D + 0.05, C.vest), s * W * 0.27, U(vTop), 0));             // shoulder strap
    upper.add(at(box(0.012, vH * 0.35, D * 0.9, C.vestDark), s * (W / 2 + 0.006), U(vBot + vH * 0.2), 0));   // open side seam
  }
  upper.add(at(box(0.012, vH, 0.012, C.vestDark), 0, U(vBot + vH / 2), D / 2 + 0.027));     // zip
  if (L.notebook) {
    // A small notebook and a pen in the chest pocket: he is the one who writes things down.
    upper.add(at(box(0.09, 0.075, 0.016, C.vestDark), -W * 0.22, U(torsoTop - 0.17), D / 2 + 0.028));
    upper.add(at(box(0.065, 0.05, 0.012, C.notebook), -W * 0.22, U(torsoTop - 0.15), D / 2 + 0.034));
    upper.add(at(cyl(0.006, 0.006, 0.07, C.pen, 5), -W * 0.22 + 0.03, U(torsoTop - 0.14), D / 2 + 0.036));
  }

  // --- arms: quilted sleeves, empty hands ---
  const handColour = L.gloves ? C.glove : L.skin;
  const arms = [];
  for (const side of [-1, 1]) {
    const arm = limb(armR, armLen, C.coat);
    arm.position.set(side * (W / 2 + 0.075), U(shoulderY), 0);
    for (let y = 0.1; y < armLen - 0.05; y += 0.1) arm.add(at(cyl(armR * 1.05, armR * 1.05, 0.012, C.quilt, 8), 0, -y, 0));
    arm.add(at(cyl(armR * 1.04, armR * 1.04, 0.05, C.quilt, 8), 0, -armLen + 0.03, 0));      // knitted cuff
    const hand = new THREE.Group();
    hand.position.y = -armLen - 0.04;
    hand.add(box(0.075, 0.095, 0.05, handColour));
    hand.add(at(box(0.02, 0.05, 0.035, handColour), -side * 0.03, 0.01, 0.03));              // thumb
    arm.add(hand);
    upper.add(arm);
    arms.push(arm);
  }

  // --- head ---
  const headPivot = new THREE.Group();
  headPivot.position.set(0, U(headY), 0.02);
  headPivot.scale.x = L.headWidth;
  const head = new THREE.Mesh(new THREE.SphereGeometry(R, 14, 10), mat(L.skin));
  head.scale.set(1, sy, 0.95);
  headPivot.add(head);
  buildFace(headPivot, R, sy, L);
  headPivot.add(buildHat(R, sy, L));
  upper.add(headPivot);

  worker.userData = {
    look: L,
    height: H,
    parts: { body, upper, legL: legs[0], legR: legs[1], kneeL: knees[0], kneeR: knees[1], footL: feet[0], footR: feet[1], armL: arms[0], armR: arms[1], headPivot },
    phase: Math.random() * 6.28,
    t: Math.random() * 20,
    pose: 'idle',
    poseT: 0,
    cur: Object.fromEntries(CHANNELS.map((k) => [k, 0])),
    hipY,
    drop,
    rest: REST,
  };
  applyPose(worker, 0, false, 1, 1000);   // start already in the pose, not blending from zero
  return worker;
}

// 'idle' | 'inspect' | 'pee' | 'alarm'
export function setWorkerPose(w, pose) {
  const u = w.userData;
  if (u.pose !== pose) { u.pose = pose; u.poseT = 0; }
}

// The AI turns his head on top of the pose's own head sway (radians, + = to his left as seen from behind, same sense as his body yaw).
export function setWorkerHead(w, yaw) { w.userData.headLook = yaw; }
/** Where his head really points relative to his body (pose sway + the AI's turn): his eyes use it. */
export function workerHeadYaw(w) { return (w.userData.cur?.headY ?? 0) + (w.userData.headLook ?? 0); }

export function animateWorker(w, dt, moving, speedScale = 1) {
  applyPose(w, dt, moving, speedScale, 11);
}

function applyPose(w, dt, moving, speedScale, k) {
  const u = w.userData;
  const p = u.parts;
  const c = u.cur;
  u.t += dt;
  u.poseT += dt;
  const t = u.t;
  const g = {};                                  // targets

  if (moving) {
    // Stride follows speed: at 1.1 m/s he ambles, at 1.6 he strides and pumps his arms.
    const v = 1.1 * speedScale;
    const amp = 0.38 * Math.sqrt(speedScale);
    const step = 2 * u.drop * Math.sin(amp);
    u.phase += dt * Math.PI * v / step;
    const s = Math.sin(u.phase);
    const pump = 0.35 + 0.25 * Math.max(0, speedScale - 1);
    Object.assign(g, {
      legL: s * amp, legR: -s * amp, spread: 0.01,
      // The leg that is swinging forward bends at the knee, so its foot clears the gravel.
      kneeL: 0.9 * amp * Math.max(0, -Math.cos(u.phase)), kneeR: 0.9 * amp * Math.max(0, Math.cos(u.phase)),
      armL: -s * pump, armR: s * pump, armOut: 0.05, armROut: 0.05,
      leanX: 0.03 + 0.05 * Math.max(0, speedScale - 1), leanY: 0, leanZ: Math.sin(u.phase) * 0.02,
      bob: 0,
      headX: 0.02, headY: 0, headZ: 0,
    });
    if (u.pose === 'alarm') { g.headY = 0.9; g.headX = -0.05; }   // looks back over the shoulder as he goes
  } else if (u.pose === 'inspect') {
    // Bends from the hips, left hand reaching to an axle box, right hand on the hip.
    Object.assign(g, {
      legL: 0, legR: 0, spread: 0.06,
      armL: -0.95 + Math.sin(t * 1.3) * 0.07, armR: -0.12, armOut: 0.10, armROut: 0.42,
      leanX: 0.32 + Math.sin(t * 0.7) * 0.02, leanY: 0, leanZ: 0,
      bob: 0, headX: 0.22, headY: Math.sin(t * 0.45) * 0.3, headZ: 0,
    });
  } else if (u.pose === 'pee') {
    // Feet apart, hands in front at belt height, head tipped up, a little sway.
    // (The viewer turns his back to the camera. No anatomy: the arms are all you see.)
    const shiver = Math.max(0, Math.sin(t * 1.1)) ** 14;         // a short shudder now and then
    Object.assign(g, {
      legL: 0, legR: 0, spread: 0.10,
      armL: -0.55, armR: -0.55, armOut: -0.30, armROut: -0.30,
      leanX: -0.05, leanY: 0, leanZ: Math.sin(t * 0.8) * 0.012 + Math.sin(t * 46) * 0.012 * shiver,
      bob: 0, headX: -0.2, headY: Math.sin(t * 0.3) * 0.08, headZ: 0.04,
    });
  } else if (u.pose === 'alarm') {
    const hop = Math.sin(Math.min(1, u.poseT * 5) * Math.PI) * 0.045;   // flinch up on the spot
    Object.assign(g, {
      legL: 0.1, legR: -0.1, spread: 0.07,
      armL: -0.55, armR: -1.5, armOut: 0.55, armROut: 0.02,   // right arm points, left flung out
      leanX: u.poseT < 0.25 ? -0.2 : 0.04, leanY: 0, leanZ: 0,
      bob: hop, headX: -0.05, headY: 0, headZ: 0,
    });
  } else {
    // idle: weight on one leg, then the other, looking around slowly.
    const shift = Math.sin(t * 0.45);
    const gaze = Math.sin(t * 0.3) + 0.5 * Math.sin(t * 0.83 + 1);
    Object.assign(g, {
      legL: 0, legR: 0, spread: 0.03 + Math.abs(shift) * 0.02,
      armL: 0.04 + Math.sin(t * 0.9) * 0.02, armR: 0.03, armOut: 0.07, armROut: 0.07,
      leanX: Math.sin(t * 0.6) * 0.012, leanY: 0, leanZ: shift * 0.03,
      bob: 0, headX: 0.04 + Math.sin(t * 0.5) * 0.03, headY: gaze * 0.42, headZ: 0,
    });
  }

  const a = 1 - Math.exp(-dt * k);
  for (const key of CHANNELS) c[key] += ((g[key] ?? 0) - c[key]) * (k >= 1000 ? 1 : a);

  // Thigh leans forward (negative x) by the rest bend, shin back by twice that, and the foot is kept level.
  const R0 = u.rest;
  p.legL.rotation.x = c.legL - R0;
  p.legR.rotation.x = c.legR - R0;
  p.kneeL.rotation.x = 2 * R0 + c.kneeL;
  p.kneeR.rotation.x = 2 * R0 + c.kneeR;
  p.footL.rotation.x = -(p.legL.rotation.x + p.kneeL.rotation.x);
  p.footR.rotation.x = -(p.legR.rotation.x + p.kneeR.rotation.x);
  p.legL.rotation.z = -c.spread;
  p.legR.rotation.z = c.spread;
  p.armL.rotation.x = c.armL;
  p.armR.rotation.x = c.armR;
  p.armL.rotation.z = -c.armOut;
  p.armR.rotation.z = c.armROut;
  p.upper.rotation.set(c.leanX, c.leanY, c.leanZ);
  // The body dips as the legs spread, from the legs' real (eased) angles, so the lower foot always touches the floor.
  p.body.position.y = c.bob - u.drop * (1 - Math.cos(Math.min(Math.abs(c.legL), Math.abs(c.legR))));
  p.headPivot.rotation.set(c.headX, c.headY + (u.headLook ?? 0), c.headZ);
}
