// Textures for the depot's bigger set pieces, painted in code on small canvases:
// soot-blackened red brick with rain streaks, rusty corrugated roofing, oxide-red
// wagon planks with old graffiti, and rust-eaten truck paint. No image files.
//
// Everything is drawn at a few pixels per brick and magnified with hard pixels, to sit
// with the PS1 look of the rest of the game (docs/MOODBOARD.md, "Light and weather").
import * as THREE from 'three';
import { sharpenTexture } from '../ui/decor/textures.js';

// A tiny deterministic random, so every player gets the same graffiti and grime.
export function rng(seed) {
  let s = seed >>> 0 || 1;
  return () => {
    s ^= s << 13; s >>>= 0;
    s ^= s >> 17;
    s ^= s << 5; s >>>= 0;
    return s / 4294967296;
  };
}

function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  return [c, c.getContext('2d')];
}

export function toTexture(c, { repeat = false } = {}) {
  const t = new THREE.CanvasTexture(c);
  t.magFilter = THREE.NearestFilter;      // hard pixels up close, mipmaps far away
  t.colorSpace = THREE.SRGBColorSpace;
  if (repeat) t.wrapS = t.wrapT = THREE.RepeatWrapping;
  return sharpenTexture(t);
}

// ---- grime: shared by brick, wagons and the truck ---------------------------

/** Dark streaks running down from a line (rain off a cornice, a sill, a roof edge). */
export function streaks(g, r, x0, x1, y, { count = 20, len = [20, 80], color = '20,18,14', alpha = [0.1, 0.35], width = [1, 4] } = {}) {
  for (let i = 0; i < count; i++) {
    const x = x0 + r() * (x1 - x0);
    const l = len[0] + r() * (len[1] - len[0]);
    const w = width[0] + r() * (width[1] - width[0]);
    const grad = g.createLinearGradient(0, y, 0, y + l);
    const a = alpha[0] + r() * (alpha[1] - alpha[0]);
    grad.addColorStop(0, `rgba(${color},${a})`);
    grad.addColorStop(1, `rgba(${color},0)`);
    g.fillStyle = grad;
    g.fillRect(Math.round(x), y, Math.max(1, Math.round(w)), l);
  }
}

/** A soft dark cloud of soot (smoke from a fire long ago, or a stove pipe), rising upwards. */
export function soot(g, x, y, w, h, alpha = 0.55) {
  const grad = g.createRadialGradient(x, y, 2, x, y - h * 0.4, Math.max(w, h));
  grad.addColorStop(0, `rgba(12,11,9,${alpha})`);
  grad.addColorStop(0.5, `rgba(12,11,9,${alpha * 0.45})`);
  grad.addColorStop(1, 'rgba(12,11,9,0)');
  g.fillStyle = grad;
  g.fillRect(x - w * 1.2, y - h * 1.4, w * 2.4, h * 1.8);
}

/** Blotches of rust: dark brown core, orange-brown rim. */
export function rust(g, r, x0, y0, x1, y1, count = 12, size = [4, 18]) {
  for (let i = 0; i < count; i++) {
    const x = x0 + r() * (x1 - x0), y = y0 + r() * (y1 - y0);
    const s = size[0] + r() * (size[1] - size[0]);
    g.fillStyle = 'rgba(138,74,53,0.55)';
    g.beginPath(); g.ellipse(x, y, s, s * (0.5 + r() * 0.6), r() * 3, 0, Math.PI * 2); g.fill();
    g.fillStyle = 'rgba(90,58,38,0.85)';
    g.beginPath(); g.ellipse(x, y, s * 0.6, s * 0.4, r() * 3, 0, Math.PI * 2); g.fill();
  }
}

// ---- brick ------------------------------------------------------------------

const BRICKS = ['#8a4a35', '#7d4230', '#94543c', '#743c2b', '#86452f'];

/** Fill a rectangle with red brick courses (stretcher bond). s = pixels per metre. */
export function brickFill(g, r, x, y, w, h, s, { mortar = '#6f6356', shades = BRICKS } = {}) {
  g.fillStyle = mortar;
  g.fillRect(x, y, w, h);
  const bh = Math.max(3, Math.round(0.085 * s)), bw = Math.round(0.27 * s);
  for (let row = 0, yy = y; yy < y + h; row++, yy += bh) {
    const off = row % 2 ? -bw / 2 : 0;
    for (let xx = x + off; xx < x + w; xx += bw) {
      g.fillStyle = shades[Math.floor(r() * shades.length)];
      g.fillRect(Math.round(xx) + 1, yy + 1, bw - 1, bh - 1);
    }
  }
}

