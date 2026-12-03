// How the siding leaves the main line: a turnout (стрелочный перевод) and gentle curves.
//
// The siding's rails are laid right from the switch toe, on top of the main line, so the
// parts of a real turnout fall out of the geometry: its right rail is the curved stock
// rail, its left rail peels off the main line's left rail (the curved switch blade) and
// crosses the main line's right rail at the frog. On top of that this file adds what makes
// it read as a turnout: tapered blade tips and tie bars at the toe, the cast V of the
// frog, check rails, long shared sleepers, and the hand lever with its striped
// counterweight and a dead switch lamp beside the track.
//
// The main line runs along z at x = 0 (towards -z). Numbers in metres.
import * as THREE from 'three';
import { rng } from './depotTextures.js';

const GAUGE = 1.52;
const HALF = GAUGE / 2;
const COL = {
  rail: 0x4a4338, steel: 0x2b2d27, black: 0x1e1d1b, paper: 0xe8dfc8, sleeper: 0x332c24,
  rust: 0x5a3a26, lens: 0x6a6a5e,
};
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), lambert(c));

/**
 * How a real siding leaves a main line: a 1:9 turnout (its diverging rail bends at a
 * radius of about 200 m and leaves at 6°20'), then a curve of radius R carries on turning
 * to angle theta, a short straight, and a reverse curve of the same radius straightens
 * it out parallel to the main line again, xEnd metres to the side, at zEnd. Nothing
 * tighter than R: a shunter and its wagons could really run on it.
 *
 * Works out where the turnout's toe has to be (toeZ) and returns the centre line's
 * points from the toe to (xEnd, zEnd), plus xAt(z) for the turnout parts. The main line
 * is at x = 0; the siding heads -z and leaves towards +x.
 */
export function sidingAlignment(xEnd, zEnd, { R = 100, Rt = 200, ratio = 9, theta = 22 * Math.PI / 180, step = 1.5 } = {}) {
  const alpha = Math.atan(1 / ratio);
  const lat0 = Rt * (1 - Math.cos(alpha)) + R * (Math.cos(alpha) - Math.cos(theta)) + R * (1 - Math.cos(theta));
  const straight = Math.max(0, (xEnd - lat0) / Math.sin(theta));
  const long = Rt * Math.sin(alpha) + R * (Math.sin(theta) - Math.sin(alpha)) + straight * Math.cos(theta) + R * Math.sin(theta);
  const toeZ = zEnd + long;
  // Walk it as a list of pieces: [length, curvature] (curvature > 0 turns towards +x).
  const pieces = [[Rt * alpha, 1 / Rt], [R * (theta - alpha), 1 / R], [straight, 0], [R * theta, -1 / R]];
  const pts = [new THREE.Vector3(0, 0, toeZ)];
  let x = 0, z = toeZ, head = 0;             // head: angle from -z towards +x
  for (const [len, k] of pieces) {
    const n = Math.max(1, Math.ceil(len / step));
    const ds = len / n;
    for (let i = 0; i < n; i++) {
      // exact arc step: average heading over the step
      const h2 = head + k * ds;
      const hm = (head + h2) / 2;
      x += Math.sin(hm) * ds;
      z -= Math.cos(hm) * ds;
      head = h2;
      pts.push(new THREE.Vector3(x, 0, z));
    }
  }
  // Rounding: the last point lands within millimetres; pin it.
  pts[pts.length - 1].set(xEnd, 0, zEnd);
  const xAt = (zq) => {
    if (zq >= toeZ) return 0;
    for (let i = 1; i < pts.length; i++) {
      const a = pts[i - 1], b = pts[i];
      if (zq <= a.z && zq >= b.z) return a.x + (b.x - a.x) * ((a.z - zq) / (a.z - b.z || 1));
    }
    return xEnd;
  };
  return { points: pts, toeZ, xAt, minRadius: Math.min(R, Rt), straight };
}

/**
 * The turnout's own parts, for a toe at (0, z0) and a siding whose centre line is xAt(z).
 * Returns { group, frogZ, endZ } (endZ: where its long sleepers stop, so the two tracks'
 * ordinary sleepers can take over from there).
 */
