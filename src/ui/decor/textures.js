// Procedural canvas textures for wall decoration (no image files): constructivist-style posters
// with invented slogans, Cyrillic stencil signs, a wall calendar, a faded mural. All abstract
// shapes (gears, rays, a factory, an elevator tower): no real emblems, leaders or flags.
import * as THREE from 'three';
import { seededRandom } from '../../testRoom/textures.js';
import { dateOf } from '../../world/calendar.js';
import { RETRO } from '../../data/retro.js';
import { SLOGANS, POSTER_PALETTES, POSTER_MOTIFS } from '../../data/decor.js';

const FONT = '"Arial Black", Impact, "DejaVu Sans", sans-serif';
const cache = new Map();
const cached = (key, make) => { if (!cache.has(key)) cache.set(key, make()); return cache.get(key); };

function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  return [c, c.getContext('2d')];
}
// Text stays readable at a slant and far away: mipmaps + anisotropic filtering. The GPU limit is
// set once by createRetroPass (src/ui/retroPass.js); before that we ask for the cap, and three.js
// clamps it to what the GPU supports anyway.
let maxAniso = RETRO.maxAnisotropy;
export function setMaxAnisotropy(n) { maxAniso = Math.max(1, Math.min(RETRO.maxAnisotropy, n)); }
export function sharpenTexture(t) {
  t.generateMipmaps = true;
  t.minFilter = THREE.LinearMipmapLinearFilter;
  t.anisotropy = maxAniso;
  return t;
}
function toTexture(c) {
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return sharpenTexture(t);
}
// Bold text shrunk until it fits maxW; centred on (x, y).
function fitText(g, text, x, y, maxW, size, weight = 'bold') {
  g.font = `${weight} ${size}px ${FONT}`;
  const w = g.measureText(text).width;
  if (w > maxW) g.font = `${weight} ${Math.floor(size * maxW / w)}px ${FONT}`;
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(text, x, y);
}
// Dirt, speckle and creases on top of anything painted.
function wear(g, w, h, rand, amount = 1) {
  for (let i = 0; i < 14 * amount; i++) {
    const x = rand() * w, y = rand() * h, r = 12 + rand() * 50;
    const grad = g.createRadialGradient(x, y, 0, x, y, r);
    grad.addColorStop(0, `rgba(43,38,28,${0.1 + rand() * 0.18})`);
    grad.addColorStop(1, 'rgba(43,38,28,0)');
    g.fillStyle = grad; g.fillRect(x - r, y - r, r * 2, r * 2);
  }
  for (let i = 0; i < 500 * amount; i++) {
    g.fillStyle = rand() < 0.5 ? 'rgba(20,16,10,0.25)' : 'rgba(232,223,200,0.2)';
    g.fillRect(rand() * w, rand() * h, 1 + rand() * 2, 1 + rand() * 2);
  }
  g.fillStyle = 'rgba(20,16,10,0.22)'; g.fillRect(0, h * (0.45 + rand() * 0.1), w, 2); // folded in half once
  g.fillStyle = 'rgba(232,223,200,0.15)'; g.fillRect(0, h * 0.5 + 2, w, 1);
}
// Cuts torn edges (transparent) along the bottom and one corner.
function tear(g, w, h, rand) {
  g.globalCompositeOperation = 'destination-out';
  g.beginPath(); g.moveTo(0, h);
  for (let x = 0; x <= w; x += 8 + rand() * 14) g.lineTo(x, h - rand() * 16);
  g.lineTo(w, h); g.closePath(); g.fill();
  const c = Math.floor(rand() * 4), s = 30 + rand() * 40, ex = c % 2 ? w : 0, ey = c < 2 ? 0 : h;
  g.beginPath(); g.moveTo(ex, ey); g.lineTo(ex + (c % 2 ? -s : s), ey); g.lineTo(ex + (c % 2 ? -s * 0.4 : s * 0.4), ey + (c < 2 ? s * 0.7 : -s * 0.7)); g.lineTo(ex, ey + (c < 2 ? s : -s)); g.closePath(); g.fill();
  g.globalCompositeOperation = 'source-over';
}

function gear(g, x, y, r, teeth) {
  g.beginPath();
  for (let i = 0; i < teeth * 2; i++) {
    const a = (i / (teeth * 2)) * Math.PI * 2, rr = i % 2 ? r * 0.82 : r;
    g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr);
    g.lineTo(x + Math.cos(a + Math.PI / teeth * 0.5) * rr, y + Math.sin(a + Math.PI / teeth * 0.5) * rr);
  }
  g.closePath(); g.fill();
}