/** A small tiling red-brick texture for pilasters, the platform face and the chimney. */
export function plainBrickTexture(seed = 7) {
  const [c, g] = canvas(64, 64);
  brickFill(g, rng(seed), 0, 0, 64, 64, 64);
  return toTexture(c, { repeat: true });
}

/**
 * A whole warehouse wall: brick, a stone plinth, segment-arched windows (painted as dark
 * openings, the 3D frames go in front), a gate opening, soot above some windows, rain
 * streaks from the cornice and the sills, damp and moss along the bottom, a ghost sign.
 * W, H in metres. openings: [{x, y, w, h, arch, dark}] in metres from the bottom-left.
 * gable: peak height above H for a gable end (the canvas then covers H + gable).
 */
export function warehouseWallTexture({ W, H, gable = 0, openings = [], seed = 1, sign = null, date = null }) {
  const s = 40;
  const HT = H + gable;
  const [c, g] = canvas(Math.round(W * s), Math.round(HT * s));
  const r = rng(seed);
  const Y = (m) => Math.round((HT - m) * s);   // metres from the bottom -> canvas y
  brickFill(g, r, 0, 0, c.width, c.height, s);

  // Belt courses: a darker row of bricks every so often, the way they were laid in 1890s.
  g.fillStyle = 'rgba(60,30,20,0.55)';
  for (const m of [H - 0.35, H - 0.55, 1.05]) g.fillRect(0, Y(m), c.width, Math.round(0.09 * s));

  for (const o of openings) {
    const x = Math.round(o.x * s), w = Math.round(o.w * s);
    const top = Y(o.y + o.h), bot = Y(o.y);
    // the arch: a ring of brick on end, a shade darker
    const rise = o.arch ? Math.round(o.w * 0.18 * s) : 0;
    g.fillStyle = '#5f3224';
    g.beginPath();
    g.ellipse(x + w / 2, top + rise, w / 2 + 6, rise + 7, 0, Math.PI, 0);
    g.lineTo(x + w + 6, top + rise + 2); g.lineTo(x - 6, top + rise + 2);
    g.fill();
    // the opening itself (painted dark; cut right out at the end if it's a real hole)
    g.fillStyle = o.dark ?? '#100f0c';
    openingPath(g, o, x, w, top, bot, rise);
    g.fill();
    // a stone sill and the dirt washed down from it
    if (o.y > 0.3) {
      g.fillStyle = '#5f5d56';
      g.fillRect(x - 4, bot, w + 8, 4);
      streaks(g, r, x - 4, x + w + 4, bot + 4, { count: 6, len: [15, 60], alpha: [0.15, 0.4] });
      streaks(g, r, x, x + w, bot + 4, { count: 2, len: [10, 40], color: '200,196,180', alpha: [0.08, 0.18] });
    }
    // soot from an old fire licking up out of some of the windows
    if (o.soot) soot(g, x + w / 2, top + rise, w * 0.9, o.h * s * 0.9, 0.6);
  }

  // Soot and grime: darker towards the top, streaks from the cornice.
  const top = g.createLinearGradient(0, 0, 0, Y(H - 1.6));
  top.addColorStop(0, 'rgba(15,13,10,0.55)');
  top.addColorStop(1, 'rgba(15,13,10,0)');
  g.fillStyle = top;
  g.fillRect(0, 0, c.width, Y(H - 1.6));
  streaks(g, r, 0, c.width, Y(H) , { count: Math.round(W * 3), len: [20, 150], alpha: [0.08, 0.35], width: [1, 5] });
  streaks(g, r, 0, c.width, Y(H), { count: Math.round(W), len: [30, 120], color: '40,52,30', alpha: [0.08, 0.2] }); // green-black algae

  // Ghost sign painted long ago, and a date in lighter brick on the gable.
  if (sign) {
    g.font = `bold ${Math.round(0.55 * s)}px monospace`;
    g.textAlign = 'center';
    g.fillStyle = 'rgba(205,195,170,0.22)';
    g.fillText(sign, c.width / 2, Y(H - 0.95));
  }
  if (date) {
    g.font = `bold ${Math.round(0.6 * s)}px monospace`;
    g.textAlign = 'center';
    g.fillStyle = 'rgba(180,120,90,0.65)';
    g.fillText(date, c.width / 2, Y(H + gable * 0.18));
  }

  // Plinth of rough grey stone, and damp creeping up from the ground with a bit of moss.
  g.fillStyle = '#5f5d56';
  g.fillRect(0, Y(0.7), c.width, Math.round(0.7 * s));
  for (let i = 0; i < W * 4; i++) {
    g.fillStyle = r() < 0.5 ? '#55534c' : '#6a675e';
    g.fillRect(Math.round(r() * c.width), Y(0.7) + Math.round(r() * 0.6 * s), Math.round(0.4 * s), Math.round(0.2 * s));
  }
  const damp = g.createLinearGradient(0, Y(1.6), 0, c.height);
  damp.addColorStop(0, 'rgba(20,24,16,0)');
  damp.addColorStop(1, 'rgba(20,24,16,0.6)');
  g.fillStyle = damp;
  g.fillRect(0, Y(1.6), c.width, c.height - Y(1.6));
  for (let i = 0; i < W * 2; i++) {
    g.fillStyle = 'rgba(74,90,58,0.35)';
    g.beginPath(); g.ellipse(r() * c.width, c.height - r() * 0.5 * s, 4 + r() * 10, 2 + r() * 5, 0, 0, Math.PI * 2); g.fill();
  }
  // Real holes (o.cut): transparent, so light and eyes pass through only where the wall is open.
  g.globalCompositeOperation = 'destination-out';
  g.fillStyle = '#000';
  for (const o of openings) {
    if (!o.cut) continue;
    const x = Math.round(o.x * s), w = Math.round(o.w * s);
    openingPath(g, o, x, w, Y(o.y + o.h), Y(o.y), o.arch ? Math.round(o.w * 0.18 * s) : 0);
    g.fill();
  }
  g.globalCompositeOperation = 'source-over';
  return toTexture(c);
}

