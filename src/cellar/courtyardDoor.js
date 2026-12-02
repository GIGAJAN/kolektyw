// The stairwell door in the cellar's back wall (#88): E "Wyjdź na podwórko" takes you up to the
// courtyard and the elevator build site. (The other door, in the right wall, still leads to the raids.)
import * as THREE from 'three';
import { ROOM } from './room.js';
import { rustySteel, surfaceMaterial } from './textures.js';
import { createInteraction } from '../interact.js';

const X = -3.2, W = 0.95, H = 2.0;
const Z = -ROOM.d / 2 + 0.04; // flat against the inside of the back wall

function sign() {
  const c = document.createElement('canvas');
  c.width = 256; c.height = 64;
  const g = c.getContext('2d');
  g.fillStyle = '#5a4632'; g.fillRect(0, 0, 256, 64);
  g.strokeStyle = '#e8dfc8'; g.lineWidth = 3; g.strokeRect(4, 4, 248, 56);
  g.fillStyle = '#e8dfc8'; g.font = 'bold 22px monospace'; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText('↑ NA PODWÓRKO', 128, 33);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export function createCourtyardDoor(camera, { goTo, isPlaying = () => true }) {
  const g = new THREE.Group();
  const frameMat = new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 0.7, metalness: 0.5 });
  const part = (sx, sy, sz, x, y, z, mat) => {
    const m = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), mat);
    m.position.set(x, y, z);
    m.castShadow = m.receiveShadow = true;
    g.add(m);
    return m;
  };
  part(0.08, H + 0.08, 0.06, X - W / 2 - 0.04, (H + 0.08) / 2, Z, frameMat); // frame
  part(0.08, H + 0.08, 0.06, X + W / 2 + 0.04, (H + 0.08) / 2, Z, frameMat);
  part(W + 0.16, 0.08, 0.06, X, H + 0.04, Z, frameMat);
  const leaf = part(W, H, 0.05, X, H / 2, Z + 0.01, surfaceMaterial(rustySteel(), { bump: 0.5, metalness: 0.6 }));
  part(0.12, 0.04, 0.06, X + W / 2 - 0.15, 1.0, Z + 0.05, new THREE.MeshStandardMaterial({ color: 0x8a7a3a, metalness: 0.8, roughness: 0.4 })); // handle
  const plate = new THREE.Mesh(new THREE.PlaneGeometry(0.7, 0.175), new THREE.MeshStandardMaterial({ map: sign(), roughness: 0.9 }));
  plate.position.set(X, H + 0.25, Z + 0.04);
  g.add(plate);
  // Cold evening light leaking in under the door.
  const crack = new THREE.Mesh(new THREE.PlaneGeometry(W - 0.1, 0.02), new THREE.MeshBasicMaterial({ color: 0xc8d6e8 }));
  crack.position.set(X, 0.012, Z + 0.05);
  g.add(crack);

  const use = createInteraction(camera, leaf, { text: 'Wyjdź na podwórko', maxDistance: 2.4, onUse: () => goTo('courtyard') });
  return {
    object: g,
    update() {
      if (isPlaying()) use.update();
      else use.reset();
    },
    reset() { use.reset(); },
  };
}
