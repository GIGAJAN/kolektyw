// A Soviet concrete panel fence round the goods yard: the standard slabs with the raised
// diamond pattern, about 4 m by 2.5 m, slotted between concrete posts, rain-stained and
// mossy at the foot. Years of nobody caring: some slabs are broken through (a hole you can
// squeeze through), one has fallen flat, one is gone, one leans, a few have small holes
// with the rebar showing. Two gates: one for the siding, one for the slab road, both with
// rusty steel leaves standing open.
//
// Runs are straight lines of panels. The guards walk the gates (navBoxes have no holes in
// them), the player can use the holes too.
import * as THREE from 'three';
import { rng, toTexture, streaks, rust } from './depotTextures.js';

const PANEL = 4.0, H = 2.5, T = 0.16;
const COL = { concrete: '#8f8d84', mortar: '#5f5d56', moss: '#8a9174', post: 0x7a7870, rustBar: 0x5a3a26, steel: 0x2b2d27 };
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };

// One panel's face: grey concrete with the diamond relief (light upper-left edges, dark
// lower-right ones), rain streaks, moss at the foot, maybe a hole (cut out with alpha).
function panelTexture(seed, { hole = null } = {}) {
  const W = 128, Hh = 80;
  const c = document.createElement('canvas');
  c.width = W; c.height = Hh;
  const g = c.getContext('2d');
  const r = rng(seed);
  g.fillStyle = COL.concrete;
  g.fillRect(0, 0, W, Hh);
  // blotchy weathering
  for (let i = 0; i < 40; i++) {
    g.fillStyle = `rgba(${r() < 0.5 ? '40,40,36' : '170,168,158'},${0.05 + r() * 0.08})`;
    g.fillRect(r() * W, r() * Hh, 4 + r() * 18, 3 + r() * 10);
  }
  // the diamond relief: a frame, then rows of small diamonds
  g.fillStyle = 'rgba(30,29,27,0.35)';
  g.fillRect(4, 4, W - 8, 1); g.fillRect(4, Hh - 6, W - 8, 1); g.fillRect(4, 4, 1, Hh - 10); g.fillRect(W - 5, 4, 1, Hh - 10);
  const dw = 10, dh = 8;
  for (let row = 0; row * dh < Hh - 16; row++) {
    for (let col = 0; col * dw < W - 14; col++) {
      const cx = 10 + col * dw + (row % 2 ? dw / 2 : 0), cy = 11 + row * dh;
      if (cx > W - 9) continue;
      // lit upper edges, shadowed lower edges: reads as a raised pyramid
      g.strokeStyle = 'rgba(200,198,188,0.45)';
      g.beginPath(); g.moveTo(cx - dw / 2 + 1, cy); g.lineTo(cx, cy - dh / 2 + 1); g.lineTo(cx + dw / 2 - 1, cy); g.stroke();
      g.strokeStyle = 'rgba(25,24,22,0.55)';
      g.beginPath(); g.moveTo(cx - dw / 2 + 1, cy); g.lineTo(cx, cy + dh / 2 - 1); g.lineTo(cx + dw / 2 - 1, cy); g.stroke();
    }
  }
  streaks(g, r, 0, W, 0, { count: 14, len: [10, 50], alpha: [0.08, 0.25] });
  rust(g, r, 0, Hh * 0.3, W, Hh, 3, [2, 6]);
  // damp and moss at the foot
  const foot = g.createLinearGradient(0, Hh, 0, Hh - 22);
  foot.addColorStop(0, 'rgba(74,79,63,0.75)');
  foot.addColorStop(1, 'rgba(74,79,63,0)');
  g.fillStyle = foot;
  g.fillRect(0, Hh - 22, W, 22);
  for (let i = 0; i < 18; i++) {
    g.fillStyle = `rgba(138,145,116,${0.25 + r() * 0.4})`;
    g.fillRect(r() * W, Hh - 4 - r() * 14, 2 + r() * 5, 2 + r() * 3);
  }
  // a crack or two
  g.strokeStyle = 'rgba(20,19,16,0.6)';
  for (let i = 0; i < 1 + Math.floor(r() * 2); i++) {
    let x = r() * W, y = r() * Hh;
    g.beginPath(); g.moveTo(x, y);
    for (let k = 0; k < 5; k++) { x += (r() - 0.5) * 16; y += 3 + r() * 6; g.lineTo(x, y); }
    g.stroke();
  }
  if (hole) {
    // A jagged hole: a rough polygon cut out; its rim darkened, rusty rebar stubs poking in.
    const [hx, hy, hw, hh] = hole;
    const pts = [];
    for (let i = 0; i < 14; i++) {
      const a = (i / 14) * Math.PI * 2;
      pts.push([hx + Math.cos(a) * hw * (0.75 + r() * 0.3), hy + Math.sin(a) * hh * (0.75 + r() * 0.3)]);
    }
    g.save();
    g.lineWidth = 5; g.strokeStyle = 'rgba(40,38,34,0.9)';
    g.beginPath(); pts.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.closePath(); g.stroke();
    g.globalCompositeOperation = 'destination-out';
    g.fillStyle = '#000';                          // fully opaque, so the cut is clean
    g.fill();
    g.restore();
    g.fillStyle = '#5a3a26';
    for (let i = 0; i < 6; i++) {
      const [x, y] = pts[Math.floor(r() * pts.length)];
      const a = Math.atan2(hy - y, hx - x);
      g.save(); g.translate(x, y); g.rotate(a); g.fillRect(-2, -1, 8 + r() * 6, 2); g.restore();
    }
  }
  const t = toTexture(c);
  return t;
}