/**
 * The inside of a warehouse wall: the same brick, once whitewashed, the lime now flaking
 * off in big patches, soot rising from where people lit fires, damp along the floor and
 * the odd scratched word. Openings are cut right through (same {x, y, w, h, arch} as
 * outside, already mirrored by the caller). gable: rise of a gable end over H.
 */
export function interiorWallTexture({ W, H, gable = 0, openings = [], seed = 1 }) {
  const s = 32;
  const HT = H + gable;
  const [c, g] = canvas(Math.round(W * s), Math.round(HT * s));
  const r = rng(seed);
  const Y = (m) => Math.round((HT - m) * s);
  brickFill(g, r, 0, 0, c.width, c.height, s, { shades: ['#743c2b', '#6e3a2a', '#7d4230'] });
  // flaking whitewash: big blotches of grey-white over the brick
  for (let i = 0; i < W * 5; i++) {
    const x = r() * c.width, y = r() * c.height, rw = 10 + r() * 50, rh = 8 + r() * 40;
    g.fillStyle = `rgba(${r() < 0.6 ? '168,164,151' : '143,141,132'},${0.45 + r() * 0.4})`;
    g.beginPath(); g.ellipse(x, y, rw, rh, r() * 3, 0, Math.PI * 2); g.fill();
  }
  // soot climbing from the floor where fires were lit, and grime from the roof leaks
  for (let i = 0; i < Math.max(1, Math.round(W / 8)); i++) soot(g, r() * c.width, c.height, 60 + r() * 80, c.height * (0.5 + r() * 0.4), 0.7);
  streaks(g, r, 0, c.width, 0, { count: Math.round(W * 2), len: [30, 160], alpha: [0.1, 0.35], width: [1, 6] });
  const damp = g.createLinearGradient(0, Y(1.4), 0, c.height);
  damp.addColorStop(0, 'rgba(20,24,16,0)');
  damp.addColorStop(1, 'rgba(20,24,16,0.7)');
  g.fillStyle = damp;
  g.fillRect(0, Y(1.4), c.width, c.height - Y(1.4));
  // a few words scratched or sprayed long ago, faded
  g.font = `bold ${Math.round(0.35 * s)}px monospace`;
  g.fillStyle = 'rgba(30,29,27,0.55)';
  for (const word of ['ЦОЙ ЖИВ', 'ДМБ-89', 'TU BYŁEM']) if (r() < 0.6) g.fillText(word, r() * (c.width - 4 * s), Y(1.2 + r() * 1.2));
  g.globalCompositeOperation = 'destination-out';
  g.fillStyle = '#000';
  for (const o of openings) {
    const x = Math.round(o.x * s), w = Math.round(o.w * s);
    openingPath(g, o, x, w, Y(o.y + o.h), Y(o.y), o.arch ? Math.round(o.w * 0.18 * s) : 0);
    g.fill();
  }
  g.globalCompositeOperation = 'source-over';
  return toTexture(c);
}

