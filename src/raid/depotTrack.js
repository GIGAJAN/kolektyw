// How the siding leaves the main line: a turnout (стрелочный перевод) and a reverse curve.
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
 * A reverse (S) curve from the main line at (0, z0), heading -z, to (x1, z1), again heading
 * -z: two arcs of the same radius bending opposite ways. Returns its points and a function
 * giving the centre line's x at a given z (for the turnout parts).
 */
export function reverseCurve(z0, x1, z1, step = 1.2) {
  const L = z0 - z1, d = x1;
  const theta = 2 * Math.atan(d / L);              // how far each arc turns
  const R = L / (2 * Math.sin(theta));
  const n = Math.max(4, Math.ceil((R * theta) / step));
  const pts = [];
  for (let i = 0; i <= n; i++) {                    // first arc, bending towards +x
    const a = (theta * i) / n;
    pts.push(new THREE.Vector3(R * (1 - Math.cos(a)), 0, z0 - R * Math.sin(a)));
  }
  for (let i = n - 1; i >= 0; i--) {                // second arc, straightening out
    const a = (theta * i) / n;
    pts.push(new THREE.Vector3(x1 - R * (1 - Math.cos(a)), 0, z1 + R * Math.sin(a)));
  }
  // Only the first arc matters for the turnout (it ends well before the bend reverses).
  const xAt = (z) => {
    const s = Math.min(1, Math.max(0, (z0 - z) / R));
    return R * (1 - Math.sqrt(1 - s * s));
  };
  return { points: pts, R, theta, xAt };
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
  const endZ = frogZ - 4.5;

  // Long shared sleepers from the toe to past the frog, growing as the tracks part.
  const sleeperMat = lambert(COL.sleeper);
  for (let z = z0 + 1.2; z > endZ; z -= 0.75) {
    const left = -HALF - 0.55, right = xAt(z) + HALF + 0.55;
    const s = new THREE.Mesh(new THREE.BoxGeometry(right - left, 0.13, 0.25), sleeperMat);
    s.rotation.y = (r() - 0.5) * 0.04;
    g.add(at(s, (left + right) / 2, 0.075, z));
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
  frog.rotation.y = frogAngle / 2;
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
    check.rotation.y = frogAngle;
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
