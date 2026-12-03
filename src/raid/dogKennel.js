// The dog's kennel (будка) by the guards' hut: a plank box with a tar-paper gable roof,
// a round-topped hole, an old quilted jacket hanging out of it, a dented tin bowl, a
// chain to a stake. Built facing +z (the hole), standing on the ground.
import * as THREE from 'three';

const COL = { plank: 0x5a4632, plankDark: 0x4a3f2e, roof: 0x2a2926, seam: 0x1e1d1b, hole: 0x14160f, bowl: 0x8f8d84, chain: 0x2b2d27, rag: 0x41463a };
const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), lambert(c));

export function createKennel() {
  const g = new THREE.Group();
  const W = 1.0, D = 1.3, H = 0.85;
  // plank walls: horizontal boards, alternating shade
  for (let i = 0; i < 5; i++) {
    const y = 0.12 + i * (H / 5);
    const c = i % 2 ? COL.plank : COL.plankDark;
    g.add(at(box(W, H / 5 - 0.015, 0.04, c), 0, y + H / 10, -D / 2));
    for (const s of [-1, 1]) g.add(at(box(0.04, H / 5 - 0.015, D, c), s * W / 2, y + H / 10, 0));
    // the front: boards either side of the hole, and over it
    if (i < 3) for (const s of [-1, 1]) g.add(at(box(0.27, H / 5 - 0.015, 0.04, c), s * (W / 2 - 0.135), y + H / 10, D / 2));
    else g.add(at(box(W, H / 5 - 0.015, 0.04, c), 0, y + H / 10, D / 2));
  }
  // the hole, dark inside, with a round top
  g.add(at(box(0.44, 0.5, 0.02, COL.hole), 0, 0.37, D / 2 - 0.05));
  const arch = new THREE.Mesh(new THREE.CylinderGeometry(0.22, 0.22, 0.02, 10, 1, false, 0, Math.PI), lambert(COL.hole));
  arch.rotation.set(Math.PI / 2, 0, Math.PI / 2);
  g.add(at(arch, 0, 0.62, D / 2 - 0.05));
  g.add(at(box(W + 0.06, 0.08, D + 0.06, COL.plankDark), 0, 0.06, 0));       // floor on two beams
  // gable roof of tar paper, overhanging
  for (const s of [-1, 1]) {
    const slope = box(W / 2 + 0.22, 0.04, D + 0.3, COL.roof);
    slope.rotation.z = s * -0.55;
    g.add(at(slope, s * 0.25, H + 0.27, 0));
  }
  for (const s of [-1, 1]) {           // gable ends
    const tri = new THREE.Mesh(new THREE.CylinderGeometry(0.6, 0.6, 0.04, 3), lambert(COL.plankDark));
    tri.rotation.set(Math.PI / 2, 0, Math.PI / 2);
    tri.scale.set(1, 1, 0.5);
    g.add(at(tri, 0, H + 0.17, s * (D / 2)));
  }
  g.add(at(box(0.06, 0.05, D + 0.32, COL.seam), 0, H + 0.42, 0));            // ridge batten
  // an old quilted jacket for bedding, half hanging out
  const rag = box(0.5, 0.06, 0.4, COL.rag);
  rag.rotation.x = 0.25;
  g.add(at(rag, 0.05, 0.16, D / 2 + 0.12));
  // the bowl, dented, and the chain to a stake
  const bowl = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.11, 0.07, 9), lambert(COL.bowl));
  bowl.scale.set(1, 1, 0.85);
  g.add(at(bowl, 0.55, 0.035, D / 2 + 0.45));
  g.add(at(box(0.05, 0.25, 0.05, COL.chain), -0.65, 0.12, D / 2 + 0.6));
  for (let i = 0; i < 7; i++) {
    const link = new THREE.Mesh(new THREE.TorusGeometry(0.03, 0.008, 3, 6), lambert(COL.chain));
    link.rotation.set(Math.PI / 2, i % 2 ? Math.PI / 2 : 0, 0);
    g.add(at(link, -0.65 + i * 0.09, 0.02, D / 2 + 0.6 - i * 0.05));
  }
  return g;
}
