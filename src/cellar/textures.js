// Textures for the cellar, painted in code (no image files) so the repo
// stays tiny. Each surface gets three maps: colour, bumpiness and
// roughness (shiny vs matte), which is what makes it look more real.
import * as THREE from 'three';
import { seededRandom } from '../testRoom/textures.js';

// Smooth random "clouds" that repeat seamlessly at the texture edges.
function makeNoise(seed) {
  const rand = seededRandom(seed);
  const N = 256;
  const grid = Float32Array.from({ length: N * N }, () => rand());
  const mod = (a, p) => ((a % p) + p) % p;
  // px, py = how many noise cells fit across the texture (keeps it tileable)
  return (x, y, px, py = px) => {
    const xi = Math.floor(x), yi = Math.floor(y);
    const xf = x - xi, yf = y - yi;
    const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
    const i0 = mod(xi, px), j0 = mod(yi, py);
    const i1 = mod(xi + 1, px), j1 = mod(yi + 1, py);
    const a = grid[j0 * N + i0], b = grid[j0 * N + i1];
    const c = grid[j1 * N + i0], d = grid[j1 * N + i1];
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
  };
}

// Layered noise: big blotches plus finer and finer grain. u, v go from 0 to 1.
function fbm(noise, u, v, baseCells, octaves = 5, periodY = baseCells) {
  let sum = 0, amp = 0.5, norm = 0, fx = baseCells, fy = periodY;
  for (let o = 0; o < octaves; o++) {
    sum += amp * noise(u * fx, v * fy, fx, fy);
    norm += amp;
    amp *= 0.5; fx *= 2; fy *= 2;
  }
  return sum / norm;
}

// Runs paint(u, v) for every pixel; paint returns [r, g, b, height, roughness]
// (all 0..1). Returns a material-ready set of textures.
function paintSurface(size, paint) {
  const canvases = [0, 1, 2].map(() => {
    const c = document.createElement('canvas');
    c.width = c.height = size;
    return c;
  });
  const ctxs = canvases.map((c) => c.getContext('2d'));
  const imgs = ctxs.map((g) => g.createImageData(size, size));
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const [r, g, b, h, rough] = paint(x / size, y / size);
      const i = (y * size + x) * 4;
      const set = (img, R, G, B) => {
        img.data[i] = R * 255; img.data[i + 1] = G * 255; img.data[i + 2] = B * 255; img.data[i + 3] = 255;
      };
      set(imgs[0], r, g, b);
      set(imgs[1], h, h, h);
      set(imgs[2], rough, rough, rough);
    }
  }
  imgs.forEach((img, k) => ctxs[k].putImageData(img, 0, 0));
  const [map, bumpMap, roughnessMap] = canvases.map((c, k) => {
    const t = new THREE.CanvasTexture(c);
    if (k === 0) t.colorSpace = THREE.SRGBColorSpace;
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.anisotropy = 8;
    return t;
  });
  return { map, bumpMap, roughnessMap, canvas: canvases[0] };
}

const clamp01 = (x) => Math.min(1, Math.max(0, x));
const mix = (a, b, t) => a + (b - a) * t;

// Concrete floor: grey screed with damp stains, grit and a few cracks.
export function concreteFloor() {
  const n = makeNoise(11), n2 = makeNoise(12);
  const cracks = crackField(13, 512, 7);
  return paintSurface(512, (u, v) => {
    const stain = fbm(n, u, v, 3, 4);
    const grain = fbm(n2, u, v, 64, 3);
    const crack = cracks(u, v);
    let g = 0.47 + (grain - 0.5) * 0.22 - Math.max(0, stain - 0.5) * 0.45 - crack * 0.25;
    if (n2(u * 256, v * 256, 256) > 0.93) g -= 0.12; // tiny pits
    return [g * 0.98, g * 0.96, g * 0.9, clamp01(0.5 + (grain - 0.5) - crack * 0.6), clamp01(0.85 - stain * 0.25)];
  });
}

