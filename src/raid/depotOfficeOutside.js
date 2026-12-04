// The office's outside: the heavy double door (one leaf ajar), the concrete canopy and its two
// steps, the tin sign «ДЕПО · КОНТОРА», the sodium lamp over the door (a fake glow, see below),
// plinth and belt courses, drainpipes, the roof's chimney and antenna, a bench and an urn, and
// the rusty fire-escape ladder up the east wall to the roof.
import * as THREE from 'three';
import { OFFICE as O, OFFICE_LAMP as L } from '../data/depotOffice.js';
import { COL, mat, slab, put, cylinder, canvasTex, tiledBox, brickMaterial } from './depotOfficeParts.js';
import { LV } from './depotOfficeShell.js';

const HX = O.W / 2, HZ = O.D / 2;
const { F1, C1, F2, ROOF } = LV;
const UZ = HZ + 1.2;   // the urn's z
const between = ([a, b]) => a + Math.random() * (b - a);

let glowTex = null;
const glowTexture = () => (glowTex ??= canvasTex(64, 64, (g) => {
  const grad = g.createRadialGradient(32, 32, 1, 32, 32, 31);
  grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(0.45, 'rgba(255,255,255,0.4)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grad; g.fillRect(0, 0, 64, 64);
}));

export function buildOutside(ctx) {
  const g = ctx.group;

  // ---- plinth strip and belt course, in concrete ----
  for (const [x0, x1] of [[-HX - 0.05, -1.9], [1.9, HX + 0.05]]) slab(g, COL.concreteDark, x0, x1, 0, F1 + 0.2, HZ, HZ + 0.05);
  slab(g, COL.concreteDark, -HX - 0.05, HX + 0.05, 0, F1 + 0.2, -HZ - 0.05, -HZ);
  slab(g, COL.concreteDark, -HX - 0.05, -HX, 0, F1 + 0.2, -HZ, HZ);
  slab(g, COL.concreteDark, HX, HX + 0.05, 0, F1 + 0.2, -HZ, HZ);
  const belt = (x0, x1, z0, z1) => slab(g, COL.concrete, x0, x1, C1, F2, z0, z1);
  belt(-HX - 0.04, HX + 0.04, HZ, HZ + 0.04); belt(-HX - 0.04, HX + 0.04, -HZ - 0.04, -HZ);
  belt(-HX - 0.04, -HX, -HZ, HZ); belt(HX, HX + 0.04, -HZ, HZ);

  // ---- the entrance: two steps, the canopy, the double door ----
  slab(ctx.steps, COL.concrete, -1.9, 1.9, 0, F1, HZ, HZ + 0.6);                 // landing, level with the floor
  ctx.solid(-1.9, 1.9, 0, F1, HZ, HZ + 0.6);
  slab(ctx.steps, COL.concrete, -1.9, 1.9, 0, F1 / 2, HZ + 0.6, HZ + 1.2);       // the lower step
  ctx.solid(-1.9, 1.9, 0, F1 / 2, HZ + 0.6, HZ + 1.2);
  slab(ctx.steps, COL.concreteDark, -1.9, 1.9, F1 - 0.025, F1, HZ + 0.55, HZ + 0.62);   // worn nosings
  const cy0 = F1 + 2.45, cy1 = cy0 + 0.2;
  slab(g, COL.concrete, -1.9, 1.9, cy0, cy1, HZ, HZ + 1.6);                      // the canopy
  slab(g, COL.concreteDark, -1.9, 1.9, cy1, cy1 + 0.08, HZ + 1.52, HZ + 1.6);
  ctx.solid(-1.9, 1.9, cy0, cy1, HZ, HZ + 1.6);
  for (const x of [-1.7, 1.7]) {            // rusty tie rods, from the wall down to the canopy's edge
    const rod = put(g, COL.rust, 0.05, 1.8, 0.05, x, cy1 + 0.5, HZ + 0.75);
    rod.rotation.x = Math.atan2(-1.5, 1.0);
  }
  // the door: both leaves 0.9 wide, heavy dark planks with steel kick plates; both hang ajar inwards
  const zd = HZ - O.T / 2;
  const leaf = (hingeX, dir, angle) => {
    const pivot = new THREE.Group();
    pivot.position.set(hingeX, F1, zd);
    pivot.rotation.y = angle;
    const w = 0.88, h = 2.15;
    slab(pivot, COL.plankDark, dir > 0 ? 0 : -w, dir > 0 ? w : 0, 0.02, h, -0.03, 0.03);
    for (const bx of [0.2, 0.6]) slab(pivot, COL.plankMid, dir * (bx - 0.04), dir * (bx + 0.04), 0.1, h - 0.1, 0.03, 0.045);   // battens
    slab(pivot, COL.steel, dir > 0 ? 0 : -w, dir > 0 ? w : 0, 0.02, 0.4, 0.03, 0.04);
    slab(pivot, COL.yellow, dir * 0.74 - 0.03, dir * 0.74 + 0.03, 1.0, 1.15, 0.03, 0.07);            // a worn brass handle
    g.add(pivot);
  };
  leaf(-0.9, 1, 1.05);       // hinged on the left, swung into the hall
  leaf(0.9, -1, -1.05);      // hinged on the right, also swung into the hall: the whole 1.8 m doorway is open to walk through

  // ---- the tin sign over the door ----
  const signTex = canvasTex(256, 48, (c) => {
    c.fillStyle = '#cdb98a'; c.fillRect(0, 0, 256, 48);
    c.fillStyle = 'rgba(90,58,38,0.55)';
    for (const [x, y, w, h] of [[0, 0, 22, 9], [236, 38, 20, 10], [100, 41, 38, 7], [4, 34, 9, 14]]) c.fillRect(x, y, w, h);   // rust
    c.strokeStyle = '#26221b'; c.lineWidth = 2; c.strokeRect(3, 3, 250, 42);
    c.fillStyle = '#26221b'; c.font = 'bold 25px monospace'; c.textAlign = 'center'; c.textBaseline = 'middle';
    c.fillText('ДЕПО · КОНТОРА', 128, 26);
  });
  const plain = mat(COL.paper);
  const sign = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.45, 0.04), [plain, plain, plain, plain, new THREE.MeshLambertMaterial({ map: signTex }), plain]);
  sign.position.set(0, (C1 + F2) / 2, HZ + 0.06);
  g.add(sign);
  for (const x of [-1.1, 1.1]) put(g, COL.steel, 0.05, 0.05, 0.07, x, (C1 + F2) / 2, HZ + 0.03);   // its fixings

  // ---- the sodium lamp over the door: bracket in iron, head in grey; the bowl, halo and pools are the glow ----
  const lx = 1.9, ly = C1 + 0.7;            // on the wall above the belt course, beside the sign
  put(g, COL.steel, 0.2, 0.3, 0.04, lx, ly, HZ + 0.02);
  const arm = cylinder(g, COL.steel, 0.035, 0.035, 1.0, lx, ly + 0.12, HZ + 0.5, 6);
  arm.rotation.x = Math.PI / 2 - 0.25;
  const headZ = HZ + 1.0, headY = ly + 0.3;
  put(g, COL.concreteDark, 0.32, 0.14, 0.62, lx, headY, headZ);
  put(g, COL.steel, 0.28, 0.05, 0.5, lx, headY + 0.09, headZ);
  const live = new THREE.Group();            // moves: kept out of the merge
  live.userData.noMerge = true;
  g.add(live);
  const bowlMat = new THREE.MeshLambertMaterial({ color: 0x3a3428, emissive: L.glow, emissiveIntensity: 0.9 });
  const bowl = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.06, 0.44), bowlMat);
  bowl.position.set(lx, headY - 0.09, headZ);
  live.add(bowl);
  const additive = (opacity) => new THREE.MeshBasicMaterial({
    map: glowTexture(), color: L.glow, transparent: true, opacity, blending: THREE.AdditiveBlending, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2,
  });
  const halo = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTexture(), color: L.glow, transparent: true, opacity: 0.9, blending: THREE.AdditiveBlending, depthWrite: false }));
  halo.scale.setScalar(L.halo);
  halo.position.set(lx, headY - 0.2, headZ);
  live.add(halo);
  const poolMat = additive(L.poolOpacity);
  const pool = new THREE.Mesh(new THREE.PlaneGeometry(L.poolRadius * 2, L.poolRadius * 2), poolMat);   // orange pool on the ground
  pool.rotation.x = -Math.PI / 2;
  pool.position.set(lx, 0.06, HZ + 1.6);
  live.add(pool);
  const wallMat = additive(L.wallOpacity);
  const wash = new THREE.Mesh(new THREE.PlaneGeometry(5.6, 3.8), wallMat);                               // and on the wall
  wash.position.set(lx, ly - 0.4, HZ + 0.045);
  live.add(wash);
  const topMat = additive(L.wallOpacity * 0.9);
  const canopyWash = new THREE.Mesh(new THREE.PlaneGeometry(4.2, 2.4), topMat);                          // and on the canopy's roof
  canopyWash.rotation.x = -Math.PI / 2;
  canopyWash.position.set(0.6, cy1 + 0.1, HZ + 1.0);
  live.add(canopyWash);
  for (const m of [pool, wash, canopyWash]) m.userData.glow = true;
  // The flicker: steady with a hum, now and then a short stutter (like the shed's lamp, minus the drop-outs).
  let mode = 'on', t = 0, next = between(L.stutterEvery);
  const apply = (k) => {
    bowlMat.emissiveIntensity = 0.9 * k;
    halo.material.opacity = 0.9 * k;
    poolMat.opacity = L.poolOpacity * k; wallMat.opacity = L.wallOpacity * k; topMat.opacity = L.wallOpacity * 0.9 * k;
  };
  ctx.update = (dt) => {
    t += dt;
    if (mode === 'on') {
      apply(0.93 + Math.sin(t * 31) * 0.03 + (Math.random() - 0.5) * 0.04);
      if (t > next) { t = 0; mode = 'stutter'; next = between(L.stutterFor); }
    } else {
      apply(Math.sin(t * 47) + Math.sin(t * 13) > 0.6 ? 0.8 : 0.05);
      if (t > next) { t = 0; mode = 'on'; next = between(L.stutterEvery); }
    }
  };

  // ---- drainpipes, a bench and an urn by the door ----
  for (const [x, z] of [[HX + 0.08, HZ - 0.45], [-HX - 0.08, -HZ + 0.45]]) {
    cylinder(g, COL.rust, 0.06, 0.06, ROOF - F1 - 0.4, x, (ROOF + F1) / 2 - 0.2, z, 6);
    put(g, COL.rust, 0.3, 0.2, 0.2, x, ROOF - 0.15, z);                       // the funnel at the top
    const elbow = cylinder(g, COL.rust, 0.06, 0.06, 0.5, x + Math.sign(x) * 0.2, 0.1, z, 6);
    elbow.rotation.z = Math.PI / 2;
  }
  put(g, COL.concrete, 0.5, 0.15, 0.5, -2.7, 0.075, UZ);                  // the urn: a concrete bucket on a block
  cylinder(g, COL.concrete, 0.24, 0.2, 0.55, -2.7, 0.425, UZ, 8);
  ctx.solid(-2.95, -2.45, 0, 0.7, UZ - 0.25, UZ + 0.25);
  slab(g, COL.plank, 2.2, 3.7, 0.42, 0.47, HZ + 0.1, HZ + 0.55);                // the bench
  for (const x of [2.35, 3.55]) slab(g, COL.concreteDark, x - 0.06, x + 0.06, 0, 0.42, HZ + 0.12, HZ + 0.5);
  slab(g, COL.plankDark, 2.2, 3.7, 0.6, 0.66, HZ + 0.04, HZ + 0.08);
  ctx.solid(2.15, 3.75, 0, 0.5, HZ + 0.05, HZ + 0.6);

  // ---- the roof: a chimney stack, a vent pipe and a TV antenna ----
  const stack = new THREE.Mesh(tiledBox(-2.9, -2.2, ROOF, ROOF + 1.3, -3.4, -2.7), brickMaterial());
  stack.position.set(-2.55, ROOF + 0.65, -3.05);
  g.add(stack);
  slab(g, COL.concrete, -3.0, -2.1, ROOF + 1.3, ROOF + 1.4, -3.5, -2.6);
  ctx.solid(-3.0, -2.1, ROOF, ROOF + 1.4, -3.5, -2.6);
  cylinder(g, COL.steel, 0.07, 0.07, 1.1, 1.6, ROOF + 0.55, -4.6, 8);
  cylinder(g, COL.steel, 0.12, 0.07, 0.1, 1.6, ROOF + 1.12, -4.6, 8);
  cylinder(g, COL.steel, 0.025, 0.025, 2.6, -2.9, ROOF + 1.3, 4.6, 5);
  for (const [y, w] of [[2.2, 1.0], [1.7, 0.8], [1.25, 0.6]]) slab(g, COL.steel, -2.9 - w / 2, -2.9 + w / 2, ROOF + y, ROOF + y + 0.025, 4.6 - 0.015, 4.6 + 0.015);
  ctx.solid(1.5, 1.7, ROOF, ROOF + 1.1, -4.7, -4.5);

  // ---- the fire-escape ladder up the east wall to the roof ----
  const zl = -4.0, xr = HX + 0.3;
  const ladder = new THREE.Group();
  ladder.userData.acoustic = 'metal';
  g.add(ladder);
  const railTop = ROOF + 0.9;
  for (const d of [-0.275, 0.275]) {
    slab(ladder, COL.steel, xr - 0.025, xr + 0.025, 0.1, railTop, zl + d - 0.025, zl + d + 0.025);
    for (const y of [1.2, 2.9, 4.6, 6.3]) slab(ladder, COL.steel, HX, xr, y, y + 0.04, zl + d - 0.025, zl + d + 0.025);   // brackets back to the wall
  }
  for (let y = 0.45; y < ROOF + 0.3; y += 0.3) slab(ladder, COL.rust, xr - 0.02, xr + 0.02, y, y + 0.04, zl - 0.275, zl + 0.275);   // rungs
  const hit = new THREE.Mesh(new THREE.BoxGeometry(0.9, ROOF + 0.4, 0.6), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.set(xr + 0.05, (ROOF + 0.4) / 2, zl);
  g.add(hit);
  ctx.ladder = {
    hit, top: ROOF,
    base: new THREE.Vector3(xr + 0.37, 0, zl),     // you on the rungs, outside the rails
    exit: new THREE.Vector3(HX - 0.9, 0, zl),      // you on the roof, inside the parapet
  };
}
