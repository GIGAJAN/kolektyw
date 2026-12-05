// The picture a SpotLight projects (SpotLight.map): it shapes the beam. 'retro' is a cheap 1990s
// torch: a bright hotspot off to one side, a darker ring round it, a dim soft fringe and a few
// faint reflector rings. 'clean' is an even soft disc (headlamp, cold bulb). Made once, in code.
import * as THREE from 'three';

const SIZE = 128;
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

function make(valueAt) {
  const c = document.createElement('canvas');
  c.width = c.height = SIZE;
  const ctx = c.getContext('2d');
  const img = ctx.createImageData(SIZE, SIZE);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      const u = (x + 0.5) / SIZE * 2 - 1, v = (y + 0.5) / SIZE * 2 - 1; // -1..1
      const r = Math.hypot(u, v);
      // The outer edge is always black, so nothing leaks outside the cone.
      const g = Math.max(0, Math.min(1, valueAt(u, v, r) * (1 - smooth(0.85, 1, r)))) * 255;
      const i = (y * SIZE + x) * 4;
      img.data[i] = img.data[i + 1] = img.data[i + 2] = g;
      img.data[i + 3] = 255;
    }
  }
  ctx.putImageData(img, 0, 0);
  const tex = new THREE.CanvasTexture(c); // plain numbers (no colour-space curve): the grey is the brightness
  tex.minFilter = tex.magFilter = THREE.LinearFilter;
  tex.generateMipmaps = false;
  return tex;
}

const retro = (u, v, r) => {
  const spot = 1 - smooth(0.1, 0.62, r);            // the main disc
  const ring = 1 - 0.25 * smooth(0.42, 0.55, r) * (1 - smooth(0.55, 0.8, r)); // darker ring just outside it
  const fringe = 0.35 * (1 - smooth(0.45, 0.98, r)); // dim soft halo
  const hot = Math.exp(-(((u - 0.14) ** 2 + (v + 0.1) ** 2) / 0.06)); // hotspot, off-centre
  const rings = 1 + 0.08 * Math.sin(r * 38);        // faint reflector rings
  return (spot * (0.75 + 0.25 * hot) * rings * ring + fringe * (1 - spot)) * 1.05;
};
const clean = (u, v, r) => 1 - smooth(0.55, 0.98, r);

let textures = null;
/** kind: 'retro' | 'clean'. Both textures exist from the start, so switching never recompiles shaders. */
export function flashlightCookie(kind) {
  textures ??= { retro: make(retro), clean: make(clean) };
  return textures[kind] ?? textures.clean;
}
