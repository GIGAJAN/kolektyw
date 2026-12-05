// The overhead traction line (контактная сеть) over the depot's main line: spun-concrete poles
// with insulated cantilever arms, a carrying cable, the contact wire hung under it on droppers,
// a lattice anchor pole with a counterweight stack, and a rigid cross-span over the siding fan.
// Soviet 3 kV DC. Every number, and the document it came from, is in src/data/catenary.js
// and docs/TRACTION.md.
//
// Stage 1 builds the objects only. It returns the hooks the later stages need (ladders,
// liveWires, cutSpots) as plain data; nothing in here kills, cuts or makes a noise yet.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { CATENARY as C } from '../data/catenary.js';

const COL = {
  concrete: 0x8f8d84, damp: 0x7a7870, steel: 0x2b2d27, rust: 0x5a3a26,
  porcelain: 0xb5b1a0, copper: 0xc87533, cream: 0xe8dfc8, plate: 0xcdb98a,
  red: 0xd9583b, black: 0x1e1d1b,
};
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), lambert(c));
const cyl = (r0, r1, h, c, seg = 8) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), lambert(c));
const V = (x, y, z) => new THREE.Vector3(x, y, z);

// A wire as a chain of thin boxes on a parabola, the same trick as depotPowerLine.js, but it
// also hands back the points it sampled so the droppers can hang off them.
function wireRun(a, b, sagPerM, thick, parts) {
  const len = a.distanceTo(b);
  const sag = len * sagPerM;
  const N = Math.max(4, Math.round(len / 2.5));
  const m = new THREE.Matrix4(), up = V(0, 1, 0);
  const pts = [a.clone()];
  let prev = a.clone();
  for (let i = 1; i <= N; i++) {
    const t = i / N;
    const p = a.clone().lerp(b, t);
    p.y -= 4 * sag * t * (1 - t);
    const mid = prev.clone().add(p).multiplyScalar(0.5);
    const geo = new THREE.BoxGeometry(thick, thick, prev.distanceTo(p) + 0.01);
    m.lookAt(mid, p, up);
    m.setPosition(mid);
    geo.applyMatrix4(m);
    parts.push(geo);
    pts.push(p.clone());
    prev = p;
  }
  return pts;
}

// A porcelain insulator chain: a pin and `discs` ribbed plates. 3 kV DC needs two at an
// ordinary pole and three at an anchor. Origin at its foot, like depotPowerLine.js.
function insulatorChain(discs) {
  const g = new THREE.Group();
  g.add(at(cyl(0.025, 0.025, 0.12, COL.steel, 5), 0, 0.06, 0));
  for (let i = 0; i < discs; i++) {
    const r = 0.07 - 0.008 * i;
    g.add(at(cyl(r, r + 0.012, 0.05, COL.porcelain, 8), 0, 0.1 + i * 0.065, 0));
  }
  return g;
}

// The 300 x 150 mm plate: pale ground, red border, a red lightning arrow, black lettering.
function warnPlate() {
  const [w, h] = C.plateSize;
  const g = new THREE.Group();
  g.add(at(box(w, h, 0.012, COL.red), 0, 0, 0));                      // the red border
  g.add(at(box(w - 0.03, h - 0.03, 0.014, COL.cream), 0, 0, 0.004));  // the pale ground
  for (const [x, y] of [[-0.006, 0.018], [0.008, -0.018]]) {          // the red arrow, two slanted bars
    const b = box(0.018, 0.05, 0.016, COL.red);
    b.position.set(x, y, 0.012);
    b.rotation.z = 0.5;
    g.add(b);
  }
  g.add(at(box(w - 0.08, 0.011, 0.016, COL.black), 0, -0.052, 0.012)); // the line of black lettering
  return g;
}

// The stencilled pole number. The digits read as one dark block at our distances.
function numberPlate() {
  const g = new THREE.Group();
  g.add(at(box(0.12, 0.17, 0.012, COL.plate), 0, 0, 0));
  g.add(at(box(0.065, 0.09, 0.015, COL.black), 0, 0, 0.004));
  return g;
}

// A spun-concrete pole (СО 136.6): a hollow tapered tube. The dark ring on top sells the hollow
// section, and the earthing strap running down to the rail is why the pole is safe to touch.
function concretePole(h) {
  const g = new THREE.Group();
  g.add(at(cyl(C.poleR1, C.poleR0, h, COL.concrete), 0, h / 2, 0));
  g.add(at(cyl(C.poleR1 * 0.82, C.poleR1 * 0.82, 0.07, COL.black, 8), 0, h, 0));
  // The strap follows the taper, or it sinks into the concrete: the pole is 10 cm wider at the foot.
  const strap = box(0.05, h - 0.4, 0.014, COL.steel);
  strap.position.set((C.poleR0 + C.poleR1) / 2 + 0.01, (h - 0.4) / 2, 0);
  strap.rotation.z = Math.atan2(C.poleR0 - C.poleR1, h);
  g.add(strap);
  g.add(at(cyl(C.poleR0 * 1.12, C.poleR0 * 1.2, 0.18, COL.damp, 8), 0, 0.09, 0));  // the damp, cracked foot
  return g;
}

