// Little flat pictures for the inventory grid and the backpack drawing.
// Plain 2D canvas drawing, same flat colours as the 3D models (data/inventory.js).
import { ICONS, PACK_COLOURS as P } from '../data/inventory.js';

// Draw one piece into a w x h box at (x, y).
export function drawIcon(g, itemId, x, y, w, h) {
  const icon = ICONS[itemId] ?? { shape: 'box' };
  g.save();
  g.beginPath();
  g.rect(x, y, w, h);
  g.clip(); // a picture never spills into the next square
  g.translate(x + w / 2, y + h / 2);
  const s = Math.min(w, h); // the shorter side sets the scale
  (SHAPES[icon.shape] ?? SHAPES.box)(g, w, h, s, icon);
  g.restore();
}

const rect = (g, x, y, w, h, c) => { g.fillStyle = c; g.fillRect(x, y, w, h); };
const disc = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.fill(); };

const SHAPES = {
  // A coiled cable: a few loose loops and a copper end sticking out.
  coil(g, w, h, s, { skin, core }) {
    g.lineWidth = Math.max(2, s * 0.09);
    g.strokeStyle = skin;
    for (let i = 0; i < 3; i++) {
      g.beginPath();
      g.ellipse((i - 1) * s * 0.05, (i - 1) * s * 0.04, w * 0.36, h * 0.3, 0.2 * i, 0, Math.PI * 2);
      g.stroke();
    }
    g.strokeStyle = core;
    g.beginPath();
    g.moveTo(w * 0.3, h * 0.12);
    g.lineTo(w * 0.42, h * 0.3);
    g.stroke();
  },
  // Straight lengths bundled together, cut ends showing the core.
  bundle(g, w, h, s, { skin, core }) {
    const n = 4, t = Math.max(3, s * 0.13);
    g.rotate(-0.6);
    const len = Math.hypot(w, h) * 0.42;
    for (let i = 0; i < n; i++) {
      const off = (i - (n - 1) / 2) * t * 1.15;
      rect(g, -len, off - t / 2, len * 2, t, skin);
      disc(g, len, off, t * 0.32, core);
    }
    rect(g, -len * 0.25, -t * 2.6, t * 0.7, t * 5.2, P.strap); // a strap round the bundle
  },
  medal(g, w, h, s) {
    rect(g, -s * 0.12, -s * 0.38, s * 0.24, s * 0.3, '#8a4a35'); // ribbon
    disc(g, 0, s * 0.12, s * 0.26, '#e0b25a');
    disc(g, 0, s * 0.12, s * 0.14, '#b8662e');
  },
  watch(g, w, h, s) {
    rect(g, -s * 0.1, -s * 0.42, s * 0.2, s * 0.84, P.strap);
    disc(g, 0, 0, s * 0.22, '#a7adaf');
    disc(g, 0, 0, s * 0.17, '#e8dfc8');
    g.strokeStyle = '#2b2d27'; g.lineWidth = 1.5;
    g.beginPath(); g.moveTo(0, 0); g.lineTo(0, -s * 0.12); g.moveTo(0, 0); g.lineTo(s * 0.08, 0); g.stroke();
  },
  coins(g, w, h, s) {
    for (let i = 0; i < 4; i++) rect(g, -s * 0.22, s * 0.18 - i * s * 0.1, s * 0.44, s * 0.08, i % 2 ? '#c8a050' : '#e0b25a');
    disc(g, s * 0.16, -s * 0.2, s * 0.13, '#e0b25a');
  },
  spoons(g, w, h, s) {
    g.rotate(-0.5);
    for (const dx of [-0.14, 0, 0.14]) {
      rect(g, dx * s - s * 0.025, -s * 0.15, s * 0.05, s * 0.5, '#a7adaf');
      g.fillStyle = '#c4c8c9';
      g.beginPath(); g.ellipse(dx * s, -s * 0.24, s * 0.06, s * 0.11, 0, 0, Math.PI * 2); g.fill();
    }
  },
  tv(g, w, h) {
    rect(g, -w * 0.42, -h * 0.36, w * 0.84, h * 0.66, '#5a4632');
    rect(g, -w * 0.34, -h * 0.28, w * 0.52, h * 0.48, '#14160f');
    for (const y of [-0.15, 0.05]) disc(g, w * 0.3, h * y, w * 0.04, '#e8dfc8');
    rect(g, -w * 0.3, h * 0.3, w * 0.06, h * 0.1, P.shade);
    rect(g, w * 0.24, h * 0.3, w * 0.06, h * 0.1, P.shade);
  },
  radio(g, w, h) {
    rect(g, -w * 0.42, -h * 0.32, w * 0.84, h * 0.64, '#5a4632');
    rect(g, -w * 0.36, -h * 0.2, w * 0.36, h * 0.4, '#2b2d27');
    rect(g, w * 0.06, -h * 0.2, w * 0.3, h * 0.2, '#e8dfc8');
    disc(g, w * 0.21, h * 0.16, h * 0.08, '#8a4a35');
  },
  board(g, w, h, s, { board }) {
    rect(g, -w * 0.4, -h * 0.3, w * 0.8, h * 0.6, board);
    for (let i = 0; i < 3; i++) rect(g, -w * 0.3 + i * w * 0.22, -h * 0.15, w * 0.14, h * 0.18, '#14160f');
    rect(g, -w * 0.36, h * 0.18, w * 0.72, h * 0.06, '#e0b25a'); // gold pins
  },
  fridge(g, w, h) {
    rect(g, -w * 0.36, -h * 0.44, w * 0.72, h * 0.88, '#cdb98a');
    rect(g, -w * 0.36, -h * 0.12, w * 0.72, h * 0.02, '#5f5d56');
    rect(g, w * 0.2, -h * 0.36, w * 0.05, h * 0.16, '#5f5d56');
    rect(g, -w * 0.3, h * 0.3, w * 0.6, h * 0.1, '#5a3a26'); // rusty compressor
  },
  relay(g, w, h, s) {
    rect(g, -s * 0.24, -s * 0.12, s * 0.48, s * 0.34, '#2b2d27');
    rect(g, -s * 0.2, -s * 0.28, s * 0.4, s * 0.16, '#8f8d84');
    for (const x of [-0.12, 0, 0.12]) rect(g, x * s - 1, -s * 0.36, 2, s * 0.1, '#a7adaf');
  },
  box(g, w, h, s) { rect(g, -s * 0.3, -s * 0.3, s * 0.6, s * 0.6, '#8f8d84'); },
};