// Wall section 2 m wide x 2.4 m tall: whitewashed plaster on top, and the
// classic dark-green oil paint ("lamperia") on the bottom 1.3 m, peeling.
export function paintedWall() {
  const n = makeNoise(21), n2 = makeNoise(22), n3 = makeNoise(23);
  const PAINT_TOP = 1.3 / 2.4; // height of the painted band, as part of the wall
  return paintSurface(512, (u, v) => {
    const h = 1 - v; // 0 at the floor, 1 at the ceiling
    const dirt = fbm(n, u, v, 4, 5);
    const grain = fbm(n2, u, v, 48, 3);
    const peel = fbm(n3, u, v, 6, 5, 7);
    // Damp creeping up from the floor.
    const damp = clamp01((0.35 - h) * 2.5) * (0.5 + dirt);
    let r, g, b, height, rough;
    const onBand = Math.abs(h - PAINT_TOP) < 0.006;
    if (h < PAINT_TOP && peel < 0.66) {
      // Glossy oil paint, slightly uneven
      const s = 0.85 + (grain - 0.5) * 0.15 + (dirt - 0.5) * 0.2;
      [r, g, b] = [0.24 * s, 0.4 * s, 0.34 * s];
      height = 0.6 + (grain - 0.5) * 0.1;
      rough = 0.42 + dirt * 0.2;
    } else {
      // Old whitewash / bare plaster where the paint flaked off
      const s = 0.78 + (grain - 0.5) * 0.18 - Math.max(0, dirt - 0.55) * 0.6;
      [r, g, b] = [s, s * 0.97, s * 0.9];
      height = 0.45 + (grain - 0.5) * 0.3;
      rough = 0.95;
    }
    if (onBand) { r = g = b = 0.12; } // thin dark line on top of the paint
    const d = 1 - damp * 0.45;
    return [r * d, g * d, b * d * 0.97, height, rough];
  });
}

// Cast concrete ceiling slab with the marks of the wooden boards it was poured on.
export function ceilingSlab() {
  const n = makeNoise(31), n2 = makeNoise(32);
  return paintSurface(512, (u, v) => {
    const board = (v * 8) % 1; // 8 boards across the tile
    const seam = board < 0.02 ? 1 : 0; // faint ridge where two boards met
    const grain = fbm(n2, u, v, 64, 3);
    const stain = fbm(n, u, v, 3, 5);
    let g = 0.42 + (grain - 0.5) * 0.14 - seam * 0.03 - Math.max(0, stain - 0.5) * 0.5;
    return [g, g * 0.99, g * 0.97, clamp01(0.5 + (grain - 0.5) * 0.6 + seam * 0.2), 0.95];
  });
}

// Old red bricks with sooty tops, for the fireplace. Tile = 1 m x 0.6 m.
export function sootyBricks() {
  const rand = seededRandom(41);
  const n = makeNoise(42), n2 = makeNoise(43);
  const rows = 8, cols = 4;
  const tint = Array.from({ length: rows * (cols + 1) }, () => [
    0.42 + rand() * 0.18, 0.2 + rand() * 0.08, 0.14 + rand() * 0.06,
  ]);
  return paintSurface(512, (u, v) => {
    const row = Math.floor(v * rows);
    const off = row % 2 ? 0.5 / cols : 0;
    const cu = (u + off) * cols;
    const col = Math.floor(cu) % (cols + 1);
    const fx = cu % 1, fy = (v * rows) % 1;
    const mortar = fx < 0.04 || fx > 0.96 || fy < 0.07 || fy > 0.93;
    const grain = fbm(n2, u, v, 64, 3);
    const soot = fbm(n, u, v, 4, 4);
    let c;
    if (mortar) c = [0.48, 0.46, 0.42];
    else c = tint[row * (cols + 1) + col].map((x) => x * (0.85 + grain * 0.3));
    const s = 1 - clamp01((soot - 0.45) * 2) * 0.75;
    return [c[0] * s, c[1] * s, c[2] * s, mortar ? 0.2 : 0.6 + (grain - 0.5) * 0.4, mortar ? 1 : 0.85];
  });
}