// The lattice anchor pole, leaning its permitted few centimetres against the pull of the wires.
function latticePole(h) {
  const g = new THREE.Group();
  const s = 0.23;
  for (const [dx, dz] of [[-s, -s], [s, -s], [-s, s], [s, s]]) g.add(at(box(0.055, h, 0.055, COL.steel), dx, h / 2, dz));
  for (let y = 0.6; y < h - 0.4; y += 0.9) {
    for (const dz of [-s, s]) {
      g.add(at(box(s * 2, 0.035, 0.035, COL.steel), 0, y, dz));
      // The brace lies in the face it braces: that face's posts stand apart along x, so it is
      // sized along x and tilted about z. Sized along z it poked straight out of the lattice.
      const br = box(Math.hypot(s * 2, 0.9), 0.032, 0.032, COL.rust);
      br.position.set(0, y + 0.45, dz);
      br.rotation.z = Math.atan2(0.9, s * 2);
      g.add(br);
    }
  }
  return g;
}

// An insulated cantilever: the arm reaches from the pole out over the track on a telescopic tie,
// with the insulator chain at the pole end, which is what makes it insulated. `reach` is signed,
// so the arm follows the wire's zigzag.
function cantilever(reach, discs) {
  const g = new THREE.Group();
  const len = Math.abs(reach);
  const dir = Math.sign(reach) || 1;
  const arm = cyl(C.armTubeR, C.armTubeR, len, COL.steel, 6);
  arm.rotation.z = Math.PI / 2;
  arm.position.set(dir * len / 2, 0, 0);
  g.add(arm);
  const tie = cyl(0.018, 0.018, Math.hypot(len, 1.1), COL.rust, 5);
  tie.position.set(dir * len / 2, 0.55, 0);
  tie.rotation.z = -Math.atan2(dir * len, -1.1);
  g.add(tie);
  const ins = insulatorChain(discs);
  ins.position.set(dir * 0.17, -0.3, 0);
  g.add(ins);
  return g;
}

// The counterweight stack at the anchor: 25 kg concrete discs on a rod, hanging clear of the
// ground. How high they sit is how you tell at a glance that the wire is still tensioned.
function counterweights(h) {
  const g = new THREE.Group();
  const [r, t] = C.weightDisc;
  g.add(at(cyl(0.025, 0.025, h, COL.steel, 6), 0, h / 2, 0));
  let y = C.weightClear + t / 2;
  for (let i = 0; i < 9 && y < h - 0.3; i++) {
    g.add(at(cyl(r, r, t * 0.8, COL.concrete, 10), 0, y, 0));
    y += t;
  }
  return g;
}

// A rigid cross-span (ригель): a box truss of four chords on two four-post legs, bridging the
// tracks where a pole has nowhere to stand. Real beams come in fixed lengths and the lattice
// grows with them. `yLow` is the lower chord, and it has to clear the carrier it holds up.
function rigidCrossSpan(x0, x1, yLow, deep, wide) {
  const g = new THREE.Group();
  const len = x1 - x0;
  const midX = (x0 + x1) / 2;
  for (const y of [yLow, yLow + deep]) {
    for (const z of [0, wide]) g.add(at(box(len, 0.06, 0.06, COL.steel), midX, y, z));
  }
  const bay = 1.6;
  for (let x = x0 + bay / 2; x < x1 - bay / 2; x += bay) {
    for (const z of [0, wide]) {
      const br = box(Math.hypot(bay, deep), 0.035, 0.035, COL.rust);
      br.position.set(x, yLow + deep / 2, z);
      br.rotation.z = Math.atan2(deep, bay) * (x > midX ? -1 : 1);
      g.add(br);
    }
  }
  for (const x of [x0, x1]) {
    for (const [ox, oz] of [[-0.17, 0], [0.17, 0], [-0.17, wide], [0.17, wide]]) {
      g.add(at(box(0.07, yLow, 0.07, COL.steel), x + ox, yLow / 2, oz));
    }
    for (let y = 1.2; y < yLow - 0.5; y += 1.8) {        // the legs get their own little bracing
      g.add(at(box(0.4, 0.035, 0.035, COL.steel), x, y, 0));
      g.add(at(box(0.4, 0.035, 0.035, COL.steel), x, y, wide));
    }
  }
  return g;
}

