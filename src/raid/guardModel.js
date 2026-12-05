// The OKT railway guard, built from boxes and cylinders only — no model files.
// Two body variants, because at this polygon count "ruined by life" has to come from
// proportions, the face and the walk. See docs/NPC_RAILWAY_GUARD.md.
//
// Orientation: the model faces +z. The face, the toes, the torch, the baton and the
// AI's line of sight all agree on that. (They used not to, and he walked backwards.)

import * as THREE from 'three';
import { GUARD_COLORS as C, GUARD_TUNING as T } from '../data/guards.js';
import { addCigarette, animateSmoking } from './guardSmoke.js';
import { buildOpenJacket } from './guardJacket.js';
import { createBeamCone, createBeamPool, placeBeamPool, hideBeamPool } from './torchBeam.js';
import { applyPs1Skin, PS1_SKIN_VARIANTS } from './guardSkinPs1.js';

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

function cyl(rTop, rBot, h, color, seg = 8) {
  return new THREE.Mesh(new THREE.CylinderGeometry(rTop, rBot, h, seg), mat(color));
}

// A cylinder lying along z (three.js cylinders stand along y), rFront at the +z end.
function rod(rFront, rBack, len, color, seg = 8) {
  const m = cyl(rFront, rBack, len, color, seg);
  m.rotation.x = Math.PI / 2;
  return m;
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
  // Angry knitted brows, a walrus moustache, a double chin and a roll of neck at the back.
  kaban: {
    skin: C.skinSwollen, skinShade: C.skinSwollenShade,
    hipY: 0.78, legLen: 0.74, legR: 0.105, legSpread: 0.135,
    boot: [0.17, 0.12, 0.30],
    torso: [0.62, 0.68, 0.44], torsoY: 1.12,
    // The open jacket over a real drum belly (src/raid/guardJacket.js): half width and
    // depth of the trunk, how far the belly sticks out and widens the sides, and heights:
    // where it starts on the chest, its widest point, where it tucks in over the belt.
    jacket: { A: 0.29, B: 0.19, out: 0.23, side: 0.04, chest: 1.38, peak: 0.99, beltTop: 0.85,
      top: 1.47, bottom: 0.76, hem: 0.70 },
    armLen: 0.62, armR: 0.085, shoulderY: 1.40, shoulderX: 0.345,
    neckY: 1.49, neckR: 0.085, neckH: 0.10,
    headR: 0.158, headY: 1.64, headStretch: 1.0,
    capR: 0.172, capTilt: -0.10, hat: 'cap',
    hollow: false,
    browTilt: 0.30, moustache: 'walrus', noseScale: 1.15, doubleChin: true, goldTooth: false,
  },
  // The dried one: narrow, taller, coat hanging like on a hanger, cap too big.
  // Sad lifted brows, a thin moustache, sunken cheeks and a slack mouth with a gold tooth.
  suchar: {
    skin: C.skinDried, skinShade: C.skinDriedShade,
    hipY: 0.86, legLen: 0.82, legR: 0.080, legSpread: 0.110,
    boot: [0.155, 0.11, 0.29],
    torso: [0.44, 0.74, 0.28], torsoY: 1.23,
    armLen: 0.70, armR: 0.070, shoulderY: 1.54, shoulderX: 0.250,
    neckY: 1.63, neckR: 0.062, neckH: 0.14,
    headR: 0.136, headY: 1.80, headStretch: 1.24,
    capR: 0.186, capTilt: 0.06, hat: 'ushanka',
    hollow: true,
    browTilt: -0.24, moustache: 'thin', noseScale: 0.85, doubleChin: false, goldTooth: true,
  },
  // The second crew reuses the same builder with a few switches: tidy / young (clean face, pressed
  // kit, the revolver at the hip) and an old heavy man (militia grey-blue, the white baton, cuffs).
  // КАПИШОН: thin, tall for his age, uniform too neat, cap straight, eager.
  kapiszon: {
    skin: C.skinYoung, skinShade: C.skinYoungShade,
    hipY: 0.84, legLen: 0.80, legR: 0.082, legSpread: 0.105,
    boot: [0.15, 0.11, 0.28],
    torso: [0.42, 0.70, 0.27], torsoY: 1.19,
    armLen: 0.68, armR: 0.068, shoulderY: 1.50, shoulderX: 0.245,
    neckY: 1.59, neckR: 0.058, neckH: 0.12,
    headR: 0.132, headY: 1.74, headStretch: 1.12,
    capR: 0.150, capTilt: 0, hat: 'cap',
    hollow: false, young: true, tidy: true,
    coatColor: C.tidyCoat, coatDark: C.tidyCoatDark, trousers: C.tidyCoatDark, belt: C.tidyBelt,
    capColors: { crown: C.tidyCapCrown, top: C.tidyCapTop },
    browTilt: 0.04, moustache: 'none', noseScale: 0.75, doubleChin: false, goldTooth: false,
    holster: true,
  },
  // МУСОР: old, wide and heavy, belly over the belt, jowls. A militia-grey coat, a big flat cap,
  // the white rubber baton and the handcuffs on his belt.
  musor: {
    skin: C.skinDried, skinShade: C.skinDriedShade,
    hipY: 0.80, legLen: 0.76, legR: 0.115, legSpread: 0.15,
    boot: [0.18, 0.12, 0.31],
    torso: [0.66, 0.70, 0.44], torsoY: 1.16,
    armLen: 0.62, armR: 0.095, shoulderY: 1.43, shoulderX: 0.37,
    neckY: 1.52, neckR: 0.10, neckH: 0.09,
    headR: 0.165, headY: 1.66, headStretch: 0.98,
    capR: 0.19, capTilt: -0.05, hat: 'cap',
    hollow: false, old: true, belly: 0.13, slyEyes: true, stubbleDays: 3,
    coatColor: C.oldCoat, coatDark: C.oldCoatDark, trousers: C.oldTrousers,
    capColors: { crown: C.oldCapCrown, top: C.oldCapTop },
    browTilt: 0.18, moustache: 'thin', noseScale: 1.05, doubleChin: false, goldTooth: false,
    whiteBaton: true, cuffs: true,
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
// A drinker's face, spelled out in small flat shapes: yellowed half-shut eyes under heavy
// lids and brows, bags, a bulbous red nose with nostrils, a moustache, a slack mouth,
// stubble, grey hair at the temples. Nothing here is subtle, because in fog at night
// subtle is invisible. Positions are in units of the head radius R, and every feature is
// set onto the curved surface of the head, so nothing floats in front of it or sinks in.
function buildFace(parent, v) {
  const R = v.headR;
  const sy = v.headStretch;
  const surf = (x, y) => 0.95 * R * Math.sqrt(Math.max(0.05, 1 - (x / R) ** 2 - (y / (R * sy)) ** 2));
  const put = (mesh, xr, yr, lift = 0) => {
    const x = xr * R, y = yr * R * sy;
    mesh.position.set(x, y, surf(x, y) + lift * R);
    mesh.rotation.y += Math.asin(THREE.MathUtils.clamp(xr, -0.9, 0.9)) * 0.6;   // follow the curve
    parent.add(mesh);
    return mesh;
  };
  const b = (w, h, d, color) => box(w * R, h * R, d * R, color);
  const ball = (r, color, w = 8, h = 6) => new THREE.Mesh(new THREE.SphereGeometry(r * R, w, h), mat(color));

  // --- eyes, lids, bags, brows ---
  // sly: small, narrow, cunning eyes (МУСОР): a tiny socket, a sliver of white, a pupil that
  // looks sideways, the lid pulled low. The others have the big tired drinker's eyes.
  const sly = !!v.slyEyes;
  for (const s of [-1, 1]) {
    put(sly ? b(0.32, 0.17, 0.10, v.skinShade) : b(0.46, 0.28, 0.10, v.skinShade), s * 0.38, sly ? 0.13 : 0.15);   // the socket, in shadow
    put(sly ? b(0.19, 0.06, 0.06, C.eyeWhite) : b(0.30, 0.12, 0.06, C.eyeWhite), s * 0.38, sly ? 0.125 : 0.14, 0.04);   // yellowed white
    put(sly ? b(0.08, 0.06, 0.04, C.eye) : b(0.12, 0.11, 0.04, C.eye), s * (sly ? 0.40 : 0.35), sly ? 0.125 : 0.135, 0.075);   // pupil: sly ones look aside
    put(sly ? b(0.30, 0.09, 0.08, v.skin) : b(0.36, 0.09, 0.08, v.skin), s * 0.38, sly ? 0.17 : 0.215, 0.06);   // heavy lid over the top half
    if (sly) put(b(0.26, 0.05, 0.07, v.skin), s * 0.38, 0.085, 0.06);   // the lower lid pushed up: a slit
    if (!v.young) {
      put(b(0.36, 0.09, 0.08, v.skinShade), s * 0.38, 0.03, 0.04);       // the bag underneath
      put(b(0.28, 0.03, 0.04, C.mouth), s * 0.38, -0.02, 0.07);          // ...and its fold
    }
    // Brows: knitted down on the swollen one (angry), lifted inward on the dried one (sad).
    const brow = put(b(0.44, 0.10, 0.12, C.brow), s * 0.40, sly ? 0.28 : 0.33, 0.06);
    brow.rotation.z = s * v.browTilt;
    // Crow's feet at the outer corners.
    for (const k of v.young ? [] : [-1, 1]) {
      const line = put(b(0.16, 0.025, 0.03, C.mouth), s * 0.70, 0.14 + k * 0.06, 0.01);
      line.rotation.z = s * k * 0.35;
    }
    // Ears, too big and sticking out, with a shaded hollow. The cap rests on them.
    parent.add(at(box(R * 0.12, R * 0.36, R * 0.24, v.skin), s * R * 1.0, R * 0.02 * sy, 0));
    parent.add(at(box(R * 0.04, R * 0.22, R * 0.14, v.skinShade), s * R * 1.06, R * 0.02 * sy, R * 0.01));
    // Grey hair at the temples, sticking out under the cap.
    parent.add(at(box(R * 0.14, R * 0.32, R * 0.50, v.young ? C.stubble : C.hair), s * R * 0.93, R * 0.30 * sy, -R * 0.12));
  }
  if (!v.hollow && !v.young) {
    // Two vertical frown lines between the brows.
    for (const s of [-1, 1]) put(b(0.03, 0.13, 0.04, C.mouth), s * 0.07, 0.28, 0.05);
  }

  // --- nose: bridge, bulb, red tip, wings and nostrils ---
  const n = v.noseScale;
  put(b(0.16 * n, 0.30, 0.16, v.skin), 0, 0.14, 0.06);
  put(ball(0.25 * n, C.nose), 0, -0.06, 0.14 * n);
  put(ball(0.19 * n, v.young ? C.nose : C.noseTip, 7, 5), 0, -0.12, 0.24 * n);
  for (const s of [-1, 1]) {
    put(ball(0.12 * n, C.nose, 6, 5), s * 0.15 * n, -0.15, 0.10);
    put(b(0.07, 0.04, 0.05, C.nostril), s * 0.08, -0.29, 0.17 * n);
  }

  // --- cheeks: burst veins on the swollen one, hollows under a cheekbone on the dried one ---
  for (const s of [-1, 1]) {
    if (v.hollow) {
      put(b(0.30, 0.46, 0.08, v.skinShade), s * 0.58, -0.14, 0.0);
      put(b(0.30, 0.08, 0.08, v.skin), s * 0.56, 0.10, 0.03);
    } else if (!v.young && !v.stubbleDays) {   // (the stubbly one has a pale, tired face instead of a drinker's red one)
      put(b(0.40, 0.28, 0.06, C.capillaries), s * 0.58, -0.08, 0.0);
      for (const [dx, dy] of [[0.0, 0.04], [0.10, -0.06], [-0.08, -0.10], [0.06, -0.16]]) {
        put(b(0.06, 0.04, 0.03, C.veins), s * (0.58 + dx), -0.08 + dy, 0.04);
      }
    }
  }

  // --- three days of stubble: a grey-black shadow over the cheeks, the lip, the chin and the throat ---
  if (v.stubbleDays) {
    for (const s of [-1, 1]) {
      put(b(0.26, 0.20, 0.04, C.stubble), s * 0.50, -0.27, 0.02);
      put(b(0.10, 0.22, 0.04, C.stubble), s * 0.80, -0.16, -0.02);   // sideburns down to the jaw
    }
    put(b(0.56, 0.10, 0.06, C.stubble), 0, -0.31, 0.10);
    put(b(0.46, 0.18, 0.06, C.stubble), 0, -0.64, 0.04);
  }

  // --- moustache ---
  if (v.moustache === 'walrus') {
    put(b(0.62, 0.15, 0.14, C.moustache), 0, -0.33, 0.10);
    for (const s of [-1, 1]) {
      const end = put(b(0.13, 0.28, 0.12, C.moustache), s * 0.30, -0.45, 0.06);
      end.rotation.z = s * 0.18;
    }
  } else if (v.moustache !== 'none') {
    put(b(0.46, 0.05, 0.07, C.moustache), 0, -0.32, 0.08);
  }

  // --- mouth: the dried one's jaw hangs open, and there is a gold tooth in it ---
  const mouthH = v.goldTooth ? 0.11 : v.young ? 0.035 : 0.06;
  put(b(0.42, mouthH, 0.06, C.mouth), 0, -0.45, 0.02);
  if (!v.young) put(b(0.34, 0.06, 0.06, C.lip), 0, -0.45 - mouthH / 2 - 0.03, 0.04);  // lower lip, thick and slack
  for (const s of [-1, 1]) {
    const corner = put(b(0.08, 0.035, 0.05, C.mouth), s * 0.23, -0.49, 0.02);
    corner.rotation.z = -s * 0.6;                                         // turned down
  }
  if (v.goldTooth) put(b(0.08, 0.07, 0.03, C.goldTooth), 0.08, -0.44, 0.05);

  // --- stubble over the jaw, a double chin, and the back of the head ---
  if (!v.young) {
    const jaw = ball(0.72, C.stubble, 9, 6);
    jaw.scale.set(1.0, 0.42, 0.72);
    parent.add(at(jaw, 0, -R * 0.60 * sy, R * 0.30));
  }
  if (v.doubleChin) {
    const chin = ball(0.60, v.skinShade);
    chin.scale.set(1.05, 0.42, 0.75);
    parent.add(at(chin, 0, -R * 0.86, R * 0.28));
    // Rolls of neck at the back, under the cap.
    for (let i = 0; i < 2; i++) {
      parent.add(at(box(R * (1.1 - i * 0.15), R * 0.14, R * 0.30, i ? v.skinShade : v.skin),
        0, -R * (0.70 + i * 0.16), -R * 0.62));
    }
  }
  // Grey hair across the back, so from behind he is still somebody.
  parent.add(at(box(R * 1.5, R * 0.40, R * 0.40, v.young ? C.stubble : C.hair), 0, R * 0.22 * sy, -R * 0.84));
}

// --- headgear ---------------------------------------------------------------
// Late-Soviet railway cap, the 1980s pattern: a LOW crown with a slight saddle, black
// band, black lacquered peak pointing down, gilt chin cord, the railway wings on the
// crown and an oval cockade. Nothing tall or flared — that read as a toy soldier.
function buildCap(v) {
  const cap = new THREE.Group();
  const R = v.capR;

  const crown = cyl(R * 1.17, R * 1.0, 0.085, v.capColors?.crown ?? C.capCrown, 14);
  at(crown, 0, 0.030, -0.006);
  crown.rotation.x = -0.07;                       // front lifted a little: the saddle
  cap.add(crown);
  const top = cyl(R * 1.17, R * 1.17, 0.010, v.capColors?.top ?? C.capCrownTop, 14);
  at(top, 0, 0.074, -0.004);
  top.rotation.x = -0.07;
  cap.add(top);

  cap.add(at(cyl(R * 1.02, R * 1.02, 0.046, C.capBand, 14), 0, -0.022, 0));

  const peak = cyl(R * 1.05, R * 1.05, 0.014, C.capPeak, 14);
  at(peak, 0, -0.052, R * 0.50);
  peak.scale.z = 0.62;
  peak.rotation.x = 0.30;                         // pulled down over the eyes
  cap.add(peak);

  // Gilt chin cord across the band, the one bit of shine left on him.
  const cord = cyl(0.006, 0.006, R * 1.6, C.brass, 5);
  cord.rotation.z = Math.PI / 2;
  at(cord, 0, -0.036, R * 0.99);
  cap.add(cord);
  for (const s of [-1, 1]) cap.add(at(box(0.016, 0.016, 0.008, C.brass), s * R * 0.80, -0.036, R * 0.74));

  // Oval cockade on the band: brass rim, green centre.
  const rim = cyl(0.022, 0.022, 0.008, C.brass, 8);
  rim.rotation.x = Math.PI / 2;
  rim.scale.set(1, 1, 1.25);
  cap.add(at(rim, 0, -0.012, R * 1.03));
  const centre = cyl(0.013, 0.013, 0.010, C.cockade, 8);
  centre.rotation.x = Math.PI / 2;
  cap.add(at(centre, 0, -0.012, R * 1.04));
  // The railway wings on the front of the crown.
  for (const s of [-1, 1]) {
    const wing = box(0.040, 0.010, 0.004, C.brass);
    at(wing, s * 0.022, 0.040, R * 1.08);
    wing.rotation.z = s * 0.25;
    cap.add(wing);
  }
  return cap;
}

// A fur ushanka, flaps tied up on top: the winter night-shift hat of every watchman from
// 1975 to 2005. Fake fur, a dark leatherette crown and a small cockade pinned on the front.
function buildUshanka(v) {
  const hat = new THREE.Group();
  const R = v.headR;
  const sy = v.headStretch;

  const crown = cyl(R * 1.12, R * 1.16, 0.13, C.hatTop, 12);
  at(crown, 0, R * sy * 0.66, -R * 0.02);
  hat.add(crown);

  // Turned-up fur front, a little lopsided.
  const front = box(R * 2.45, 0.110, 0.075, C.fur);
  at(front, 0, R * sy * 0.50, R * 1.00);
  front.rotation.x = -0.22;
  front.rotation.z = 0.04;
  hat.add(front);
  // Ear flaps folded up along the sides, and the back flap.
  for (const s of [-1, 1]) {
    const flap = box(0.070, 0.125, R * 1.95, C.fur);
    at(flap, s * R * 1.16, R * sy * 0.55, -R * 0.05);
    flap.rotation.z = s * 0.10;
    hat.add(flap);
  }
  hat.add(at(box(R * 2.30, 0.120, 0.070, C.fur), 0, R * sy * 0.52, -R * 1.08));
  // The tie strings, knotted on top where the flaps meet.
  hat.add(at(box(R * 1.5, 0.008, 0.012, C.furDark), 0, R * sy * 0.66 + 0.067, -R * 0.02));
  hat.add(at(box(0.024, 0.018, 0.024, C.furDark), 0, R * sy * 0.66 + 0.074, -R * 0.02));

  // Small cockade on the fur front.
  const badge = cyl(0.016, 0.016, 0.008, C.brass, 8);
  badge.rotation.x = Math.PI / 2 - 0.22;
  hat.add(at(badge, 0, R * sy * 0.52, R * 1.09));
  const dot = cyl(0.009, 0.009, 0.010, C.cockade, 8);
  dot.rotation.x = Math.PI / 2 - 0.22;
  hat.add(at(dot, 0, R * sy * 0.52, R * 1.10));
  return hat;
}

// --- the jacket, in detail ----------------------------------------------------
// A quilted black work jacket (бушлат) on a zip, the kind issued to every guard and
// stoker in the country: fake-fur collar, stitched quilting, a cheap yellow-on-black
// ОХРАНА patch, collar tabs — one of them gone — and a knitted sweater at the neck.
function buildCoatDetail(body, v) {
  const [tw, th, td] = v.torso;
  const front = td / 2 + 0.006;
  const top = v.torsoY + th / 2;

  // Horizontal quilting all the way round.
  for (let i = 1; i <= 4; i++) {
    body.add(at(box(tw * 1.008, 0.009, td * 1.008, C.quilt), 0, v.torsoY - th / 2 + (th * i) / 5, 0));
  }
  // Zip down the front, a little off centre, open at the throat.
  body.add(at(box(0.012, th * 0.82, 0.008, C.zip), 0.018, v.torsoY - th * 0.07, front));
  body.add(at(box(0.016, 0.028, 0.010, C.zip), 0.018, top - th * 0.17, front + 0.004));   // the pull

  // Knitted sweater collar round the neck, and the fur collar of the jacket over it.
  body.add(at(cyl(v.neckR * 1.45, v.neckR * 1.6, 0.06, C.sweater, 9), 0, top + 0.02, 0.01));
  body.add(at(box(tw * 0.92, 0.048, td * 0.96, C.collarFur), 0, top - 0.004, -0.004));
  for (const s of [-1, 1]) {
    const lap = box(tw * 0.16, 0.10, 0.022, C.collarFur);   // collar points, falling forward
    at(lap, s * tw * 0.15, top - 0.05, front + 0.004);
    lap.rotation.z = s * 0.35;
    body.add(lap);
  }
  // Collar tabs with the hammer-and-wrench pin. The right one fell off years ago.
  const tab = box(0.040, 0.026, 0.006, C.coatDark);
  at(tab, -tw * 0.27, top - 0.09, front + 0.006);
  tab.rotation.z = 0.35;
  body.add(tab);
  body.add(at(box(0.012, 0.012, 0.006, C.brass), -tw * 0.27, top - 0.09, front + 0.010));
  if (v.tidy) {
    // Nothing has fallen off him yet: the second tab, with a shiny badge.
    const tab2 = box(0.040, 0.026, 0.006, C.coatDark);
    at(tab2, tw * 0.27, top - 0.09, front + 0.006);
    tab2.rotation.z = -0.35;
    body.add(tab2);
    body.add(at(box(0.012, 0.012, 0.006, C.tidyBadge), tw * 0.27, top - 0.09, front + 0.010));
  }

  // ОХРАНА patch on the left chest: black, with a yellow line where the letters are.
  body.add(at(box(tw * 0.30, 0.050, 0.006, C.patch), -tw * 0.24, v.torsoY + th * 0.18, front));
  body.add(at(box(tw * 0.24, 0.014, 0.004, C.patchText), -tw * 0.24, v.torsoY + th * 0.18, front + 0.004));
  // A veteran-of-labour pin below it, crooked. The real medals are in a drawer at home.
  const ribbon = box(0.022, 0.030, 0.006, C.ribbon);
  at(ribbon, -tw * 0.30, v.torsoY + th * 0.06, front);
  ribbon.rotation.z = 0.25;
  body.add(ribbon);
  body.add(at(cyl(0.012, 0.012, 0.006, C.brass, 7), -tw * 0.30, v.torsoY + th * 0.02, front));

  // Two lower patch pockets; the right flap torn and hanging.
  for (const s of [-1, 1]) {
    body.add(at(box(tw * 0.26, th * 0.22, 0.010, C.coatDark), s * tw * 0.26, v.torsoY - th * 0.26, front));
    const flap = box(tw * 0.27, 0.030, 0.014, C.coat);
    at(flap, s * tw * 0.26, v.torsoY - th * 0.14, front + 0.004);
    if (s > 0 && !v.tidy) flap.rotation.z = -0.45;   // the tidy one's flaps are pressed
    body.add(flap);
  }

  // Keys on the belt. He jingles before you ever see him.
  const keys = new THREE.Group();
  at(keys, tw * 0.30, v.hipY - 0.02, front - 0.01);
  keys.add(at(cyl(0.020, 0.020, 0.005, C.brass), 0, 0, 0));
  for (let i = 0; i < 3; i++) {
    const k = box(0.008, 0.055, 0.003, C.zip);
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
  const whistle = cyl(0.011, 0.011, 0.05, C.torch, 6);
  at(whistle, -0.075, top - 0.175, front + 0.004);
  whistle.rotation.x = Math.PI / 2;
  body.add(whistle);

  // The hem, worn through.
  body.add(at(box(tw * 1.01, 0.03, td * 1.01, C.coatDark), 0, v.torsoY - th / 2 + 0.012, 0));
}

// Handcuffs hanging off the belt at the left hip: two steel rings and a short chain.
function addCuffs(body, v) {
  const g = new THREE.Group();
  g.name = 'hipCuffs';   // the cuffing scene hides them while he holds them in his hand
  at(g, -v.torso[0] * 0.30, v.hipY - 0.02, v.torso[2] / 2 + 0.02);
  for (const dx of [-0.035, 0.035]) {
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.03, 0.007, 5, 10), mat(C.cuffSteel));
    at(ring, dx, -0.04, 0);
    g.add(ring);
  }
  g.add(at(box(0.07, 0.010, 0.010, C.cuffSteel), 0, -0.01, 0));
  body.add(g);
  return g;
}

// A leather holster on the right hip with the revolver's grip sticking up out of it.
function addHolster(body, v) {
  const g = new THREE.Group();
  at(g, v.torso[0] / 2 + 0.03, v.hipY - 0.04, 0.03);
  g.add(box(0.05, 0.16, 0.09, C.holster));
  g.add(at(box(0.026, 0.07, 0.04, C.revolverGrip), 0, 0.10, -0.01));
  body.add(g);
}

// A closed fist at the end of an arm, with the knuckles on the outside (side = -1 for the
// left hand, +1 for the right) and the thumb wrapped over the top. Whatever he holds is
// added to the returned group and runs straight through the middle of the fist.
function fist(arm, v, side) {
  const g = new THREE.Group();
  g.position.y = -v.armLen - 0.035;
  g.add(box(v.armR * 2.0, 0.09, v.armR * 2.1, v.skin));
  g.add(at(box(0.026, 0.085, v.armR * 2.0, v.skinShade), side * v.armR * 1.05, 0, 0));
  g.add(at(box(v.armR * 1.2, 0.024, 0.04, v.skin), -side * v.armR * 0.2, 0.05, v.armR * 0.75));
  arm.add(g);
  return g;
}

// Resting angles of the arms. The torch arm is held out in front so the beam leads the way;
// the baton arm hangs and swings.
const TORCH_ARM = -0.38;
const STRIKE_RAISED = -2.75;     // baton above and slightly behind the head
const FIRE_ARM = -2.25;          // the revolver arm raised to the sky
const STRIKE_DOWN = -0.85;       // the end of the blow: arm forward, baton level

export function createGuard(variantName = 'kaban') {
  const v = VARIANTS[variantName] ?? VARIANTS.kaban;
  const guard = new THREE.Group();
  const body = new THREE.Group();          // bob and sway go here, so the AI can own position
  guard.add(body);

  // --- legs (tracksuit bottoms, not regulation) ---
  const legs = [];
  for (const side of [-1, 1]) {
    const leg = limb(v.legR, v.legLen, v.trousers ?? C.tracksuit);
    leg.position.set(side * v.legSpread, v.hipY, 0);
    // Two white side stripes: tracksuit bottoms, because they are the only trousers he has left.
    // (Two, not three: three is a real brand's mark, and we keep real brands out of our art.)
    for (const k of v.trousers ? [] : [-0.5, 0.5]) {
      const stripe = box(0.010, v.legLen * 0.92, 0.008, C.stripe);
      at(stripe, side * v.legR * 0.97, -v.legLen / 2, k * 0.022);
      leg.add(stripe);
    }
    // The hem bunches over the boot.
    leg.add(at(new THREE.Mesh(new THREE.CylinderGeometry(v.legR * 1.22, v.legR * 1.1, 0.07, 8), mat(v.trousers ?? C.tracksuit)),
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
  let hipCuffs = null;
  const leashAnchor = new THREE.Object3D();      // the dog's lead is tied to his belt
  if (v.jacket) {
    // Kaban: the jacket hangs open over his belly (src/raid/guardJacket.js).
    leashAnchor.position.copy(buildOpenJacket(body, v).leashAt);
  } else {
    const torso = box(v.torso[0], v.torso[1], v.torso[2], v.coatColor ?? C.coat);
    torso.position.y = v.torsoY;
    body.add(torso);
    const belt = box(v.torso[0] * 1.02, 0.07, v.torso[2] * 1.02, v.belt ?? C.belt);
    belt.position.y = v.hipY + 0.06;
    body.add(belt);
    const buckle = box(0.07, 0.055, 0.02, C.buckle);
    buckle.position.set(0, v.hipY + 0.06, v.torso[2] / 2 + 0.01);
    body.add(buckle);
    leashAnchor.position.set(-v.torso[0] / 2 - 0.012, v.hipY + 0.05, 0.05);
    body.add(at(new THREE.Mesh(new THREE.TorusGeometry(0.022, 0.006, 5, 10), mat(C.brass)),
      -v.torso[0] / 2 - 0.006, v.hipY + 0.06, 0.05));
    buildCoatDetail(body, v);
    if (v.belly) {
      // An old man's belly over the belt: one soft shape, wider than deep, hiding the buckle.
      const belly = new THREE.Mesh(new THREE.SphereGeometry(1, 10, 8), mat(v.coatColor));
      belly.scale.set(v.torso[0] * 0.50, v.torso[1] * 0.34, v.belly);
      body.add(at(belly, 0, v.hipY + 0.20, v.torso[2] / 2 - 0.06));
    }
    if (v.cuffs) hipCuffs = addCuffs(body, v);
    if (v.holster) addHolster(body, v);
    // The bottle in the coat pocket (the tidy young one and the old militiaman have none).
    const bottle = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.18, 7), mat(C.bottle));
    bottle.position.set(v.torso[0] / 2 - 0.08, v.hipY + 0.20, v.torso[2] / 2 - 0.02);
    bottle.rotation.z = 0.12;
    bottle.visible = !v.tidy && !v.old;
    body.add(bottle);
  }
  body.add(leashAnchor);

  // --- left arm: the torch ---
  const armL = limb(v.armR, v.armLen, v.coatColor ?? C.coat);
  armL.position.set(-v.shoulderX, v.shoulderY, 0);
  armL.rotation.x = TORCH_ARM;
  // The OKT armband, worn on the left sleeve.
  armL.add(at(cyl(v.armR * 1.14, v.armR * 1.14, 0.09, C.armband), 0, -v.armLen * 0.30, 0));
  armL.add(at(cyl(v.armR * 1.16, v.armR * 1.16, 0.014, C.armbandStripe), 0, -v.armLen * 0.30, 0));

  armL.add(at(cyl(v.armR * 1.1, v.armR * 1.1, 0.045, C.cuff), 0, -v.armLen + 0.03, 0));
  const handL = fist(armL, v, -1);
  body.add(armL);

  // The torch runs through the fist and points forward, tilted so that with the arm held
  // out the beam lands a few metres ahead. The light comes out of the lens, not the chest.
  const torch = new THREE.Group();
  torch.rotation.x = 0.55;
  handL.add(torch);
  torch.add(at(rod(0.026, 0.026, 0.22, C.torch, 7), 0, 0, 0.01));       // barrel
  torch.add(at(rod(0.044, 0.030, 0.08, C.torch, 9), 0, 0, 0.155));      // head, wider at the front
  torch.add(at(rod(0.020, 0.020, 0.02, C.belt, 6), 0, 0, -0.105));      // end cap
  const lens = new THREE.Mesh(
    new THREE.CylinderGeometry(0.038, 0.038, 0.006, 9),
    new THREE.MeshBasicMaterial({ color: C.lens }),                      // own material: it switches
  );
  lens.rotation.x = Math.PI / 2;
  torch.add(at(lens, 0, 0, 0.197));

  // The beam's pivot sits on the lens. The AI sways it while he is drunk and drops it to
  // the ground while he drinks, and that sway is the main thing the player reads.
  const beamPivot = new THREE.Group();
  beamPivot.position.z = 0.2;
  torch.add(beamPivot);
  // How far it reaches is a balance number (src/data/guards.js): the longer the beam, the
  // earlier you see where he is looking, and the further he sees you.
  const L = T.beamLength;
  const light = new THREE.SpotLight(C.beam, T.beamIntensity, T.beamRange, THREE.MathUtils.degToRad(32), 0.45, 1.2);
  const target = new THREE.Object3D();
  target.position.set(0, 0, L);
  beamPivot.add(light, target);
  light.target = target;
  // A soft, fading, dithered cone so the beam is visible in fog — this is how the player
  // sees the sway. Its look is in torchBeam.js. The pool is the patch of light where it lands.
  const cone = createBeamCone(L);
  const pool = createBeamPool();
  cone.rotation.x = -Math.PI / 2;          // apex at the lens, opening forward
  cone.position.z = L / 2;
  cone.userData.beamLength = L;          // the grey-room viewer shrinks it to fit its small room
  beamPivot.add(cone);

  // --- right arm: the baton ---
  const armR = limb(v.armR, v.armLen, v.coatColor ?? C.coat);
  armR.position.set(v.shoulderX, v.shoulderY, 0);
  armR.add(at(cyl(v.armR * 1.1, v.armR * 1.1, 0.045, C.cuff), 0, -v.armLen + 0.03, 0));
  const handR = fist(armR, v, 1);
  body.add(armR);

  // Black rubber baton. At rest it hangs down and forward from the fist; raised for a blow
  // it points at the sky, which is the clearest warning the player gets.
  const baton = new THREE.Group();
  baton.rotation.x = 1.1;
  handR.add(baton);
  const batonColor = v.whiteBaton ? C.batonWhite : C.baton;
  const gripColor = v.whiteBaton ? C.batonWhiteGrip : C.batonGrip;
  baton.add(at(rod(0.019, 0.019, 0.46, batonColor, 7), 0, 0, 0.21));      // shaft
  baton.add(at(rod(0.023, 0.023, 0.13, gripColor, 7), 0, 0, -0.03));  // ribbed grip
  if (v.whiteBaton) {
    // PR-73: a short side handle on the grip, and a thicker tip.
    const side = cyl(0.014, 0.014, 0.12, gripColor, 6);
    side.rotation.z = Math.PI / 2;
    baton.add(at(side, 0.05, 0, 0.05));
    baton.add(at(rod(0.026, 0.026, 0.06, batonColor, 7), 0, 0, 0.43));
  }
  baton.add(at(rod(0.030, 0.030, 0.012, C.batonGrip, 8), 0, 0, 0.04));  // guard ring
  baton.add(at(rod(0.016, 0.016, 0.04, C.belt, 6), 0, 0, -0.11));       // pommel

  // The blank-firing revolver (kapiszon only): shown in his fist instead of the baton while he fires into the air.
  let revolver = null, flash = null, flashLight = null;
  if (v.holster) {
    revolver = new THREE.Group();
    revolver.rotation.x = 1.32;             // arm raised: it points up and forward
    revolver.visible = false;
    revolver.add(at(rod(0.014, 0.014, 0.16, C.revolver, 6), 0, 0.02, 0.12));       // barrel
    revolver.add(at(rod(0.030, 0.030, 0.07, C.revolver, 8), 0, 0.01, 0.03));       // cylinder
    revolver.add(at(box(0.026, 0.09, 0.04, C.revolverGrip), 0, -0.05, -0.03));     // grip
    flash = new THREE.Mesh(new THREE.ConeGeometry(0.05, 0.22, 6), new THREE.MeshBasicMaterial({ color: C.muzzleFlash }));
    flash.rotation.x = Math.PI / 2;
    flash.position.set(0, 0.02, 0.30);
    flash.visible = false;
    revolver.add(flash);
    flashLight = new THREE.PointLight(C.muzzleFlash, 0, 16, 1.6);   // stays in the scene at zero (see setTorch)
    flashLight.position.set(0, 0.02, 0.3);
    revolver.add(flashLight);
    handR.add(revolver);
  }

  // A small faceted glass, held instead of the baton when he sits drinking in the hut.
  // Tilted so it is upright with the arm resting on the table, and tips when he drinks.
  const glass = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.025, 0.08, 7),
    new THREE.MeshLambertMaterial({ color: C.lens, transparent: true, opacity: 0.55 }));
  glass.position.set(0, -0.02, 0.05);
  glass.rotation.x = 1.0;
  glass.visible = false;
  handR.add(glass);

  // --- neck and head: forward head, rounded shoulders. He never stands straight ---
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(v.neckR, v.neckR, v.neckH, 7), mat(v.skinShade));
  neck.position.set(0, v.neckY, 0.01);
  body.add(neck);

  const headPivot = new THREE.Group();
  headPivot.position.set(0, v.headY, 0.03);
  headPivot.rotation.x = 0.16;                                      // head carried forward
  const head = new THREE.Mesh(new THREE.SphereGeometry(v.headR, 14, 10), mat(v.skin));
  head.scale.set(1, v.headStretch, 0.95);
  headPivot.add(head);

  buildFace(headPivot, v);
  // The papirosa in the corner of his mouth (hidden until he smokes), set on the head's
  // surface the same way the face features are.
  const R = v.headR, sy = v.headStretch;
  const surf = (x, y) => 0.95 * R * Math.sqrt(Math.max(0.05, 1 - (x / R) ** 2 - (y / (R * sy)) ** 2));
  const smoke = addCigarette(guard, headPivot, R, sy, surf);

  if (v.hat === 'ushanka') {
    const hat = buildUshanka(v);
    hat.rotation.z = v.capTilt;
    headPivot.add(hat);
  } else {
    const cap = buildCap(v);
    cap.position.y = v.headR * v.headStretch * 0.80;
    cap.rotation.z = v.capTilt;
    cap.rotation.y = 0.08;
    headPivot.add(cap);
  }
  body.add(headPivot);
  guard.add(pool);   // flat patch of light: clipBeam moves it to where the beam lands

  guard.userData = {
    variant: variantName,
    height: v.headY + v.headR * v.headStretch + 0.16,
    parts: {
      body, legL: legs[0], legR: legs[1], armL, armR, headPivot,
      handL, handR, hipCuffs, torch, baton, glass, lens, beamPivot, light, cone, pool, leashAnchor, revolver, flash, flashLight,
    },
    phase: Math.random() * 6.28,
    sway: Math.random() * 6.28,
    strikeAngle: null,
    strikeLean: 0,
    hipY: v.hipY,
    aimK: 0,        // 0..1: arm raised with the revolver (setFiring)
    seated: null,   // null | 'sleep' | 'drink' — see setSeated()
    sip: 0,         // 0..1, how far the glass is raised while drinking
    smoke,          // the cigarette and its smoke (guardSmoke.js)
    smoking: false,
  };
  // Kaban wears the hand-made PS1 model over these boxes (src/raid/guardSkinPs1.js).
  if (PS1_SKIN_VARIANTS.includes(variantName)) applyPs1Skin(guard);
  return guard;
}