const MOTIFS = {
  rays(g, w, h, P) { // a sun with rays rising behind the headline
    g.fillStyle = P.main;
    for (let i = 0; i < 9; i++) {
      const a0 = Math.PI + (i / 9) * Math.PI, a1 = a0 + Math.PI / 18;
      g.beginPath(); g.moveTo(w / 2, h * 0.62);
      g.lineTo(w / 2 + Math.cos(a0) * w * 1.3, h * 0.62 + Math.sin(a0) * w * 1.3);
      g.lineTo(w / 2 + Math.cos(a1) * w * 1.3, h * 0.62 + Math.sin(a1) * w * 1.3);
      g.fill();
    }
    g.beginPath(); g.arc(w / 2, h * 0.62, w * 0.2, 0, Math.PI * 2); g.fillStyle = P.ink; g.fill();
  },
  gear(g, w, h, P) {
    g.fillStyle = P.main; gear(g, w * 0.5, h * 0.36, w * 0.36, 12);
    g.fillStyle = P.bg; g.beginPath(); g.arc(w * 0.5, h * 0.36, w * 0.16, 0, Math.PI * 2); g.fill();
    g.fillStyle = P.ink; g.fillRect(w * 0.47, h * 0.1, w * 0.06, h * 0.52); // an axle through it
  },
  factory(g, w, h, P) { // a stylised factory: a long hall, a saw-tooth roof, three tall chimneys
    g.fillStyle = P.ink; g.fillRect(w * 0.08, h * 0.42, w * 0.84, h * 0.2);
    for (let i = 0; i < 5; i++) { g.beginPath(); g.moveTo(w * (0.08 + i * 0.168), h * 0.42); g.lineTo(w * (0.08 + i * 0.168), h * 0.34); g.lineTo(w * (0.08 + (i + 1) * 0.168), h * 0.42); g.fill(); }
    for (const x of [0.2, 0.5, 0.78]) { g.fillStyle = P.ink; g.fillRect(w * x, h * 0.12, w * 0.07, h * 0.3); g.fillStyle = P.main; g.fillRect(w * x, h * 0.12, w * 0.07, h * 0.03); }
    g.fillStyle = P.main; g.beginPath(); g.arc(w * 0.78, h * 0.08, w * 0.09, 0, Math.PI * 2); g.fill(); // smoke, or a sun
  },
  rocket(g, w, h, P) { // an elevator tower with a tether and a capsule going up: pure irony
    g.fillStyle = P.main; g.beginPath(); g.moveTo(w * 0.3, h * 0.62); g.lineTo(w * 0.5, h * 0.06); g.lineTo(w * 0.7, h * 0.62); g.fill();
    g.strokeStyle = P.bg; g.lineWidth = 3;
    for (let y = 0.15; y < 0.6; y += 0.06) { g.beginPath(); g.moveTo(w * (0.5 - (y - 0.06) * 0.36), h * y); g.lineTo(w * (0.5 + (y - 0.06) * 0.36), h * y); g.stroke(); }
    g.fillStyle = P.ink; g.beginPath(); g.ellipse(w * 0.5, h * 0.09, w * 0.05, h * 0.045, 0, 0, Math.PI * 2); g.fill();
  },
};

// A poster: { texture, aspect (height / width) }. variant picks palette, motif and slogan.
export function posterTexture(variant) {
  return cached('poster' + variant, () => {
    const W = 256, H = 352, rand = seededRandom(900 + variant * 31);
    const P = POSTER_PALETTES[variant % POSTER_PALETTES.length];
    const motif = POSTER_MOTIFS[Math.floor(variant / POSTER_PALETTES.length + variant) % POSTER_MOTIFS.length];
    const [slogan, small] = SLOGANS[variant % SLOGANS.length];
    const [c, g] = canvas(W, H);
    g.fillStyle = P.bg; g.fillRect(0, 0, W, H);
    MOTIFS[motif](g, W, H, P);
    // A slanted band across the lower third carries the headline.
    g.save(); g.translate(0, H * 0.7); g.rotate(-0.08);
    g.fillStyle = P.ink; g.fillRect(-20, 0, W + 40, H * 0.26);
    g.fillStyle = P.main; g.fillRect(-20, -6, W + 40, 6);
    g.fillStyle = P.text;
    const words = slogan.split(' '), half = Math.ceil(words.length / 2);
    const lines = words.length > 2 ? [words.slice(0, half).join(' '), words.slice(half).join(' ')] : [slogan];
    lines.forEach((t, i) => fitText(g, t, W / 2, H * (lines.length > 1 ? 0.05 + i * 0.09 : 0.09), W - 36, 34));
    g.fillStyle = P.main; g.font = `bold 12px ${FONT}`; g.textAlign = 'center';
    g.fillText(small, W / 2, H * 0.23);
    g.restore();
    wear(g, W, H, rand);
    tear(g, W, H, rand);
    return { texture: toTexture(c), aspect: H / W };
  });
}

