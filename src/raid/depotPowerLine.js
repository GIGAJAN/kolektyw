// The old wooden power line: five poles with porcelain insulators, three sagging wires between them,
// the last span crossing the yard fence to the three insulators on the substation roof. A guy wire holds
// the last pole against the pull. Wires are thin dark boxes merged into one mesh (no shadows);
// poles are solid, block sight, and guards walk round them.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { POWER_LINE as PL } from '../data/powerLine.js';
import { SUBSTATION as SUB } from '../data/officeAlarm.js';

const COL = { wood: 0x4a3f2e, steel: 0x2b2d27, black: 0x1e1d1b, porcelain: 0xb5b1a0, concrete: 0x8f8d84 };
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), lambert(c));
const cyl = (r0, r1, h, c, seg = 8) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), lambert(c));

// One thin wire as a chain of small dark boxes sagging like a parabola. Pushes world-space geometries.
function wireGeoms(a, b, sagPerM, parts) {
  const len = a.distanceTo(b);
  const sag = Math.min(0.8, len * sagPerM);
  const N = Math.max(4, Math.round(len / 2.5));
  const prev = a.clone();
  const m = new THREE.Matrix4(), up = new THREE.Vector3(0, 1, 0);
  for (let i = 1; i <= N; i++) {
    const t = i / N;
    const p = a.clone().lerp(b, t);
    p.y -= 4 * sag * t * (1 - t);
    const mid = prev.clone().add(p).multiplyScalar(0.5);
    const geo = new THREE.BoxGeometry(0.028, 0.028, prev.distanceTo(p) + 0.01);
    m.lookAt(mid, p, up);
    m.setPosition(mid);
    geo.applyMatrix4(m);
    parts.push(geo);
    prev.copy(p);
  }
}

// A porcelain insulator: a pin and three ribbed discs. Origin at its foot.
function insulator() {
  const g = new THREE.Group();
  g.add(at(cyl(0.025, 0.025, 0.12, COL.steel, 5), 0, 0.06, 0));
  for (let i = 0; i < 3; i++) g.add(at(cyl(0.05 + 0.02 * (2 - i) + 0.01, 0.07 + 0.02 * (2 - i), 0.05, COL.porcelain, 8), 0, 0.1 + i * 0.065, 0));
  return g;
}

/** Returns { group, colliders (Box3), navBoxes, sightBoxes, keepClear ([x, z, radius] for the groves) }. */
export function createPowerLine() {
  const group = new THREE.Group();
  const poles = new THREE.Group();
  poles.userData.acoustic = 'wood';
  const H = PL.poleH;
  const P = PL.poles.map(([x, z]) => new THREE.Vector3(x, 0, z));

  // The substation roof insulators (depotSubstation.js: three on the transformer's line, tips at H + 0.2 + 0.58).
  const roofTop = SUB.height + 0.2 + 0.58 + 0.05, TX = 0.8, ZS = [-1.2, -0.8, -0.4];
  const roofPts = ZS.map((z) => new THREE.Vector3(SUB.at.x + TX, roofTop, SUB.at.z + z));
  const stationPt = new THREE.Vector3(SUB.at.x + TX, 0, SUB.at.z - 0.8);

  const geoms = [];
  const attachAt = [];                    // per pole: its three insulator tips in world space
  P.forEach((p, i) => {
    const prev = i > 0 ? P[i - 1] : p.clone().add(new THREE.Vector3(0, 0, 10));
    const next = i < P.length - 1 ? P[i + 1] : stationPt;
    const dirIn = p.clone().sub(prev).setY(0).normalize();
    const dirOut = next.clone().sub(p).setY(0).normalize();
    const head = dirIn.clone().add(dirOut).normalize();
    const arm = new THREE.Vector3(head.z, 0, -head.x);        // the crossarm runs across the line
    const pole = new THREE.Group();
    pole.position.copy(p);
    pole.rotation.y = Math.atan2(-arm.z, arm.x);              // local +x -> arm
    poles.add(pole);
    pole.add(at(cyl(0.085, 0.14, H, COL.wood, 7), 0, H / 2, 0));        // tapered trunk
    pole.add(at(box(1.8, 0.1, 0.1, COL.wood), 0, H - 0.45, 0));         // crossarm
    for (const sx of [-1, 1]) {         // two angled braces under the crossarm
      const br = box(0.06, 0.8, 0.06, COL.wood);
      br.position.set(sx * 0.4, H - 0.8, 0);
      br.rotation.z = sx * 0.7;
      pole.add(br);
    }
    pole.updateMatrix();
    const tips = [];
    for (const [lx, ly] of [[-0.75, H - 0.4], [0.75, H - 0.4], [0, H]]) {
      const ins = insulator();
      ins.position.set(lx, ly, 0);
      pole.add(ins);
      tips.push(new THREE.Vector3(lx, ly + 0.3, 0).applyMatrix4(pole.matrix));
    }
    attachAt.push(tips);
  });

  // Match the three conductors by their sideways position across each span so wires never cross.
  const connect = (A, B, from, to) => {
    const d = to.clone().sub(from).setY(0).normalize();
    const side = new THREE.Vector3(d.z, 0, -d.x);
    const sortBy = (arr) => arr.slice().sort((u, v) => u.dot(side) - v.dot(side));
    const sa = sortBy(A), sb = sortBy(B);
    for (let k = 0; k < 3; k++) wireGeoms(sa[k], sb[k], PL.sagPerM, geoms);
  };
  for (let i = 0; i < P.length - 1; i++) connect(attachAt[i], attachAt[i + 1], P[i], P[i + 1]);
  connect(attachAt[P.length - 1], roofPts, P[P.length - 1], stationPt);

  // A guy wire from the last pole down to a concrete anchor, pulling away from the station.
  const lastP = P[P.length - 1];
  const away = lastP.clone().sub(stationPt).setY(0).normalize();
  const anchor = lastP.clone().addScaledVector(away, PL.guyLength);
  wireGeoms(new THREE.Vector3(lastP.x, H - 1.2, lastP.z), new THREE.Vector3(anchor.x, 0.15, anchor.z), 0, geoms);
  poles.add(at(box(0.5, 0.2, 0.5, COL.concrete), anchor.x, 0.1, anchor.z));

  const wires = new THREE.Mesh(mergeGeometries(geoms), lambert(COL.black));
  wires.userData.noMerge = true;       // stays one mesh of its own
  wires.userData.groundOnly = true;    // takes shadows but never casts them
  wires.frustumCulled = false;         // the box is long; skip a wrong cull
  group.add(wires, poles);

  const colliders = [], navBoxes = [], sightBoxes = [], keepClear = [];
  for (const p of P) {
    colliders.push(new THREE.Box3(new THREE.Vector3(p.x - 0.2, 0, p.z - 0.2), new THREE.Vector3(p.x + 0.2, H, p.z + 0.2)));
    navBoxes.push({ x0: p.x - 0.5, z0: p.z - 0.5, x1: p.x + 0.5, z1: p.z + 0.5 });
    sightBoxes.push({ x0: p.x - 0.2, z0: p.z - 0.2, x1: p.x + 0.2, z1: p.z + 0.2 });
    keepClear.push([p.x, p.z, 1.2]);
  }
  colliders.push(new THREE.Box3(new THREE.Vector3(anchor.x - 0.25, 0, anchor.z - 0.25), new THREE.Vector3(anchor.x + 0.25, 0.3, anchor.z + 0.25)));
  keepClear.push([anchor.x, anchor.z, 1.0]);
  return { group, colliders, navBoxes, sightBoxes, keepClear };
}