// Vertical wooden planks with chipped brown paint, for the door.
export function paintedPlanks() {
  const n = makeNoise(51), n2 = makeNoise(52);
  const planks = 6;
  return paintSurface(512, (u, v) => {
    const p = (u * planks) % 1;
    const gap = p < 0.03 || p > 0.97;
    const grain = n2(u * 40, v * 3, 40, 3) * 0.6 + n2(u * 160, v * 8, 160, 8) * 0.4;
    const chip = fbm(n, u, v, 8, 5);
    let c, rough, h;
    if (chip > 0.62) { // bare grey wood where paint chipped off
      const s = 0.4 + grain * 0.25;
      c = [s, s * 0.88, s * 0.72]; rough = 0.9; h = 0.4;
    } else {
      const s = 0.7 + grain * 0.3;
      c = [0.33 * s, 0.17 * s, 0.1 * s]; rough = 0.55; h = 0.55;
    }
    if (gap) { c = c.map((x) => x * 0.2); h = 0; }
    return [...c, h + (grain - 0.5) * 0.2, rough];
  });
}

// Rusty sheet steel for the fireplace hood and the chimney pipe.
export function rustySteel() {
  const n = makeNoise(61), n2 = makeNoise(62);
  return paintSurface(256, (u, v) => {
    const rust = fbm(n, u, v, 4, 5);
    const grain = fbm(n2, u, v, 32, 3);
    const t = clamp01((rust - 0.42) * 3);
    const r = mix(0.1, 0.3, t) + (grain - 0.5) * 0.06;
    const g = mix(0.1, 0.14, t) + (grain - 0.5) * 0.05;
    const b = mix(0.11, 0.07, t) + (grain - 0.5) * 0.04;
    return [r, g, b, 0.5 + t * 0.3 + (grain - 0.5) * 0.2, mix(0.45, 0.95, t)];
  });
}

// Random thin dark lines, used as cracks in the concrete.
function crackField(seed, size, count) {
  const rand = seededRandom(seed);
  const c = document.createElement('canvas');
  c.width = c.height = size;
  const g = c.getContext('2d');
  g.strokeStyle = '#fff';
  for (let k = 0; k < count; k++) {
    let x = rand() * size, y = rand() * size, a = rand() * Math.PI * 2;
    g.lineWidth = 0.6 + rand() * 1.2;
    g.beginPath();
    g.moveTo(x, y);
    for (let s = 0; s < 40; s++) {
      a += (rand() - 0.5) * 0.9;
      x += Math.cos(a) * 6; y += Math.sin(a) * 6;
      g.lineTo(x, y);
    }
    g.stroke();
  }
  const data = g.getImageData(0, 0, size, size).data;
  return (u, v) => data[(Math.floor(v * size) * size + Math.floor(u * size)) * 4 + 3] / 255;
}

// Turns a texture set into a material. bump = how strong the relief is.
export function surfaceMaterial(set, { bump = 1, metalness = 0, ...rest } = {}) {
  return new THREE.MeshStandardMaterial({
    map: set.map, bumpMap: set.bumpMap, bumpScale: bump,
    roughnessMap: set.roughnessMap, roughness: 1, metalness, ...rest,
  });
}

// Soft round glow, used for flames, sparks and dust.
export function glowTexture(stretch = 1) {
  const c = document.createElement('canvas');
  c.width = 64; c.height = 64 * stretch;
  const g = c.getContext('2d');
  g.scale(1, stretch);
  const grad = g.createRadialGradient(32, 36, 0, 32, 32, 32);
  grad.addColorStop(0, 'rgba(255,255,255,1)');
  grad.addColorStop(0.3, 'rgba(255,255,255,0.6)');
  grad.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grad;
  g.fillRect(0, 0, 64, 64);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