/**
 * runs: [{ a: [x, z], b: [x, z], panels: { index: kind } , gates: [[from, to]] }]
 * kinds: 'hole' (big breach, walk-through), 'small' (small hole, blocks), 'fallen' (lying
 * flat, walk-through), 'missing' (gone, rubble only), 'leaning'. gates: stretches (metres
 * along the run) left open, with a pair of steel gate leaves.
 * Returns { group, colliders (Box3, for the player), sightBoxes, navBoxes }.
 */
export function createConcreteFence(runs, seed = 77) {
  const group = new THREE.Group();
  const colliders = [], sightBoxes = [], navBoxes = [];
  const r = rng(seed);
  // A few shared looks, so not every slab is the same.
  // tinted down a little: bare concrete under the moon would otherwise glow
  const looks = [0, 1, 2, 3].map((i) => new THREE.MeshLambertMaterial({ map: panelTexture(seed + i * 13), color: 0xa8a8a8 }));
  const edge = lambert(0x7a7870);
  const postMat = lambert(COL.post);
  const rubbleMat = lambert(0x6a675e);

  const boxFor = (x0, z0, x1, z1, h = H) => new THREE.Box3(new THREE.Vector3(Math.min(x0, x1), 0, Math.min(z0, z1)), new THREE.Vector3(Math.max(x0, x1), h, Math.max(z0, z1)));

  for (const run of runs) {
    const [ax, az] = run.a, [bx, bz] = run.b;
    const len = Math.hypot(bx - ax, bz - az);
    const ux = (bx - ax) / len, uz = (bz - az) / len;
    const ang = Math.atan2(ux, uz) - Math.PI / 2;        // panel's long side along the run
    const along = (d) => [ax + ux * d, az + uz * d];
    const stretchBox = (from, to) => {
      const [x0, z0] = along(from), [x1, z1] = along(to);
      return [{ x0: Math.min(x0, x1) - (ux === 0 ? 0.1 : 0), z0: Math.min(z0, z1) - (uz === 0 ? 0.1 : 0), x1: Math.max(x0, x1) + (ux === 0 ? 0.1 : 0), z1: Math.max(z0, z1) + (uz === 0 ? 0.1 : 0) }];
    };
    // Fill the stretches between the gates with panels of equal width (at most PANEL), so
    // every gate's posts stand exactly at its edges.
    const cuts = [0];
    for (const [g0, g1] of [...(run.gates || [])].sort((p, q) => p[0] - q[0])) cuts.push(g0, g1);
    cuts.push(len);
    const slots = [];
    for (let k = 0; k < cuts.length; k += 2) {
      const a = cuts[k], b = cuts[k + 1];
      if (b - a < 0.3) continue;
      const n = Math.ceil((b - a) / PANEL - 0.01), w = (b - a) / n;
      for (let j = 0; j < n; j++) slots.push({ d0: a + j * w, d1: a + (j + 1) * w, first: j === 0, last: j === n - 1 });
    }
    for (let i = 0; i < slots.length; i++) {
      const { d0, d1, first, last } = slots[i];
      const dm = (d0 + d1) / 2, w = d1 - d0;
      const [px, pz] = along(d0);
      // a post at every joint (the gates have their own, bigger ones)
      if (!first || d0 < 0.01) group.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.3, H + 0.25, 0.3), postMat), px, (H + 0.25) / 2, pz));
      if (last && len - d1 < 0.01) { const [ex, ez] = along(d1); group.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.3, H + 0.25, 0.3), postMat), ex, (H + 0.25) / 2, ez)); }
      // one box per solid stretch for the guards' walking and eyes
      if (first) navBoxes.push(...stretchBox(d0, slots.slice(i).find((q) => q.last).d1));
      const kind = run.panels?.[i] || null;
      const [cx, cz] = along(dm);
      const mat = kind === 'hole' || kind === 'small'
        ? new THREE.MeshLambertMaterial({ map: panelTexture(seed + i * 7 + run.a[0] * 3, { hole: kind === 'hole' ? [64, 52, 30, 26] : [40 + r() * 50, 30 + r() * 20, 9, 7] }), color: 0xa8a8a8, alphaTest: 0.5, side: THREE.DoubleSide })
        : looks[Math.floor(r() * looks.length)];
      const mats = [edge, edge, edge, edge, mat, mat];
      const slab = new THREE.Mesh(new THREE.BoxGeometry(w - 0.1, H, T), mats);
      slab.rotation.y = ang;
      const [x0, z0] = along(d0), [x1, z1] = along(d1);
      if (kind === 'missing') {
        // gone: a low heap of broken concrete where it stood
        for (let k = 0; k < 5; k++) {
          const s = 0.25 + r() * 0.4;
          const chunk = new THREE.Mesh(new THREE.BoxGeometry(s * 1.6, s * 0.6, s), rubbleMat);
          chunk.rotation.set(r() * 0.5, r() * 3, r() * 0.5);
          const t = (r() - 0.5) * w * 0.8;
          group.add(at(chunk, cx + ux * t + (r() - 0.5) * 0.6, s * 0.25, cz + uz * t + (r() - 0.5) * 0.6));
        }
        continue;
      }
      if (kind === 'fallen') {
        // knocked over outwards, lying flat in the weeds: you walk over it
        slab.rotation.set(0, ang, 0);
        const lie = new THREE.Group();
        lie.position.set(cx, 0, cz);
        lie.rotation.y = ang;
        slab.rotation.set(-Math.PI / 2 + 0.06, 0, 0);
        lie.add(at(slab, 0, T / 2 + 0.05, H / 2 + 0.1));
        group.add(lie);
        continue;
      }
      if (kind === 'leaning') {
        const lean = new THREE.Group();
        lean.position.set(cx, 0, cz);
        lean.rotation.y = ang;
        slab.rotation.set(0.16, 0, 0);
        lean.add(at(slab, 0, H / 2 - 0.05, 0.2));
        group.add(lean);
      } else {
        group.add(at(slab, cx, H / 2, cz));
      }
      if (kind !== 'hole') {
        colliders.push(boxFor(x0 - uz * 0.12, z0 + ux * 0.12, x1 + uz * 0.12, z1 - ux * 0.12));
        sightBoxes.push({ x0: Math.min(x0, x1) - 0.08, z0: Math.min(z0, z1) - 0.08, x1: Math.max(x0, x1) + 0.08, z1: Math.max(z0, z1) + 0.08 });
      } else {
        // the breach: the slab stands, but the hole's foot is low enough to step through
        // (no collider); the posts either side still stop you
        for (const dd of [d0 + 0.05, d1 - 0.05]) {
          const [qx, qz] = along(dd);
          colliders.push(boxFor(qx - 0.4, qz - 0.4, qx + 0.4, qz + 0.4));
        }
      }
    }
    // posts either side of each gate, taller, and the two leaves standing open
    for (const [g0, g1, wide] of run.gates || []) {
      for (const [d, side] of [[g0, -1], [g1, 1]]) {
        const [qx, qz] = along(d);
        group.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.4, H + 0.6, 0.4), postMat), qx, (H + 0.6) / 2, qz));
        colliders.push(boxFor(qx - 0.25, qz - 0.25, qx + 0.25, qz + 0.25));
        const leaf = gateLeaf((g1 - g0) / 2 - 0.15, r);
        leaf.position.set(qx, 0, qz);
        // swung inwards (towards +inward normal), one wide open, the other less
        // (wide: a set angle for both, e.g. folded right back out of a road's way)
        const open = wide ?? (side < 0 ? 1.05 : 0.75 + r() * 0.2);   // open, but not flat: you see them from the road
        leaf.rotation.y = ang + (side < 0 ? 0 : Math.PI) + (run.inward ?? 1) * (side < 0 ? -open : open);
        group.add(leaf);
      }
    }
  }
  return { group, colliders, sightBoxes, navBoxes };
}