export function createTurnout(z0, xAt, seed = 11) {
  const g = new THREE.Group();
  const r = rng(seed);
  const rail = lambert(COL.rail), steel = lambert(COL.steel);

  // The frog: where the siding's left rail (centre - HALF) crosses the main's right rail (+HALF).
  let frogZ = z0;
  while (xAt(frogZ) < GAUGE && frogZ > z0 - 40) frogZ -= 0.05;
  const slope = (z) => (xAt(z - 0.05) - xAt(z + 0.05)) / 0.1;   // dx per metre towards -z
  const frogAngle = Math.atan(slope(frogZ));
  // the long sleepers go on until the two tracks are 3 m apart: from there two ordinary
  // 2.6 m sleepers (one per track) no longer overlap each other
  let endZ = frogZ;
  while (xAt(endZ) < 3.0 && endZ > z0 - 60) endZ -= 0.05;

  // Long shared sleepers from the toe to past the frog, growing as the tracks part.
  const sleeperMat = lambert(COL.sleeper);
  for (let z = z0 + 1.2; z > endZ; z -= 0.75) {
    const left = -HALF - 0.55, right = xAt(z) + HALF + 0.55;
    const s = new THREE.Mesh(new THREE.BoxGeometry(right - left, 0.12, 0.24), sleeperMat);
    s.rotation.y = (r() - 0.5) * 0.04;
    g.add(at(s, (left + right) / 2, 0.07, z));
  }

  // The switch blades' tips: two tapered rails, closed against the left stock rail (the
  // lever is set for the siding, the way it was left), plus slide plates and tie bars.
  const BLADE = 6.5;
  for (const side of [-1, 1]) {
    const pts = [];
    for (let i = 0; i <= 6; i++) {
      const z = z0 - (BLADE * i) / 6;
      // the left blade follows the siding's left rail, the right one runs straight, open
      const x = side < 0 ? xAt(z) - HALF + 0.07 * (i === 0 ? 0.2 : 1) : HALF - 0.14 - 0.04 * (1 - i / 6);
      pts.push([x, z]);
    }
    for (let i = 0; i < 6; i++) {
      const [xa, za] = pts[i], [xb, zb] = pts[i + 1];
      const len = Math.hypot(xb - xa, zb - za);
      const w = 0.03 + 0.04 * (i / 6);                          // thin at the tip
      const piece = new THREE.Mesh(new THREE.BoxGeometry(w, 0.12, len + 0.02), rail);
      piece.rotation.y = Math.atan2(xb - xa, zb - za);
      g.add(at(piece, (xa + xb) / 2, 0.2, (za + zb) / 2));
    }
  }
  for (let z = z0 - 0.4; z > z0 - BLADE; z -= 0.75) {          // slide chairs under the blades
    g.add(at(box(0.5, 0.03, 0.2, COL.steel), -HALF, 0.15, z));
    g.add(at(box(0.5, 0.03, 0.2, COL.steel), HALF, 0.15, z));
  }
  for (const dz of [0.25, 1.4]) {                                  // tie bars across the toe
    const z = z0 - dz;
    const bar = box(GAUGE + 0.9, 0.05, 0.07, COL.steel);
    g.add(at(bar, xAt(z) / 2 - 0.25, 0.16, z));
  }

  // The frog: a cast V where the two inner rails cross, with wing rails flaring past it.
  const frog = new THREE.Group();
  frog.position.set(HALF, 0, frogZ);
  frog.rotation.y = -frogAngle / 2;       // y-rotation by t turns +z towards +x: the siding leans the other way
  frog.add(at(box(0.36, 0.15, 2.2, COL.steel), 0, 0.17, -0.6));
  frog.add(at(box(0.42, 0.04, 2.6, COL.rust), 0, 0.15, -0.5));       // its base plate
  for (const s of [-1, 1]) {
    const wing = box(0.08, 0.13, 2.4, COL.rail);
    wing.rotation.y = s * 0.12;
    frog.add(at(wing, s * 0.24, 0.19, 0.6));
  }
  g.add(frog);

  // Check rails: short guard rails opposite the frog, inside the two outer rails.
  g.add(at(box(0.08, 0.12, 4.2, COL.steel), -HALF + 0.11, 0.19, frogZ));
  {
    const cx = xAt(frogZ) + HALF - 0.11;
    const check = box(0.08, 0.12, 4.2, COL.steel);
    check.rotation.y = -frogAngle;
    g.add(at(check, cx, 0.19, frogZ));
  }

  // The hand lever beside the toe, on the main line's left: a cast base, a lever arm and
  // a ball counterweight painted in faded black-and-white bands, and the switch lamp on
  // its little post (long dead, the lens dull).
  const lever = new THREE.Group();
  lever.position.set(-HALF - 1.25, 0, z0 - 0.8);
  lever.add(at(box(0.5, 0.25, 0.9, COL.steel), 0, 0.15, 0));
  lever.add(at(box(0.6, 0.06, 1.1, COL.sleeper), 0, 0.03, 0));
  const arm = new THREE.Group();
  arm.position.set(0, 0.3, 0);
  arm.rotation.x = -0.75;                                          // thrown, lying over
  arm.add(at(box(0.07, 0.07, 1.1, COL.rust), 0, 0, -0.5));
  const ball = new THREE.Mesh(new THREE.SphereGeometry(0.17, 8, 6), lambert(COL.black));
  arm.add(at(ball, 0, 0, -1.05));
  const band = new THREE.Mesh(new THREE.CylinderGeometry(0.175, 0.175, 0.1, 8), lambert(COL.paper));
  band.rotation.x = Math.PI / 2;
  arm.add(at(band, 0, 0, -1.05));
  lever.add(arm);
  // the rod to the blades, along the ground
  g.add(at(box(1.0, 0.04, 0.05, COL.steel), -HALF - 0.6, 0.12, z0 - 0.8));
  // the lamp: a post, a squat iron box with round lenses (one milk-white, one blue-grey)
  lever.add(at(box(0.08, 1.1, 0.08, COL.steel), 0.25, 0.8, 0.45));
  lever.add(at(box(0.32, 0.36, 0.32, COL.black), 0.25, 1.5, 0.45));
  lever.add(at(box(0.36, 0.05, 0.36, COL.rust), 0.25, 1.7, 0.45));
  for (const [dz, dx, c] of [[0.17, 0, COL.paper], [-0.17, 0, COL.lens], [0, 0.17, COL.lens]]) {
    const lens = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.09, 0.03, 10), lambert(c));
    if (dx) lens.rotation.z = Math.PI / 2; else lens.rotation.x = Math.PI / 2;
    lever.add(at(lens, 0.25 + dx, 1.5, 0.45 + dz));
  }
  g.add(lever);

  return { group: g, frogZ, endZ };
}