// A stencil sign: { texture, aspect }. def comes from SIGNS in src/data/decor.js.
export function signTexture(def) {
  return cached('sign' + def.text, () => {
    const W = 320, H = 110, rand = seededRandom(def.text.length * 77 + def.text.charCodeAt(0));
    const [c, g] = canvas(W, H);
    if (def.kind === 'plate') {
      g.fillStyle = def.plate; g.fillRect(0, 0, W, H);
      g.strokeStyle = def.ink; g.lineWidth = 5; g.strokeRect(8, 8, W - 16, H - 16);
      if (def.hatch) { // diagonal warning hatch along top and bottom
        g.fillStyle = def.ink;
        for (let x = -10; x < W; x += 22) for (const y of [11, H - 21]) { g.beginPath(); g.moveTo(x, y + 10); g.lineTo(x + 8, y); g.lineTo(x + 16, y); g.lineTo(x + 8, y + 10); g.fill(); }
      }
    }
    g.fillStyle = def.ink;
    fitText(g, def.text, W / 2, H / 2 + 2, W - 50, 62);
    // Stencil bridges: thin gaps across the letters.
    g.globalCompositeOperation = 'destination-out';
    if (def.kind === 'paint') for (let x = 14; x < W; x += 26) g.fillRect(x + rand() * 6, 0, 3, H);
    for (let i = 0; i < 90; i++) g.fillRect(rand() * W, rand() * H, 1 + rand() * 4, 1 + rand() * 3); // flaked paint
    g.globalCompositeOperation = 'source-over';
    if (def.kind === 'plate') {
      for (const [x, y] of [[16, 16], [W - 16, 16], [16, H - 16], [W - 16, H - 16]]) { // rusty screws and streaks
        g.fillStyle = '#5a3a26'; g.beginPath(); g.arc(x, y, 4, 0, Math.PI * 2); g.fill();
        const grad = g.createLinearGradient(0, y, 0, y + 50);
        grad.addColorStop(0, 'rgba(90,58,38,0.55)'); grad.addColorStop(1, 'rgba(90,58,38,0)');
        g.fillStyle = grad; g.fillRect(x - 2, y, 4, 50);
      }
      wear(g, W, H, rand, 0.6);
    }
    return { texture: toTexture(c), aspect: H / W };
  });
}

// A small rusty enamel door number.
export function doorNumberTexture(n) {
  return cached('num' + n, () => {
    const [c, g] = canvas(96, 64), rand = seededRandom(n * 13 + 5);
    g.fillStyle = '#5a3a26'; g.fillRect(0, 0, 96, 64);
    g.fillStyle = '#8a4a35'; g.fillRect(4, 4, 88, 56);
    g.fillStyle = '#cdb98a'; fitText(g, String(n), 48, 33, 70, 42);
    wear(g, 96, 64, rand, 0.4);
    return { texture: toTexture(c), aspect: 64 / 96 };
  });
}

// A Soviet tear-off wall calendar showing one date: month and year on a brick-red band, a huge day
// number, the weekday under it (Sundays in red). date = { day, month (1-12), year, weekday (0 = Sunday) }
// from src/world/calendar.js dateOf(); without one it shows the game's first day.
const CAL_MONTHS = ['ЯНВАРЬ', 'ФЕВРАЛЬ', 'МАРТ', 'АПРЕЛЬ', 'МАЙ', 'ИЮНЬ', 'ИЮЛЬ', 'АВГУСТ', 'СЕНТЯБРЬ', 'ОКТЯБРЬ', 'НОЯБРЬ', 'ДЕКАБРЬ'];
const CAL_DAYS = ['ВОСКРЕСЕНЬЕ', 'ПОНЕДЕЛЬНИК', 'ВТОРНИК', 'СРЕДА', 'ЧЕТВЕРГ', 'ПЯТНИЦА', 'СУББОТА'];
export function calendarTexture(date = dateOf(1)) {
  const { day, month, year, weekday } = date;
  return cached(`calendar-${year}-${month}-${day}`, () => {
    const W = 192, H = 288, rand = seededRandom(year * 400 + month * 31 + day);
    const [c, g] = canvas(W, H);
    const ink = weekday === 0 ? '#8a4a35' : '#2b2d27';
    g.fillStyle = '#e8dfc8'; g.fillRect(0, 0, W, H);
    g.fillStyle = '#8a4a35'; g.fillRect(0, 0, W, 58);             // month band
    g.fillStyle = '#5a3a26';
    for (let x = 14; x < W; x += 24) { g.beginPath(); g.arc(x, 8, 3, 0, Math.PI * 2); g.fill(); } // hanging holes
    g.fillStyle = '#e8dfc8';
    fitText(g, CAL_MONTHS[month - 1], W / 2, 28, W - 24, 26);
    g.font = 'bold 14px monospace'; g.fillText(String(year), W / 2, 47);
    g.fillStyle = ink; fitText(g, String(day), W / 2, 142, W - 30, 130); // the big day number
    fitText(g, CAL_DAYS[weekday], W / 2, 224, W - 20, 22);
    g.fillStyle = '#8f8d84'; g.fillRect(20, 244, W - 40, 2);
    g.fillStyle = '#5a4632'; g.font = 'bold 10px monospace'; g.fillText('ОТРЫВНОЙ КАЛЕНДАРЬ', W / 2, 262);
    g.fillStyle = 'rgba(43,38,28,0.35)'; g.beginPath(); g.moveTo(0, H - 6); // torn bottom edge
    for (let x = 0; x <= W; x += 8) g.lineTo(x, H - 3 - rand() * 4);
    g.lineTo(W, H); g.lineTo(0, H); g.fill();
    wear(g, W, H, rand, 0.5);
    return { texture: toTexture(c), aspect: H / W };
  });
}