// One tool as a small picture for the equipment slots.
export function drawTool(g, toolId, x, y, s) {
  g.save();
  g.translate(x + s / 2, y + s / 2);
  const draw = TOOL_SHAPES[toolId] ?? ((gg) => rect(gg, -s * 0.25, -s * 0.25, s * 0.5, s * 0.5, '#8f8d84'));
  draw(g, s);
  g.restore();
}

const TOOL_SHAPES = {
  bolt_cutters(g, s) {
    g.rotate(0.6);
    rect(g, -s * 0.05, -s * 0.05, s * 0.06, s * 0.44, '#8a4a35');
    rect(g, s * 0.04, -s * 0.05, s * 0.06, s * 0.44, '#8a4a35');
    rect(g, -s * 0.06, -s * 0.38, s * 0.16, s * 0.34, '#5f5d56');
  },
  angle_grinder(g, s) {
    rect(g, -s * 0.36, -s * 0.07, s * 0.5, s * 0.16, '#3d5a3a');
    disc(g, s * 0.2, 0, s * 0.2, '#a7adaf');
    disc(g, s * 0.2, 0, s * 0.05, '#2b2d27');
  },
  insulated_gloves(g, s) {
    g.fillStyle = '#d9792b';
    g.beginPath(); g.ellipse(0, s * 0.06, s * 0.2, s * 0.24, 0, 0, Math.PI * 2); g.fill();
    for (let i = 0; i < 4; i++) rect(g, -s * 0.18 + i * s * 0.1, -s * 0.34, s * 0.07, s * 0.22, '#d9792b');
    rect(g, -s * 0.2, s * 0.24, s * 0.4, s * 0.08, '#2b2d27');
  },
  voltage_tester(g, s) {
    g.rotate(0.7);
    rect(g, -s * 0.05, -s * 0.38, s * 0.1, s * 0.6, '#e0b25a');
    rect(g, -s * 0.015, s * 0.22, s * 0.03, s * 0.16, '#a7adaf');
    disc(g, 0, -s * 0.2, s * 0.035, '#ff8a3c'); // the little neon lamp
  },
};