// Walk cycle plus the two things that make him recognisable before you see his face:
// an uneven step from the bad knee, and a slow drunk sway that never stops.
// speedScale is how fast he is going relative to a normal patrol walk.
export function animateGuard(guard, dt, moving, speedScale = 1) {
  const u = guard.userData;
  const p = u.parts;
  u.phase += dt * (moving ? 4.6 * speedScale : 0);
  u.sway += dt;

  const s = Math.sin(u.phase);
  p.legL.rotation.x = s * 0.52;
  p.legR.rotation.x = -s * 0.30;          // the bad knee swings less
  p.legL.rotation.z = 0;
  p.legR.rotation.z = 0;
  p.headPivot.rotation.x = 0.16;          // head carried forward
  p.armL.rotation.x = TORCH_ARM + s * 0.06;   // the torch arm stays out in front
  const aimed = u.aimK > 0 ? THREE.MathUtils.lerp(s * 0.30, FIRE_ARM, u.aimK) : s * 0.30;
  p.armR.rotation.x = u.strikeAngle ?? aimed;

  // The dip is deeper on the bad leg, so the limp reads from a distance and in footsteps.
  const dip = Math.max(0, -s) * 0.030 + Math.max(0, s) * 0.012;
  p.body.position.y = -dip;
  p.body.rotation.z = Math.sin(u.sway * 1.25) * 0.038;
  p.body.rotation.x = Math.sin(u.sway * 0.7) * 0.016 + u.strikeLean;
  // The head lolls a beat behind the body — he is not entirely in command of it.
  p.headPivot.rotation.z = Math.sin(u.sway * 1.25 - 0.7) * 0.055;
  p.headPivot.rotation.y = Math.sin(u.sway * 0.55) * 0.10;
  if (u.seated) seatedPose(u, p);
  animateSmoking(guard, dt);
}

