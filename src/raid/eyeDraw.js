// Draws the drunk's eye of the HUD (#322) into a 128 x 64 canvas, pixel by pixel, in the late-PS1 style:
// an eyeball lit like a sphere, a pale iris with fibres, veins, wet highlights, lids with a fold and a bag,
// grain, Bayer dither and 5 bits per colour. No image files. The sketch it grew from: tools/eye-preview.html.
// It only draws; src/raid/stealthEye.js decides what the eye shows. Colours: moodboard palette (rows marked #322).
import { EYE_HUD } from '../data/stealth.js';

const W = 128, H = 64, CX = 64, CY = 32, A = 54;
const BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];

function hash(x, y) { let n = Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263); n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967295; }
function noise(x, y) {
  const ix = Math.floor(x), iy = Math.floor(y), fx = x - ix, fy = y - iy, sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  const a = hash(ix, iy), b = hash(ix + 1, iy), c = hash(ix, iy + 1), d = hash(ix + 1, iy + 1);
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy;
}
const rgb = (s) => [parseInt(s.slice(1, 3), 16), parseInt(s.slice(3, 5), 16), parseInt(s.slice(5, 7), 16)];
const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
const mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];

const SCLERA = rgb('#dcc6b4'), SCLERA_RED = rgb('#b8786c'), IRIS_LIGHT = rgb('#93a6b2'), IRIS_DARK = rgb('#4c5a62'),
  IRIS_WARM = rgb('#8a7a5a'), PUPIL = rgb('#0b0c0a'), VEIN = rgb('#8a2a24'), VEIN_DARK = rgb('#6a1a18'),
  SKIN = rgb('#9a7262'), CREASE = rgb('#5e4034'), RIM = rgb('#a3433a'), WET = rgb('#e2bcac'), BAG = rgb('#4a3330'),
  SPARK_BIG = rgb('#f4efe6'), SPARK_SMALL = rgb('#cfc8c0');

// Veins grow from the corners towards the iris; made once, then more of them are shown as the eye reddens.
function makeVeins(seed, count) {
  let s = seed; const rnd = () => { s = (s * 16807) % 2147483647; return s / 2147483647; };
  const list = [];
  for (let k = 0; k < count; k++) {
    const side = k % 2 ? 1 : -1, cells = [];
    let x = CX + side * A * (0.55 + rnd() * 0.4), y = CY + (rnd() - 0.5) * 12, a = side > 0 ? Math.PI + (rnd() - 0.5) * 0.9 : (rnd() - 0.5) * 0.9, w = 1;
    const steps = 8 + rnd() * 26;
    for (let i = 0; i < steps; i++) {
      a += (rnd() - 0.5) * 0.7; x += Math.cos(a); y += Math.sin(a) * 0.8; w *= 0.96; cells.push([x | 0, y | 0, w]);
      if (rnd() < 0.08) { let bx = x, by = y, ba = a + (rnd() < 0.5 ? 1 : -1) * 0.9, bw = w * 0.7; for (let t = 0; t < 6 + rnd() * 8; t++) { ba += (rnd() - 0.5) * 0.6; bx += Math.cos(ba); by += Math.sin(ba) * 0.8; bw *= 0.93; cells.push([bx | 0, by | 0, bw]); } }
    }
    list.push(cells);
  }
  return list;
}
const VEINS = makeVeins(11, EYE_HUD.veinsMax);
const veinMask = new Float32Array(W * H); // reused every redraw (no garbage in the frame loop)
const images = new WeakMap();             // canvas -> its ImageData

export const EYE_W = W, EYE_H = H;

/**
 * state: open 0..1 (lid: 0 shut, 1 wide), redness 0..1, pulse 0..1 (veins throb), pupil px, rimFlash 0..1,
 * seen (above the guard's threshold: orange rim), blink 0..1, offX (px, sway / twitch / jitter).
 */
