// Kaban's trunk: a real beer drum under a knitted sweater, and the quilted jacket
// (бушлат) hanging open over it, its two flaps pushed apart by the belly and wrapping
// round its sides. The belly is not a ball stuck on a box: the sweater and the jacket
// are one shape, a trunk that swells forward from the chest, is widest just above the
// belt and tucks back in underneath, so it hangs over the belt. Below the belly the
// flaps drop straight down, the way cloth does when something pushes it out.
//
// Everything is in the body group's space: metres, the guard facing +z, y up.
// The angle θ goes round the trunk from the front (+z, θ = 0) towards +x.
import * as THREE from 'three';
import { GUARD_COLORS as C } from '../data/guards.js';

const smooth = (e0, e1, x) => {
  const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
};

const mats = new Map();
function lambert(color, doubleSide = false) {
  const key = color + (doubleSide ? 'd' : '');
  if (!mats.has(key)) {
    mats.set(key, new THREE.MeshLambertMaterial({
      color, flatShading: true, side: doubleSide ? THREE.DoubleSide : THREE.FrontSide,
    }));
  }
  return mats.get(key);
}

// A grid surface: fn(u, w) → Vector3 for u, w in 0..1. u runs round (towards +x at the
// front), w runs up, so the triangles face outward.
function sheet(cols, rowsY, fn, material) {
  const pos = [];
  for (let r = 0; r < rowsY.length; r++) {
    for (let c = 0; c <= cols; c++) pos.push(...fn(c / cols, rowsY[r]).toArray());
  }
  const idx = [];
  for (let r = 0; r < rowsY.length - 1; r++) {
    for (let c = 0; c < cols; c++) {
      const a = r * (cols + 1) + c, b = a + 1, up = a + cols + 1, upb = up + 1;
      idx.push(a, b, up, b, upb, up);
    }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setIndex(idx);
  g.computeVertexNormals();
  return new THREE.Mesh(g, material);
}

// A flat cap closing a ring of points (top of the shoulders, bottom of the trunk).
function cap(ring, centre, material, up) {
  const pos = [...centre.toArray()];
  for (const p of ring) pos.push(...p.toArray());
  const idx = [];
  for (let i = 1; i < ring.length; i++) up ? idx.push(0, i, i + 1 > ring.length - 1 ? 1 : i + 1) : idx.push(0, i + 1 > ring.length - 1 ? 1 : i + 1, i);
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setIndex(idx);
  g.computeVertexNormals();
  return new THREE.Mesh(g, material);
}

export function trunkShape(j) {
  // How much of the belly there is at height y: nothing on the upper chest, swelling down
  // to the widest point, then curling back in underneath (a quarter ellipse), so the
  // underside of the belly faces the ground and overhangs the belt.
  const swell = (y) => {
    if (y >= j.peak) return smooth(j.chest, j.peak, y);
    if (y <= j.beltTop) return 0;
    const t = (j.peak - y) / (j.peak - j.beltTop);
    return Math.sqrt(Math.max(0, 1 - t * t));
  };
  // A point on the trunk surface, pushed out by `off` (the jacket sits on top of the
  // sweater). The bulge is strongest straight ahead and fades round the sides (cos²),
  // with a little extra width at the sides: love handles, not a ball.
  const point = (θ, y, off = 0) => {
    const s = swell(y);
    const shoulder = smooth(j.top - 0.11, j.top, y);          // rounding into the shoulders
    const a = j.A * (1 - 0.14 * shoulder) + j.side * s;
    const b = j.B * (1 - 0.12 * shoulder);
    const c = Math.cos(θ), sn = Math.sin(θ);
    const front = c > 0 ? c * c : 0;
    return new THREE.Vector3(sn * (a + off), y, c * (b + off) + j.out * s * front);
  };
  // The jacket: below the belly's widest point it hangs straight down from there.
  const jacketPoint = (θ, y, off = 0) => {
    const p = point(θ, Math.max(y, j.peak), off);
    p.y = y;
    return p;
  };
  // Half the angle of the gap between the flaps: a narrow V at the collar, opening up
  // as the belly pushes the flaps apart, and a bit more where they hang free.
  const opening = (y) => 0.20 + 0.22 * smooth(j.top - 0.05, 1.20, y) + 0.38 * smooth(1.20, j.peak, y)
    + 0.06 * smooth(j.peak, j.hem, y);
  // Turns a mesh so its local +z looks out of the trunk at angle θ.
  const place = (mesh, θ, y, off, onJacket = true) => {
    mesh.position.copy((onJacket ? jacketPoint : point)(θ, y, off));
    mesh.rotation.y = θ;
    return mesh;
  };
  return { swell, point, jacketPoint, opening, place };
}

// Builds the trunk into `body` and returns where the dog's lead is tied.
export function buildOpenJacket(body, v) {
  const j = v.jacket;
  const S = trunkShape(j);
  const TAU = Math.PI * 2;
  const COAT_OFF = 0.026;

  // --- the sweater: the body itself ---
  const sweaterRows = [j.bottom, j.beltTop - 0.02, j.beltTop, 0.88, 0.91, 0.94, 0.97, j.peak, 1.04, 1.10, 1.17, 1.25, 1.33, 1.40, j.top - 0.03, j.top];
  body.add(sheet(28, sweaterRows, (u, y) => S.point(u * TAU, y), lambert(C.sweater)));
  const ringAt = (y) => Array.from({ length: 28 }, (_, i) => S.point((i / 28) * TAU, y));
  body.add(cap(ringAt(j.top), new THREE.Vector3(0, j.top + 0.015, 0), lambert(C.sweater), true));
  body.add(cap(ringAt(j.bottom), new THREE.Vector3(0, j.bottom, 0), lambert(C.sweater), false));
  // A couple of knitted ribs across the belly, so it reads as a sweater stretched over it.
  for (const y of [0.92, 1.06]) {
    body.add(sheet(10, [y, y + 0.012], (u, yy) => S.point(-0.75 + u * 1.5, yy, 0.004), lambert(C.coatDark)));
  }

  // --- the jacket, open ---
  const jacketRows = [j.hem, j.hem + 0.06, 0.84, 0.90, 0.95, j.peak, 1.04, 1.10, 1.17, 1.24, 1.31, 1.37, 1.42, j.top - 0.02, j.top + 0.01];
  const coatOff = (y) => COAT_OFF - 0.018 * smooth(j.top - 0.04, j.top + 0.01, y);   // closes onto the shoulders
  const flapAngle = (u, y) => {
    const a = S.opening(y);
    return a + u * (TAU - 2 * a);
  };
  body.add(sheet(26, jacketRows, (u, y) => S.jacketPoint(flapAngle(u, y), y, coatOff(y)), lambert(C.coat, true)));
  // Shoulder seam over the top, so the gap between sweater and jacket can't be seen from above.
  body.add(sheet(26, [0, 1], (u, w) => {
    const θ = flapAngle(u, j.top + 0.01);
    return S.point(θ, j.top + 0.01 + 0.004 * w, coatOff(j.top + 0.01) * (1 - w));
  }, lambert(C.coat, true)));

  // Quilting stitched round the jacket, and the worn hem.
  for (const y of [0.88, 1.02, 1.16, 1.30]) {
    body.add(sheet(24, [y, y + 0.009], (u, yy) => S.jacketPoint(flapAngle(u, y), yy, COAT_OFF + 0.004), lambert(C.quilt)));
  }
  body.add(sheet(24, [j.hem, j.hem + 0.035], (u, yy) => S.jacketPoint(flapAngle(u, j.hem), yy, COAT_OFF + 0.006), lambert(C.coatDark, true)));

  // The front edges of the two flaps: a thick seam down each, and the open zip on one.
  for (const side of [-1, 1]) {
    const pts = jacketRows.filter((y) => y <= j.top).map((y) => S.jacketPoint(side * S.opening(y), y, COAT_OFF + 0.004));
    const edge = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), 24, 0.012, 5), lambert(C.coatDark));
    body.add(edge);
    if (side > 0) {
      const zp = jacketRows.filter((y) => y <= j.top - 0.04).map((y) => S.jacketPoint(S.opening(y) - 0.035, y, COAT_OFF + 0.006));
      body.add(new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(zp), 24, 0.006, 4), lambert(C.zip)));
      // the pull, dangling at the bottom of the open zip
      body.add(S.place(new THREE.Mesh(new THREE.BoxGeometry(0.016, 0.03, 0.008), lambert(C.zip)), S.opening(j.hem + 0.05) - 0.03, j.hem + 0.03, COAT_OFF + 0.012));
    }
  }

  // --- collar: the knitted neck of the sweater, a fake-fur collar standing up at the back,
  // and its two points lying on the open flaps ---
  const collarTop = j.top;
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(v.neckR * 1.45, v.neckR * 1.6, 0.06, 9), lambert(C.sweater));
  body.add(at(neck, 0, collarTop + 0.02, 0.01));
  const a0 = S.opening(collarTop) + 0.15;
  body.add(sheet(16, [collarTop - 0.03, collarTop + 0.05], (u, y) => {
    const θ = a0 + u * (TAU - 2 * a0);
    const p = S.point(θ, collarTop - 0.03, 0.03);
    p.multiplyScalar(0.82 + 0.05 * (y - collarTop) / 0.05); p.y = y;   // leans in to the neck
    return p;
  }, lambert(C.collarFur, true)));
  for (const s of [-1, 1]) {
    const lap = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.14, 0.02), lambert(C.collarFur));
    S.place(lap, s * (S.opening(collarTop - 0.08) + 0.08), collarTop - 0.08, COAT_OFF + 0.008);
    lap.rotation.z = s * 0.45;
    body.add(lap);
  }
  // The collar tab on the left with its pin; the right one fell off years ago.
  const tab = S.place(new THREE.Mesh(new THREE.BoxGeometry(0.040, 0.026, 0.006), lambert(C.coatDark)), -0.62, collarTop - 0.13, COAT_OFF + 0.006);
  tab.rotation.z = 0.35;
  body.add(tab);
  body.add(S.place(new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.012, 0.006), lambert(C.brass)), -0.62, collarTop - 0.13, COAT_OFF + 0.01));

  // ОХРАНА patch on the left breast, the labour-veteran pin under it, crooked.
  body.add(S.place(new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.05, 0.006), lambert(C.patch)), -0.72, 1.29, COAT_OFF + 0.004));
  body.add(S.place(new THREE.Mesh(new THREE.BoxGeometry(0.10, 0.014, 0.004), lambert(C.patchText)), -0.72, 1.29, COAT_OFF + 0.008));
  const ribbon = S.place(new THREE.Mesh(new THREE.BoxGeometry(0.022, 0.030, 0.006), lambert(C.ribbon)), -0.80, 1.20, COAT_OFF + 0.004);
  ribbon.rotation.z = 0.25;
  body.add(ribbon);

  // A whistle he never blows, on a cord, lying on the sweater over the chest.
  const cord = S.place(new THREE.Mesh(new THREE.BoxGeometry(0.006, 0.16, 0.006), lambert(C.belt)), -0.14, collarTop - 0.10, 0.006, false);
  cord.rotation.z = 0.2;
  body.add(cord);
  const whistle = S.place(new THREE.Mesh(new THREE.CylinderGeometry(0.011, 0.011, 0.05, 6), lambert(C.torch)), -0.24, collarTop - 0.18, 0.014, false);
  whistle.rotation.x = Math.PI / 2;
  body.add(whistle);

  // Two patch pockets low on the flaps, round at the sides of the belly; the right flap
  // torn and hanging, and the bottle sticking out of the right one.
  for (const s of [-1, 1]) {
    const θ = s * (S.opening(0.86) + 0.42);
    body.add(S.place(new THREE.Mesh(new THREE.BoxGeometry(0.15, 0.14, 0.012), lambert(C.coatDark)), θ, 0.84, COAT_OFF + 0.004));
    const flap = S.place(new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.03, 0.014), lambert(C.coat)), θ, 0.925, COAT_OFF + 0.01);
    if (s > 0) flap.rotation.z = -0.45;
    body.add(flap);
    if (s > 0) {
      const bottle = S.place(new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.18, 7), lambert(C.bottle)), θ + 0.05, 0.91, COAT_OFF + 0.03);
      bottle.rotation.z = 0.12;
      body.add(bottle);
    }
  }

  // --- the belt, under the belly; the buckle half hidden by the overhang ---
  const beltY = j.beltTop - 0.035;
  body.add(sheet(28, [beltY - 0.035, beltY + 0.035], (u, y) => S.point(u * TAU, y, 0.012), lambert(C.belt)));
  body.add(S.place(new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.055, 0.02), lambert(C.buckle)), 0, beltY, 0.02, false));
  // Keys on the belt, front right, under the belly. He jingles before you ever see him.
  const keys = S.place(new THREE.Group(), 0.5, beltY - 0.03, 0.02, false);
  keys.add(new THREE.Mesh(new THREE.CylinderGeometry(0.020, 0.020, 0.005, 8), lambert(C.brass)));
  for (let i = 0; i < 3; i++) {
    const k = at(new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.055, 0.003), lambert(C.zip)), -0.008 + i * 0.008, -0.034, 0.004);
    k.rotation.z = (i - 1) * 0.22;
    keys.add(k);
  }
  body.add(keys);
  // The ring for the dog's lead, on the belt front left, in the gap between the flaps.
  const leashAt = S.point(-0.6, beltY - 0.02, 0.04);
  const ring = S.place(new THREE.Mesh(new THREE.TorusGeometry(0.022, 0.006, 5, 10), lambert(C.brass)), -0.6, beltY - 0.01, 0.022, false);
  body.add(ring);
  return { leashAt };
}

function at(mesh, x, y, z) {
  mesh.position.set(x, y, z);
  return mesh;
}