// Sitting in the hut. His hips land on a seat about 0.46 m high, legs sprawled forward
// (there is no knee joint, so he sits like a man who has given up). Asleep: leaning back,
// chin on his chest, torch forgotten in his lap. Drinking: leaning on the table, glass
// going up to his mouth whenever the AI raises u.sip.
const SEAT_Y = 0.46;
function seatedPose(u, p) {
  p.body.position.y = SEAT_Y - u.hipY;
  p.legL.rotation.x = -1.3;
  p.legR.rotation.x = -1.22;
  p.legL.rotation.z = -0.14;
  p.legR.rotation.z = 0.12;
  if (u.seated === 'sleep') {
    p.body.position.y += Math.sin(u.sway * 1.6) * 0.008;   // slow breathing
    p.body.rotation.x = -0.26;
    p.body.rotation.z = 0.06;
    p.headPivot.rotation.x = 0.75;
    p.headPivot.rotation.z = 0.28;
    p.headPivot.rotation.y = 0;
    p.armL.rotation.x = -0.4;
    p.armR.rotation.x = -0.12;
  } else {
    const k = u.sip;
    p.body.rotation.x = 0.1 - k * 0.12;
    p.armL.rotation.x = -0.95;                             // torch hand resting on the table
    p.armR.rotation.x = -0.95 - k * 1.25;
    p.headPivot.rotation.x = 0.2 - k * 0.55;               // head goes back with the glass
  }
}

