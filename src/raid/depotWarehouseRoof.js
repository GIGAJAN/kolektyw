// The goods shed's one roof: rusty corrugated iron on two slopes over the old part and the
// annex together (z -24..12 in the shed's local frame), a ridge cap, barge boards on both
// gables and a brick chimney. A sweep's plank walkway runs along the whole ridge, with an iron
// ladder up each gable to a little plank stage at its end (north and south).
//
// You can walk on the slopes too: they are approximated by thin solid steps (each 0.26 m
// higher than the next, less than PLAYER.stepHeight, so you simply walk up them). The sheets'
// holes are only in the picture; the colliders under them are solid. The walls under the
// eaves are tall solids, so you can't walk off the sides or the gable edges either.
//
// Returns meshes, solids (local frame) and the ladders in the shape ladders.js wants
// ({ hit, base, exit, top }; base/exit are local points).
import * as THREE from 'three';
import { roofTexture } from './depotTextures.js';
import { COL, lambert, at, box } from './depotWarehouseParts.js';

const TILE_Z = 12;                 // sheets along the shed, so the holes are only where we put them
const STEPS = 8;                   // colliders per slope

export function createRoof({ DX, H, GABLE, zS, zN, seed, brickTex }) {
  const group = new THREE.Group();
  const solids = [];
  const slope = Math.atan2(GABLE, DX), cosS = Math.cos(slope), sinS = Math.sin(slope);
  const slant = Math.hypot(DX + 0.5, GABLE + 0.2);
  const xc = (DX + 0.5) / 2, yc = H + GABLE / 2 + 0.05;
  const surf = (x) => yc + (xc - Math.abs(x)) * Math.tan(slope) + 0.04 / cosS;   // top of the sheets

  // ---- the sheets: 2 x 12 tiles a side, a texture each (a few with holes) ----
  const mat = (tex) => new THREE.MeshLambertMaterial({ map: tex, alphaTest: 0.5 });
  const plain = [0, 1, 2].map((i) => mat(roofTexture(seed + 3 + i, { holes: 0, cut: true })));
  const holed = [mat(roofTexture(seed + 5, { holes: 2, cut: true })), mat(roofTexture(seed + 9, { holes: 1, cut: true }))];
  const holes = { 1: [[0, 2], [1, 5], [0, 7], [1, 10]], '-1': [[1, 1], [0, 8], [1, 11]] };
  const z0 = zS - 0.4, tileLen = (zN + 0.4 - z0) / TILE_Z;
  for (const side of [-1, 1]) {
    for (let a = 0; a < 2; a++) for (let b = 0; b < TILE_Z; b++) {
      const hasHole = holes[side].some(([ha, hb]) => ha === a && hb === b);
      const m = hasHole ? holed[(a + b) % 2] : plain[(a + b * 2) % 3];
      const u = (a - 0.5) * slant / 2;
      const tile = box(slant / 2, 0.08, tileLen, m);
      tile.position.set(side * xc + u * side * cosS, yc - u * sinS, z0 + (b + 0.5) * tileLen);
      tile.rotation.z = -side * slope;
      group.add(tile);
    }
  }
  const ridge = H + GABLE + 0.1 + 0.07;      // the top of the ridge cap
  group.add(at(box(0.3, 0.14, zN - zS + 0.9, COL.rust), 0, H + GABLE + 0.1, (zN + zS) / 2));
  // barge boards along both gables
  for (const z of [zN + 0.4, zS - 0.4]) {
    for (const side of [-1, 1]) {
      const bb = box(slant, 0.2, 0.06, COL.plankDark);
      bb.position.set(side * (DX + 0.5) / 2, H + GABLE / 2 - 0.02, z);
      bb.rotation.z = -side * slope;
      group.add(bb);
    }
  }
  // a brick chimney stack on the east slope near the old shed's south end, beside the walkway
  const chimTex = brickTex.clone(); chimTex.needsUpdate = true; chimTex.repeat.set(1, 3);
  const CX = 1.3, CZ = zS + 16;
  group.add(at(box(0.7, 2.4, 0.7, new THREE.MeshLambertMaterial({ map: chimTex })), CX, 7.8, CZ));
  group.add(at(box(0.85, 0.12, 0.85, COL.brickDark), CX, 9.05, CZ));
  solids.push(new THREE.Box3(new THREE.Vector3(CX - 0.4, 6.6, CZ - 0.4), new THREE.Vector3(CX + 0.4, 9.0, CZ + 0.4)));

  // ---- walkable slopes: steps from the walkway down to the walls ----
  const x0 = 0.25, dx = (DX - x0) / STEPS;
  for (const side of [-1, 1]) {
    for (let i = 0; i < STEPS; i++) {
      const xa = x0 + i * dx, top = surf(xa + dx / 2);
      const [lo, hi] = side > 0 ? [xa, xa + dx] : [-xa - dx, -xa];
      solids.push(new THREE.Box3(new THREE.Vector3(lo, top - 0.5, zS), new THREE.Vector3(hi, top, zN)));
    }
  }

  // ---- the walkway along the ridge, full length, with a stage at each gable ----
  const top = ridge + 0.08;                   // the top of the planks
  const W = 0.5, wz0 = zS - 0.4, wz1 = zN + 0.4;
  for (let z = wz0; z < wz1 - 0.01; z += 3.05) {
    const l = Math.min(3, wz1 - z);
    group.add(at(box(W, 0.08, l, COL.plank), 0, ridge + 0.04, z + l / 2));
  }
  for (let z = wz0 + 0.4; z < wz1; z += 0.55) group.add(at(box(W - 0.06, 0.03, 0.06, COL.plankDark), 0, top + 0.015, z));
  const hookMat = lambert(COL.iron);
  for (let z = wz0 + 1.2; z < wz1; z += 3) {
    for (const s of [-1, 1]) {
      const h = box(0.04, 0.9, 0.04, hookMat);
      h.position.set(s * 0.32, ridge - 0.38, z);
      h.rotation.z = -s * 0.5;
      group.add(h);
    }
  }
  solids.push(new THREE.Box3(new THREE.Vector3(-W / 2, ridge - 0.12, wz0), new THREE.Vector3(W / 2, top, wz1)));

  // ---- a gable ladder and its landing stage, at either end (dir +1 north, -1 south) ----
  const LX = -1.6;
  const rail = lambert(COL.iron);
  const railTop = top + 0.9;
  const ladders = [];
  for (const dir of [1, -1]) {
    const zg = dir > 0 ? zN : zS;               // the gable wall
    const RZ = zg + dir * 1.1;                  // the rails' z, outside the roof's overhang
    group.add(at(box(2.7, 0.08, 0.6, COL.plank), -0.75, ridge + 0.04, zg + dir * 0.7));
    solids.push(new THREE.Box3(new THREE.Vector3(-2.1, ridge - 0.12, Math.min(zg + dir * 0.4, zg + dir * 1.0)),
      new THREE.Vector3(0.6, top, Math.max(zg + dir * 0.4, zg + dir * 1.0))));
    // a handrail round the stage's three open sides, so you can't walk off the end of the walkway
    const zEnd = zg + dir * 1.0, zIn = zg + dir * 0.4;
    for (const [xa, za, xb, zb] of [[-2.1, zEnd, 0.6, zEnd], [-2.1, zIn, -2.1, zEnd], [0.6, zIn, 0.6, zEnd]]) {
      const lx = Math.abs(xb - xa) || 0.05, lz = Math.abs(zb - za) || 0.05;
      group.add(at(box(lx, 0.05, lz, rail), (xa + xb) / 2, top + 0.9, (za + zb) / 2));
      group.add(at(box(lx, 0.04, lz, rail), (xa + xb) / 2, top + 0.45, (za + zb) / 2));
      for (const [px, pz] of [[xa, za], [xb, zb]]) group.add(at(box(0.05, 0.9, 0.05, rail), px, top + 0.45, pz));
      solids.push(new THREE.Box3(new THREE.Vector3(Math.min(xa, xb) - 0.05, top - 0.1, Math.min(za, zb) - 0.05),
        new THREE.Vector3(Math.max(xa, xb) + 0.05, top + 1.0, Math.max(za, zb) + 0.05)));
    }
    for (const d of [-0.275, 0.275]) {
      group.add(at(box(0.05, railTop, 0.05, rail), LX + d, railTop / 2, RZ));
      group.add(at(box(0.05, 0.05, 0.5, rail), LX + d, ridge - 0.05, zg + dir * 0.75));   // struts under the stage
    }
    for (let y = 0.5; y < top; y += 0.35) group.add(at(box(0.55, 0.04, 0.04, rail), LX, y, RZ));
    for (const y of [1.6, 3.6, 5.6]) {          // brackets back to the wall
      for (const d of [-0.275, 0.275]) group.add(at(box(0.05, 0.05, 1.1, rail), LX + d, y, zg + dir * 0.55));
    }
    const hit = new THREE.Mesh(new THREE.BoxGeometry(0.8, top + 0.4, 0.4), new THREE.MeshBasicMaterial({ visible: false }));
    hit.position.set(LX, (top + 0.4) / 2, RZ + dir * 0.1);
    group.add(hit);
    ladders.push({
      hit, top,
      base: new THREE.Vector3(LX, 0, RZ + dir * 0.37),   // you on the rungs, just outside the rails
      exit: new THREE.Vector3(0, 0, zg - dir * 0.8),     // you on the planks
    });
  }
  return { group, solids, ladders };
}