function openingPath(g, o, x, w, top, bot, rise) {
  g.beginPath();
  g.moveTo(x, bot);
  g.lineTo(x, top + rise);
  if (o.arch) g.ellipse(x + w / 2, top + rise, w / 2, rise, 0, Math.PI, 0);
  else g.lineTo(x + w, top);
  g.lineTo(x + w, bot);
  g.closePath();
}

/** Rusty corrugated iron: ridges, rust bleeding from the nails, a few dark holes. */
export function roofTexture(seed = 3, { holes = 0, cut = false } = {}) {
  const [c, g] = canvas(128, 128);
  const r = rng(seed);
  g.fillStyle = '#5a3a26';
  g.fillRect(0, 0, 128, 128);
  for (let x = 0; x < 128; x += 4) {
    g.fillStyle = 'rgba(30,20,14,0.5)';
    g.fillRect(x, 0, 1, 128);
    g.fillStyle = 'rgba(150,90,60,0.25)';
    g.fillRect(x + 2, 0, 1, 128);
  }
  rust(g, r, 0, 0, 128, 128, 14, [3, 14]);
  for (let i = 0; i < 4; i++) { g.fillStyle = 'rgba(20,16,12,0.5)'; g.fillRect(0, 30 * i + Math.round(r() * 6), 128, 2); }
  // rusted-through holes: see-through (and moonlight-through) when cut, else just dark
  if (cut) { g.globalCompositeOperation = 'destination-out'; g.fillStyle = '#000'; }
  for (let i = 0; i < holes; i++) {
    if (!cut) g.fillStyle = '#0d0c0a';
    const hx = Math.round(r() * 100), hy = Math.round(r() * 100), hw = 10 + Math.round(r() * 18), hh = 6 + Math.round(r() * 10);
    g.beginPath(); g.moveTo(hx, hy + 2); g.lineTo(hx + hw * 0.6, hy); g.lineTo(hx + hw, hy + hh * 0.4);
    g.lineTo(hx + hw * 0.8, hy + hh); g.lineTo(hx + 3, hy + hh * 0.8); g.closePath(); g.fill();
  }
  g.globalCompositeOperation = 'source-over';
  return toTexture(c, { repeat: true });
}

// ---- wagons: oxide red planking, stencils, graffiti ------------------------

// Faded paint only: these have been in the rain for years (moodboard: no bright colours).
const SPRAY = ['#a0646a', '#6a8aa0', '#b39a4a', '#e8dfc8', '#7a9a6a', '#9a7aa0'];
const WORDS = ['ZŁOM', 'ДЕПО', 'KOLEKTYW', 'NOC', 'PSY', 'R3ST', 'ТУПИК', 'BRAK', 'SZARIK', 'КАЙФ', 'ЖЕСТЬ'];

function graffitiPiece(g, r, x, y, size, word) {
  g.save();
  g.font = `900 ${size}px Impact, "Arial Black", sans-serif`;
  g.textBaseline = 'alphabetic';
  g.lineJoin = 'round';
  const fill = SPRAY[Math.floor(r() * SPRAY.length)];
  let shadow = SPRAY[Math.floor(r() * SPRAY.length)];
  if (shadow === fill) shadow = '#26221b';
  g.translate(x, y);
  g.rotate((r() - 0.5) * 0.12);
  // 3D block shadow, a fat outline, the fill, a lighter highlight on top
  for (let i = 6; i > 0; i--) { g.fillStyle = shadow; g.fillText(word, i * 1.2, i * 1.2); }
  g.lineWidth = Math.max(4, size * 0.12);
  g.strokeStyle = '#1e1d1b';
  g.strokeText(word, 0, 0);
  g.fillStyle = fill;
  g.fillText(word, 0, 0);
  g.fillStyle = 'rgba(232,223,200,0.35)';
  g.fillRect(0, -size * 0.62, g.measureText(word).width, size * 0.08);
  // drips
  const w = g.measureText(word).width;
  g.fillStyle = fill;
  for (let i = 0; i < 5; i++) g.fillRect(r() * w, -2, 2, 6 + r() * size * 0.5);
  g.restore();
}

function tag(g, r, x, y) {
  g.save();
  g.strokeStyle = r() < 0.5 ? 'rgba(30,29,27,0.8)' : 'rgba(232,223,200,0.6)';
  g.lineWidth = 2;
  g.beginPath();
  g.moveTo(x, y);
  for (let i = 0; i < 6; i++) g.quadraticCurveTo(x + r() * 30, y - 20 + r() * 30, x + 8 + i * 9, y - r() * 15);
  g.stroke();
  g.restore();
}