/** Sit him down ('sleep' or 'drink') or stand him up (null). */
export function setSeated(guard, mode) {
  const u = guard.userData;
  u.seated = mode;
  u.sip = 0;
  u.parts.baton.visible = mode !== 'drink';
  u.parts.glass.visible = mode === 'drink';
}

/**
 * Torch on or off. Off, the light stays in the scene at zero (switching a light in and
 * out of a scene makes every material rebuild, which stutters), the cone goes and the
 * glass goes dark. He switches it off whenever he settles down: sitting, a smoke.
 */
export function setTorch(guard, on) {
  const p = guard.userData.parts;
  p.light.intensity = on ? T.beamIntensity : 0;
  p.cone.visible = on;
  if (!on) hideBeamPool(p.pool);
  p.lens.material.color.setHex(on ? C.lens : C.lensOff);
}

/** The papirosa: lit and in his mouth, or not. The smoke cycle is in guardSmoke.js. */
export function setSmoking(guard, on) {
  guard.userData.smoking = on;
}

/** Raises the revolver (k 0..1; 0 puts the baton back in his fist). Kapiszon only; harmless on the others. */
export function setFiring(guard, k) {
  const u = guard.userData, p = u.parts;
  if (!p.revolver) return;
  u.aimK = k;
  p.revolver.visible = k > 0;
  p.baton.visible = k <= 0 && u.seated !== 'drink';
}