// Picks the shortest real beam that reaches: a cross-span is a catalogue part, not a cut-to-fit one.
export function beamLength(need) {
  return C.cross.lengths.find((l) => l >= need) ?? C.cross.lengths[C.cross.lengths.length - 1];
}

// The real table ties the lattice to the span: 500 mm deep up to 16.9 m, 700 to 22.5 m, 1200 above.
function latticeDepth(len) { return len <= 16.9 ? 0.5 : len <= 22.5 ? 0.7 : 1.2; }

/**
 * Builds the run. `nodes` says where the wire is held up, north to south:
 *   { z, kind: 'pole',   x }        a concrete pole with a cantilever arm
 *   { z, kind: 'gantry', x0, x1 }   a rigid cross-span, where a pole has nowhere to stand
 * The last node is the anchor: it gets the lattice pole and the counterweights.
 * Called with nothing it falls back to the run in src/data/catenary.js, which is what the
 * standalone preview page uses.
 *
 * Returns { group, colliders (Box3), navBoxes, sightBoxes, keepClear ([x, z, radius]),
 *           ladders ({ hit, base, exit, top }), liveWires ({ from, to, r, wire }),
 *           cutSpots ({ at, span, coils }) }.
 */
export function createCatenary({ nodes } = {}) {
  const group = new THREE.Group();
  const solids = new THREE.Group();
  solids.userData.acoustic = 'concrete';
  const copper = [], thin = [];
  const colliders = [], navBoxes = [], sightBoxes = [], keepClear = [];
  const ladders = [], liveWires = [], cutSpots = [];

  let list = nodes;
  if (!list || !list.length) {
    list = [];
    for (let i = 0; i < C.run.count; i++) {
      const z = C.run.z0 - i * C.run.span;
      list = list.concat(i === 0
        ? [{ z, kind: 'gantry', x0: C.cross.x0, x1: C.cross.x0 + C.cross.len }]
        : [{ z, kind: 'pole', x: C.poleOffset * C.run.side }]);
    }
  }
  const N = list.length;

  // Where every wire hangs: the contact wire swings its 300 mm either side of the track centre,
  // alternating support to support, and the carrier rides 1.8 m above it.
  const nodeAt = list.map((n, i) => {
    const zig = (i % 2 ? 1 : -1) * C.zigzag;
    return { ...n, zig, carrier: V(zig, C.carrierY, n.z), contact: V(zig, C.wireY, n.z) };
  });

  nodeAt.forEach((n, i) => {
    const anchor = i === N - 1;

    if (n.kind === 'gantry') {
      const x1 = n.x1 ?? (n.x0 + beamLength(C.cross.len));
      const deep = latticeDepth(x1 - n.x0);
      solids.add(at(rigidCrossSpan(n.x0, x1, C.cross.yLow, deep, C.cross.wide), 0, 0, n.z));
      // The carrier hangs off the beam on a rod and an insulator chain instead of a cantilever.
      const drop = C.cross.yLow - C.carrierY;
      solids.add(at(box(0.03, drop, 0.03, COL.steel), n.zig, C.carrierY + drop / 2, n.z));
      const ins = insulatorChain(C.discsSuspension);
      ins.position.set(n.zig, C.carrierY, n.z);
      solids.add(ins);
      for (const x of [n.x0, x1]) {
        colliders.push(new THREE.Box3(V(x - 0.26, 0, n.z - 0.1), V(x + 0.26, C.cross.yLow, n.z + C.cross.wide + 0.1)));
        navBoxes.push({ x0: x - 0.55, z0: n.z - 0.4, x1: x + 0.55, z1: n.z + C.cross.wide + 0.4 });
        sightBoxes.push({ x0: x - 0.22, z0: n.z - 0.1, x1: x + 0.22, z1: n.z + C.cross.wide + 0.1 });
        keepClear.push([x, n.z, 1.4]);
      }
    } else {
      const poleX = n.x ?? C.poleOffset * C.run.side;
      const side = Math.sign(poleX) || 1;
      const h = C.poleH;
      const pole = anchor ? latticePole(h) : concretePole(h);
      pole.position.set(poleX, 0, n.z);
      if (anchor) pole.rotation.z = -side * 0.004;      // the permitted lean against the pull
      solids.add(pole);

      const reach = n.zig - poleX;
      const arm = cantilever(reach, anchor ? C.discsAnchor : C.discsSuspension);
      arm.position.set(poleX, C.carrierY, n.z);
      solids.add(arm);

      // The registration arm that pushes the contact wire into its zigzag. It has to reach the
      // wire, not stop short of it, so it spans the whole way and the short link drops to the wire.
      const reg = cyl(0.021, 0.021, Math.abs(reach), COL.steel, 5);
      reg.rotation.z = Math.PI / 2;
      reg.position.set(poleX + reach / 2, C.wireY + 0.3, n.z);
      solids.add(reg);
      solids.add(at(box(0.022, 0.3, 0.022, COL.steel), n.zig, C.wireY + 0.15, n.z));

      const warn = warnPlate();
      warn.position.set(poleX + C.poleR0 * 1.1 * side, C.plateY, n.z);
      warn.rotation.y = side > 0 ? Math.PI / 2 : -Math.PI / 2;
      solids.add(warn);
      const num = numberPlate();
      num.position.set(poleX, C.plateY + 0.55, n.z + C.poleR0 * 1.1);
      solids.add(num);

      if (anchor) {
        const cw = counterweights(C.carrierY - 1.6);
        cw.position.set(poleX + 0.5 * side, 0, n.z);
        solids.add(cw);
      }

      // Climbable: every ordinary pole. You grab it on the side you came from, never through the
      // concrete; but not on the track side, where the arms reach out over the rails and you would
      // climb through them (and into the live wire), so from there you take the nearer of north/south.
      // `top` stops you a metre under the live wire, and with no `exit` you stay up there until you
      // climb back down (S). What your hands do up there is a later stage.
      if (!anchor) {
        const baseFor = (px, pz) => {
          let dx = px - poleX, dz = pz - n.z;
          if (dx * side < 0) { dx = 0; dz = Math.sign(dz) || 1; }   // track side: go round to north/south
          const d = Math.hypot(dx, dz) || 1;
          return { x: poleX + (dx / d) * C.climbOffset, z: n.z + (dz / d) * C.climbOffset };
        };
        ladders.push({ hit: pole, base: baseFor(poleX + side, n.z), baseFor, exit: null, top: C.wireY - 1 });
      }

      colliders.push(new THREE.Box3(V(poleX - 0.3, 0, n.z - 0.3), V(poleX + 0.3, h, n.z + 0.3)));
      navBoxes.push({ x0: poleX - 0.6, z0: n.z - 0.6, x1: poleX + 0.6, z1: n.z + 0.6 });
      sightBoxes.push({ x0: poleX - 0.25, z0: n.z - 0.25, x1: poleX + 0.25, z1: n.z + 0.25 });
      keepClear.push([poleX, n.z, 1.4]);
    }
  });

  for (let i = 0; i < N - 1; i++) {
    const a = nodeAt[i], b = nodeAt[i + 1];
    const reach = Math.abs(a.z - b.z);
    const carrier = wireRun(a.carrier, b.carrier, C.sagPerM, C.wireThick, copper);
    const contact = wireRun(a.contact, b.contact, C.sagPerM * 0.08, C.wireThick, copper);
    const stepM = reach / (carrier.length - 1);
    const every = Math.max(1, Math.round(C.dropperEvery / stepM));
    for (let k = every; k < carrier.length - 1; k += every) {
      const top = carrier[k], bot = contact[k];
      const len = top.y - bot.y;
      if (len <= 0.1) continue;
      const g = new THREE.BoxGeometry(0.022, len, 0.022);
      g.translate((top.x + bot.x) / 2, bot.y + len / 2, (top.z + bot.z) / 2);
      thin.push(g);
    }
    // The wire is always live (CATENARY.alwaysLive): these need no state, only a position.
    liveWires.push({ from: a.contact.clone(), to: b.contact.clone(), r: C.killRadius, wire: 'contact' });
    liveWires.push({ from: a.carrier.clone(), to: b.carrier.clone(), r: C.killRadius, wire: 'carrier' });
    cutSpots.push({ at: a.contact.clone(), span: i, coils: C.coilsPerSpan });
  }

  // The wires stay meshes of their own: mergeStatic() in depot.js must not bake them in.
  const wires = new THREE.Mesh(mergeGeometries(copper), lambert(COL.copper));
  const droppers = new THREE.Mesh(mergeGeometries(thin), lambert(COL.steel));
  for (const m of [wires, droppers]) {
    m.userData.noMerge = true;
    m.userData.groundOnly = true;   // takes shadow, never casts it
    m.frustumCulled = false;        // the box is long and thin; skip a wrong cull
  }
  group.add(wires, droppers, solids);

  return { group, colliders, navBoxes, sightBoxes, keepClear, ladders, liveWires, cutSpots };
}
