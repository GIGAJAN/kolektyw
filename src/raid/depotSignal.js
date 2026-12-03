// A Soviet shunting signal (маневровый светофор) on a mast, guarding the way from the
// siding out onto the main line: a black two-lens head with a white edge, the lenses
// under long visors, a little number plate «М2» under it, a ladder up the mast, a
// concrete foot and a grey relay cabinet beside it. It shows a dim blue (no shunting);
// the moon-white lens above is dark. Built facing -z (the lenses look at a shunter
// coming from -z), standing on the ground at the origin.
import * as THREE from 'three';

const COL = {
  black: 0x1e1d1b, white: 0xa7adaf, mast: 0x5f5d56, concrete: 0x8f8d84, cabinet: 0x5e6660,
  blue: 0x4a6a8a, lunar: 0xa7adaf, rust: 0x5a3a26, plate: 0xe8dfc8,
};
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const box = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), typeof c === 'number' ? lambert(c) : c);
const cyl = (r0, r1, h, c, seg = 10) => new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, h, seg), typeof c === 'number' ? lambert(c) : c);

function plateTexture(text) {
  const c = document.createElement('canvas');
  c.width = 64; c.height = 40;
  const g = c.getContext('2d');
  g.fillStyle = '#c9c2ad'; g.fillRect(0, 0, 64, 40);
  g.strokeStyle = '#1e1d1b'; g.lineWidth = 3; g.strokeRect(2, 2, 60, 36);
  g.fillStyle = '#1e1d1b'; g.font = 'bold 24px monospace'; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(text, 32, 21);
  for (let i = 0; i < 30; i++) { g.fillStyle = 'rgba(90,58,38,0.35)'; g.fillRect(Math.random() * 64, Math.random() * 40, 2 + Math.random() * 4, 2); }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export function createShuntingSignal(name = 'М2') {
  const g = new THREE.Group();
  const MAST = 4.4;
  // concrete foot, the mast (a tapered tube, paint gone to grey), rust at the bottom
  g.add(at(box(0.7, 0.35, 0.7, COL.concrete), 0, 0.17, 0));
  g.add(at(cyl(0.11, 0.14, MAST, COL.mast, 8), 0, 0.35 + MAST / 2, 0));
  g.add(at(cyl(0.15, 0.15, 0.4, COL.rust, 8), 0, 0.55, 0));
  // the ladder up its back, to a small railing platform under the head
  for (const s of [-1, 1]) g.add(at(box(0.04, MAST - 0.6, 0.04, COL.black), s * 0.17, 0.35 + (MAST - 0.6) / 2 + 0.3, 0.22));
  for (let y = 0.8; y < MAST; y += 0.32) g.add(at(box(0.34, 0.03, 0.03, COL.black), 0, y, 0.22));
  g.add(at(box(0.7, 0.04, 0.55, COL.black), 0, MAST - 0.05, 0.12));
  for (const s of [-1, 1]) g.add(at(box(0.03, 0.5, 0.03, COL.black), s * 0.34, MAST + 0.2, 0.36));
  g.add(at(box(0.7, 0.03, 0.03, COL.black), 0, MAST + 0.45, 0.36));

  // the head: a black back plate with a white edge, two lenses one above the other
  const head = new THREE.Group();
  head.position.set(0, MAST + 0.75, -0.05);
  g.add(head);
  head.add(at(box(0.62, 1.1, 0.12, COL.white), 0, 0, 0.02));         // the white edge
  head.add(at(box(0.54, 1.02, 0.14, COL.black), 0, 0, 0));           // the black face
  head.add(at(box(0.4, 0.9, 0.3, COL.black), 0, 0, 0.18));           // the housing behind
  const lenses = {};
  for (const [key, y, colour, glow] of [['lunar', 0.24, COL.lunar, 0.0], ['blue', -0.24, COL.blue, 0.55]]) {
    const lens = cyl(0.13, 0.13, 0.04, new THREE.MeshLambertMaterial({ color: colour, emissive: colour, emissiveIntensity: glow }), 14);
    lens.rotation.x = Math.PI / 2;
    head.add(at(lens, 0, y, -0.08));
    lenses[key] = lens;
    // the visor: a half tube sticking out over the lens
    const visor = new THREE.Mesh(new THREE.CylinderGeometry(0.16, 0.16, 0.28, 12, 1, true, -Math.PI / 2, Math.PI), lambert(COL.black, { side: THREE.DoubleSide }));
    visor.rotation.x = -Math.PI / 2;          // the open half faces down
    head.add(at(visor, 0, y, -0.2));
  }
  // the number plate under the head
  const plate = new THREE.Mesh(new THREE.PlaneGeometry(0.42, 0.26), new THREE.MeshLambertMaterial({ map: plateTexture(name) }));
  plate.rotation.y = Math.PI;
  g.add(at(plate, 0, MAST + 0.02, -0.16));

  // the relay cabinet (релейный шкаф) beside the foot, with a cable trough to the track
  const cab = new THREE.Group();
  cab.position.set(-1.0, 0, 0.3);
  cab.add(at(box(0.6, 1.2, 0.45, COL.cabinet), 0, 0.6, 0));
  cab.add(at(box(0.66, 0.06, 0.5, COL.black), 0, 1.23, 0));
  cab.add(at(box(0.02, 0.2, 0.06, COL.black), 0.25, 0.7, -0.24));     // the handle
  cab.add(at(box(0.5, 0.25, 0.4, COL.concrete), 0, 0.12, 0));
  g.add(cab);
  g.add(at(box(1.6, 0.12, 0.2, COL.concrete), 0.8, 0.06, 0.3));
  return { group: g, lenses };
}