/**
 * One side of a box wagon: vertical steel ribs over oxide-red planks, the sliding door,
 * stencilled numbers, one or two graffiti pieces, tags, and rust over everything so the
 * paint looks years old. L, H in metres.
 */
export function wagonSideTexture(L, H, seed) {
  const s = 32;
  const [c, g] = canvas(Math.round(L * s), Math.round(H * s));
  const r = rng(seed);
  g.fillStyle = '#6e3b2c';
  g.fillRect(0, 0, c.width, c.height);
  for (let y = 0; y < c.height; y += 5) { g.fillStyle = 'rgba(30,15,10,0.35)'; g.fillRect(0, y, c.width, 1); }
  for (let x = 0; x < c.width; x += Math.round(0.85 * s)) { g.fillStyle = '#5c3124'; g.fillRect(x, 0, 4, c.height); }
  // the sliding door
  const dw = 2.0 * s, dx = c.width / 2 - dw / 2;
  g.fillStyle = '#653627';
  g.fillRect(dx, 4, dw, c.height - 8);
  g.strokeStyle = '#3e2219'; g.lineWidth = 3; g.strokeRect(dx, 4, dw, c.height - 8);
  g.beginPath(); g.moveTo(dx, 4); g.lineTo(dx + dw, c.height - 4); g.moveTo(dx + dw, 4); g.lineTo(dx, c.height - 4); g.stroke();
  // stencils: invented numbers and a load mark, faded white
  g.fillStyle = 'rgba(220,212,190,0.55)';
  g.font = `bold ${Math.round(0.28 * s)}px monospace`;
  g.fillText(`${20 + Math.floor(r() * 70)}${Math.floor(r() * 900 + 100)}${Math.floor(r() * 90 + 10)}`, 0.4 * s, 0.6 * s);
  g.fillText(`${(50 + r() * 20).toFixed(0)} т`, 0.4 * s, 1.0 * s);
  g.fillText('▲ 120', c.width - 1.6 * s, 0.6 * s);

  // graffiti: a big piece, sometimes a second, and a scatter of tags
  const pieces = 1 + (r() < 0.6 ? 1 : 0);
  for (let i = 0; i < pieces; i++) {
    const word = WORDS[Math.floor(r() * WORDS.length)];
    const size = Math.round((0.9 + r() * 0.5) * s);
    const px = i === 0 ? 0.3 * s + r() * 0.5 * s : c.width / 2 + 1.3 * s + r() * s;
    graffitiPiece(g, r, px, c.height - (0.5 + r() * 0.5) * s, size, word);
  }
  for (let i = 0; i < 5; i++) tag(g, r, r() * c.width * 0.9, c.height * (0.3 + r() * 0.6));

  // years of weather on top of the paint and the graffiti
  rust(g, r, 0, 0, c.width, c.height, Math.round(L * 1.5), [3, 12]);
  streaks(g, r, 0, c.width, 0, { count: Math.round(L * 4), len: [10, c.height * 0.8], alpha: [0.08, 0.3] });
  g.fillStyle = 'rgba(40,30,20,0.25)';
  g.fillRect(0, 0, c.width, c.height);
  return toTexture(c);
}

/** Painted steel gone rusty: a base colour with rust bloom along the bottom and the seams. */
export function rustyPaintTexture(base, seed, { amount = 1, w = 128, h = 128 } = {}) {
  const [c, g] = canvas(w, h);
  const r = rng(seed);
  g.fillStyle = base;
  g.fillRect(0, 0, w, h);
  for (let i = 0; i < 40; i++) {   // chalky faded paint
    g.fillStyle = `rgba(232,223,200,${0.04 + r() * 0.06})`;
    g.fillRect(r() * w, r() * h, 6 + r() * 20, 3 + r() * 10);
  }
  rust(g, r, 0, h * 0.4, w, h, Math.round(14 * amount), [3, 14]);
  rust(g, r, 0, 0, w, h, Math.round(6 * amount), [2, 8]);
  streaks(g, r, 0, w, 0, { count: 16, len: [10, h], color: '90,58,38', alpha: [0.1, 0.35] });
  const bottom = g.createLinearGradient(0, h * 0.7, 0, h);
  bottom.addColorStop(0, 'rgba(90,58,38,0)');
  bottom.addColorStop(1, `rgba(90,58,38,${0.5 * amount})`);
  g.fillStyle = bottom;
  g.fillRect(0, h * 0.7, w, h * 0.3);
  return toTexture(c);
}