/** The muzzle flash: a cone and a point light for a moment. */
export function setMuzzleFlash(guard, on) {
  const p = guard.userData.parts;
  if (!p.flash) return;
  p.flash.visible = on;
  p.flashLight.intensity = on ? 14 : 0;
}

// The baton blow, in three phases, each driven by k from 0 to 1:
// 'windup' raises it overhead (slowly — this is the tell), 'strike' brings it down fast,
// 'recover' lowers the arm. Pass phase = null to hand the arm back to the walk cycle.
export function setStrikePose(guard, phase, k = 0) {
  const u = guard.userData;
  const lerp = THREE.MathUtils.lerp;
  const ease = k * k * (3 - 2 * k);
  if (!phase) { u.strikeAngle = null; u.strikeLean = 0; return; }
  if (phase === 'windup') {
    u.strikeAngle = lerp(0, STRIKE_RAISED, ease);
    u.strikeLean = -0.08 * ease;                     // leans back to load the swing
  } else if (phase === 'strike') {
    u.strikeAngle = lerp(STRIKE_RAISED, STRIKE_DOWN, k);
    u.strikeLean = lerp(-0.08, 0.18, k);             // and throws his weight into it
  } else {
    u.strikeAngle = lerp(STRIKE_DOWN, 0, ease);
    u.strikeLean = lerp(0.18, 0, ease);
  }
}