export function drawEye(canvas, st) {
  const { open: open0, redness, pulse, pupil: pupilR, rimFlash, seen, blink, offX } = st;
  const open = Math.max(0.04, open0 * (1 - blink));
  veinMask.fill(0);
  const shown = Math.round(EYE_HUD.veinsMin + (EYE_HUD.veinsMax - EYE_HUD.veinsMin) * redness);
  for (let k = 0; k < shown; k++) for (const [x, y, w] of VEINS[k]) { const i = y * W + x; if (x >= 0 && x < W && i >= 0 && i < W * H) veinMask[i] = Math.max(veinMask[i], w * (0.7 + 0.5 * pulse)); }

  const ctx = canvas.getContext('2d');
  let img = images.get(canvas);
  if (!img) { img = ctx.createImageData(W, H); images.set(canvas, img); }
  const px = img.data, icx = CX, icy = CY - 1, irisR = 14;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const dx = x - CX, u = dx / A, s = Math.max(0, 1 - u * u);
    const top = CY + 1 - open * 22 * Math.pow(s, 0.7) + 2 * u, bottom = CY + (5 + 8 * open) * Math.pow(s, 0.8) + 1 + 1.5 * u;
    let c;
    if (s > 0 && y > top && y < bottom) {
      // The eyeball is a sphere lit from above; the upper lid throws a shadow on it.
      const nx = dx / 34, ny = (y - CY - 2) / 34, nz = Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny));
      let shade = 0.42 + 0.62 * Math.max(0, -0.3 * nx - 0.5 * ny + 0.8 * nz);
      if (y - top < 6) shade *= 0.45 + 0.09 * (y - top);
      const r = Math.hypot(dx, y - icy);
      if (r < irisR) {
        const ang = Math.atan2(y - icy, dx);
        if (r < pupilR) c = PUPIL;
        else {
          c = mix(IRIS_DARK, IRIS_LIGHT, (0.5 + 0.5 * Math.sin(ang * 34 + noise(ang * 9 + 20, r * 0.5) * 7)) * 0.8);
          if (r < pupilR + 3) c = mix(c, IRIS_WARM, 0.45);
          if (r > irisR - 2.5) c = mul(c, 0.6);
        }
        c = mul(c, 0.7 + 0.4 * shade);
        if (Math.hypot(x - (icx - 5), y - (icy - 5)) < 2.3) c = SPARK_BIG;                 // wet highlight
        else if (Math.hypot(x - (icx + 6), y - (icy + 4)) < 1.1) c = SPARK_SMALL;
      } else {
        c = mix(SCLERA, SCLERA_RED, Math.min(1, Math.pow(Math.abs(u), 1.4) * (0.45 + 0.55 * redness) + noise(x * 0.15, y * 0.3) * 0.2));
        c = mul(c, shade);
        const v = veinMask[y * W + x]; if (v > 0.05) c = mix(c, v > 0.6 ? VEIN_DARK : VEIN, Math.min(1, v * 1.2));
      }
      if (bottom - y < 1.2) c = mix(c, WET, 0.6);
    } else {
      c = mul(SKIN, (0.75 + 0.35 * noise(x * 0.6, y * 0.6)) * (hash(x, y) > 0.93 ? 0.85 : 1));    // skin with pores
      if (y <= top) {
        const crease = top - (7 + 4 * open) * Math.pow(s, 0.6);
        if (Math.abs(y - crease) < 1.1) c = mix(c, CREASE, 0.7);
        if (y > crease) c = mul(c, 0.82);
        if (top - y < 1.8) c = mix(c, RIM, 0.75 + 0.25 * rimFlash);
      } else {
        if (y - bottom < 1.8) c = mix(c, RIM, 0.7 + 0.3 * rimFlash);
        const bag = (y - bottom - 6) / 6; if (Math.abs(bag) < 1) c = mix(c, BAG, 0.55 * (1 - bag * bag));
      }
      c = mul(c, 0.92 - 0.25 * Math.abs(u));
    }
    const ring = (dx / 62) ** 2 + ((y - CY) / 31) ** 2, fade = Math.max(0, Math.min(1, (ring - 0.55) / 0.45));
    c = mul(c, 1 - fade);                                                                 // fades into black around
    const grain = (hash(x + 7, y * 3) - 0.5) * 14 + (BAYER[y & 3][x & 3] - 7.5) * 1.3, i = (y * W + x) * 4;
    for (let k = 0; k < 3; k++) px[i + k] = (Math.max(0, Math.min(255, c[k] + grain)) >> 3) << 3;   // 5 bits per colour, PS1 style
    px[i + 3] = 255;
  }
  ctx.fillStyle = '#0b0c0a'; ctx.fillRect(0, 0, W, H); ctx.putImageData(img, offX, 0);
  if (seen) { ctx.strokeStyle = '#ff8a3c'; ctx.strokeRect(0.5, 0.5, W - 1, H - 1); }        // fire orange: they would notice you
}