// A steel gate leaf: a frame of rusty angle iron, vertical bars, a sheet along the bottom.
// Built along +x from its hinge.
function gateLeaf(w, r) {
  const g = new THREE.Group();
  const rustM = lambert(COL.rustBar), steel = lambert(COL.steel);
  const h = 2.2;
  g.add(at(new THREE.Mesh(new THREE.BoxGeometry(w, 0.07, 0.07), rustM), w / 2, 0.25, 0));
  g.add(at(new THREE.Mesh(new THREE.BoxGeometry(w, 0.07, 0.07), rustM), w / 2, h, 0));
  g.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.08, h, 0.08), rustM), 0.04, h / 2 + 0.1, 0));
  g.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.07, h, 0.07), rustM), w - 0.04, h / 2 + 0.1, 0));
  for (let x = 0.25; x < w - 0.1; x += 0.22) {
    if (r() < 0.08) continue;                       // a bar missing
    g.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.03, h - 0.2, 0.03), steel), x, h / 2 + 0.15, 0));
  }
  g.add(at(new THREE.Mesh(new THREE.BoxGeometry(w - 0.1, 0.7, 0.025), rustM), w / 2, 0.62, 0));
  // a diagonal brace
  const brace = new THREE.Mesh(new THREE.BoxGeometry(Math.hypot(w, h - 0.3), 0.06, 0.06), rustM);
  brace.rotation.z = Math.atan2(h - 0.3, w);
  g.add(at(brace, w / 2, h / 2 + 0.1, 0.02));
  g.rotation.z = 0;
  return g;
}