// A faded mural about "the bright future" (courtyard hoarding): a long landscape with a sun, a
// factory, wheat and an elevator tower, mostly washed away. Transparent where the paint has gone.
export function muralTexture() {
  return cached('mural', () => {
    const W = 1024, H = 420, rand = seededRandom(2024);
    const [c, g] = canvas(W, H);
    g.fillStyle = '#cdb98a'; g.fillRect(0, 0, W, H * 0.72);
    g.fillStyle = '#8a9174'; g.fillRect(0, H * 0.72, W, H * 0.28);
    g.fillStyle = '#8a4a35';
    for (let i = 0; i < 14; i++) { // rays
      const a0 = Math.PI + (i / 14) * Math.PI, a1 = a0 + Math.PI / 36;
      g.beginPath(); g.moveTo(W * 0.72, H * 0.72); g.lineTo(W * 0.72 + Math.cos(a0) * W, H * 0.72 + Math.sin(a0) * W); g.lineTo(W * 0.72 + Math.cos(a1) * W, H * 0.72 + Math.sin(a1) * W); g.fill();
    }
    g.fillStyle = '#e8dfc8'; g.beginPath(); g.arc(W * 0.72, H * 0.72, 70, Math.PI, 0); g.fill();
    g.fillStyle = '#2b2d27'; g.fillRect(W * 0.08, H * 0.5, W * 0.3, H * 0.22);
    for (const x of [0.12, 0.2, 0.3]) g.fillRect(W * x, H * 0.26, W * 0.025, H * 0.26);
    g.fillStyle = '#14160f'; g.beginPath(); g.moveTo(W * 0.56, H * 0.74); g.lineTo(W * 0.585, H * 0.1); g.lineTo(W * 0.61, H * 0.74); g.fill(); // the tower
    g.fillStyle = '#5a3a26'; for (let x = 0; x < W; x += 22) g.fillRect(x, H * 0.82 + Math.sin(x) * 6, 8, H * 0.18); // wheat
    g.fillStyle = '#2b2d27'; g.textAlign = 'center'; g.textBaseline = 'middle';
    fitText(g, 'ЗАВТРА БУДЕТ ЯСНО', W * 0.5, H * 0.1, W * 0.8, 70);
    // Faded: wash most colour out, then peel away patches and streaks.
    g.globalAlpha = 0.45; g.fillStyle = '#8f8d84'; g.globalCompositeOperation = 'source-atop'; g.fillRect(0, 0, W, H); g.globalAlpha = 1;
    g.globalCompositeOperation = 'destination-out';
    for (let i = 0; i < 40; i++) { const x = rand() * W, y = rand() * H, r = 10 + rand() * 50; g.fillStyle = `rgba(0,0,0,${0.3 + rand() * 0.5})`; g.beginPath(); g.ellipse(x, y, r, r * (0.4 + rand()), rand() * 3, 0, Math.PI * 2); g.fill(); }
    for (let i = 0; i < 30; i++) { g.fillStyle = 'rgba(0,0,0,0.35)'; g.fillRect(rand() * W, 0, 2 + rand() * 3, H * (0.3 + rand() * 0.7)); } // rain streaks
    g.globalCompositeOperation = 'source-over';
    return { texture: toTexture(c), aspect: H / W };
  });
}