// The backpack: a canvas sack that bulges with the load (fill 0..1),
// with the tops of what you carry peeking out from under the flap.
export function drawBackpack(g, W, H, fill, topItems) {
  g.clearRect(0, 0, W, H);
  const cx = W / 2;
  const bulge = 0.8 + 0.28 * Math.min(1, fill);  // the sack gets fatter as it fills
  const bodyW = W * 0.62 * bulge, bodyTop = H * 0.26, bodyBot = H * 0.94;

  // Shoulder straps behind the sack.
  for (const sx of [-1, 1]) rect(g, cx + sx * W * 0.2 - 6, H * 0.08, 12, H * 0.3, P.shade);

  // Things sticking out of the top (under the flap), most recent first.
  topItems.slice(0, 3).forEach((id, i) => drawIcon(g, id, cx - 46 + i * 30, bodyTop - 34 - (i % 2) * 6, 34, 40));

  // The sack body: a rounded bag, wider at the bottom.
  g.fillStyle = P.canvas;
  g.beginPath();
  g.moveTo(cx - bodyW * 0.42, bodyTop);
  g.bezierCurveTo(cx - bodyW * 0.62, bodyTop + (bodyBot - bodyTop) * 0.4, cx - bodyW * 0.58, bodyBot, cx - bodyW * 0.2, bodyBot);
  g.lineTo(cx + bodyW * 0.2, bodyBot);
  g.bezierCurveTo(cx + bodyW * 0.58, bodyBot, cx + bodyW * 0.62, bodyTop + (bodyBot - bodyTop) * 0.4, cx + bodyW * 0.42, bodyTop);
  g.closePath();
  g.fill();
  g.lineWidth = 2;
  g.strokeStyle = P.shade;
  g.stroke();

  // A side shadow, so it reads as round.
  g.fillStyle = 'rgba(0,0,0,.22)';
  g.beginPath();
  g.ellipse(cx + bodyW * 0.28, (bodyTop + bodyBot) / 2 + 10, bodyW * 0.14, (bodyBot - bodyTop) * 0.4, 0, 0, Math.PI * 2);
  g.fill();

  // Front pocket with a stitched edge.
  const pw = bodyW * 0.5, ph = (bodyBot - bodyTop) * 0.3, py = bodyBot - ph - 14;
  rect(g, cx - pw / 2, py, pw, ph, '#41463a');
  g.setLineDash([4, 3]);
  g.strokeStyle = P.stitch;
  g.lineWidth = 1;
  g.strokeRect(cx - pw / 2 + 3, py + 3, pw - 6, ph - 6);
  g.setLineDash([]);

  // The flap over the top, and two leather straps with brass buckles.
  g.fillStyle = '#41463a';
  g.beginPath();
  g.moveTo(cx - bodyW * 0.46, bodyTop - 4);
  g.lineTo(cx + bodyW * 0.46, bodyTop - 4);
  g.quadraticCurveTo(cx + bodyW * 0.44, bodyTop + H * 0.2, cx, bodyTop + H * 0.22);
  g.quadraticCurveTo(cx - bodyW * 0.44, bodyTop + H * 0.2, cx - bodyW * 0.46, bodyTop - 4);
  g.fill();
  g.strokeStyle = P.shade;
  g.lineWidth = 2;
  g.stroke();
  for (const sx of [-1, 1]) {
    const x = cx + sx * bodyW * 0.2;
    rect(g, x - 5, bodyTop + H * 0.06, 10, H * 0.3, P.strap);
    g.strokeStyle = P.buckle;
    g.lineWidth = 2;
    g.strokeRect(x - 7, bodyTop + H * 0.22, 14, 10);
  }

  // Seams start to strain when it's nearly full.
  if (fill > 0.85) {
    g.strokeStyle = '#d9583b';
    g.lineWidth = 1.5;
    g.setLineDash([3, 4]);
    g.beginPath();
    g.moveTo(cx - bodyW * 0.5, bodyTop + (bodyBot - bodyTop) * 0.35);
    g.quadraticCurveTo(cx - bodyW * 0.6, bodyTop + (bodyBot - bodyTop) * 0.6, cx - bodyW * 0.45, bodyBot - 20);
    g.stroke();
    g.setLineDash([]);
  }
}