// angleDeg sweeps the beam sideways; dropDeg points it at the ground while he drinks.
export function aimBeam(guard, angleDeg, dropDeg = 0) {
  const b = guard.userData.parts.beamPivot;
  b.rotation.y = THREE.MathUtils.degToRad(angleDeg);
  b.rotation.x = THREE.MathUtils.degToRad(dropDeg);
}

export function setBeamOn(guard, on) {
  const p = guard.userData.parts;
  p.light.visible = on;
  p.cone.visible = on;
  if (!on) hideBeamPool(p.pool);
  p.lens.material.color.setHex(on ? C.lens : C.lensOff);
}

/**
 * The visible cone stops where the beam hits something solid (a wall, a wagon, a crate),
 * instead of poking out through the far side. boxes: Box3 list of solid things (the
 * scene's colliders). The light itself is stopped by shadows; this is only the cone.
 */
const _ray = new THREE.Ray(), _hit = new THREE.Vector3();
const _n = new THREE.Vector3(), _c = new THREE.Vector3(), _s = new THREE.Vector3(), _gq = new THREE.Quaternion();
export function clipBeam(guard, boxes) {
  const p = guard.userData.parts;
  const L = p.cone.userData.beamLength;
  p.beamPivot.getWorldPosition(_ray.origin);
  _ray.direction.set(0, 0, 1).transformDirection(p.beamPivot.matrixWorld);
  let reach = L;
  let hitBox = null;
  for (const b of boxes) {
    if (b.containsPoint(_ray.origin)) continue;      // he is standing in it (a doorway, a bush)
    if (_ray.intersectBox(b, _hit)) {
      const d = _hit.distanceTo(_ray.origin);
      if (d < reach) { reach = d; hitBox = b; }
    }
  }
  // Pointed at the ground (he is drinking): the floor, at the height of his feet, stops it too.
  guard.getWorldPosition(_s);
  const rise = _ray.origin.y - _s.y;
  let floorHit = false;
  if (_ray.direction.y < -0.02 && rise > 0) {
    const d = rise / -_ray.direction.y;
    if (d < reach) { reach = d; floorHit = true; hitBox = null; }
  }
  reach = Math.max(0.3, reach);
  p.cone.scale.setScalar(reach / L);
  p.cone.position.z = reach / 2;
  // The light pool: only while the torch is on and the beam really lands on something.
  if (!p.cone.visible) { hideBeamPool(p.pool); return; }
  if (!hitBox && !floorHit) { placeBeamPool(p.pool, false); return; }
  _ray.at(reach, _hit);
  if (floorHit) _n.set(0, 1, 0);
  else {
    // Which face of the box was hit: the axis where the point is furthest out, as a share of the half size.
    hitBox.getCenter(_c);
    hitBox.getSize(_s);
    const dx = (_hit.x - _c.x) / Math.max(_s.x, 1e-4), dy = (_hit.y - _c.y) / Math.max(_s.y, 1e-4), dz = (_hit.z - _c.z) / Math.max(_s.z, 1e-4);
    const ax = Math.abs(dx), ay = Math.abs(dy), az = Math.abs(dz);
    if (ax >= ay && ax >= az) _n.set(Math.sign(dx), 0, 0);
    else if (ay >= az) _n.set(0, Math.sign(dy), 0);
    else _n.set(0, 0, Math.sign(dz));
  }
  // The pool is a child of the guard, so hand it over in the guard's own space.
  guard.worldToLocal(_hit);
  guard.getWorldQuaternion(_gq).invert();
  _n.applyQuaternion(_gq);
  placeBeamPool(p.pool, true, _hit, _n, reach, L);
}
