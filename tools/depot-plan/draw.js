// Draws the depot plan on a 2D canvas: the map at SCALE px per metre plus a side panel
// (legend, automatic checks, logistics). Colours are the plan's own palette (#367).
export const SCALE = 8;
const COL = 600, PANEL = 2 * COL;  // the side panel: two columns of text

const C = {
  out: '#3d4232', works: '#4d4a3f', yardGround: '#4a473c', thicket: '#2f3527', cemetery: '#444636',
  allotment: '#3f4a35', ditch: '#262b22', road: '#77736a', path: '#6b6250', grid: 'rgba(255,255,255,0.05)',
  old: '#94543c', oldObj: '#8f8d84', new: '#ffd9b0', hall: '#b8714e', lot: '#6a675e', table: '#8a2b22',
  tableEdge: '#ff5a5a', dock: '#a39d8b', platform: '#6a675e', bund: '#4d4a3f', tank: '#8f8d84',
  trackOld: '#c9c6b8', trackNew: '#ffb86a', pit: '#3b2a22', fence: '#c9c6b8', bridge: '#282a24',
  tree: '#5a3a26', text: '#ffffff', darkText: '#2e2620', note: '#d9c27a', panel: '#0d0e0b',
};
const LIGHT = new Set(['new', 'oldObj', 'dock', 'tank']);
const UNDERGROUND = { fill: 'rgba(20,16,12,0.6)', edge: '#d8c8a0', text: '#e8dcb8' };
const FIRE = '#ff5a3c';
const STEEL = { fill: 'rgba(127,166,184,0.5)', hatch: 'rgba(207,227,236,0.45)', edge: '#cfe3ec', text: '#e6f3f8' };
function shade(hex, d) {
  const n = parseInt(hex.slice(1), 16), c = (v) => Math.max(0, Math.min(255, v + d));
  return `rgb(${c(n >> 16)},${c((n >> 8) & 255)},${c(n & 255)})`;
}

export function drawPlan(canvas, plan, checks) {
  const { MAP } = plan, S = SCALE;
  const W = (MAP.maxX - MAP.minX) * S, H = (MAP.maxZ - MAP.minZ) * S;
  canvas.width = W + PANEL; canvas.height = H;
  const g = canvas.getContext('2d');
  const X = (x) => (x - MAP.minX) * S, Y = (z) => (MAP.maxZ - z) * S;
  const rect = (r) => [X(r.x0), Y(r.z1), (r.x1 - r.x0) * S, (r.z1 - r.z0) * S];
  const poly = (pts) => { g.beginPath(); pts.forEach((p, i) => (i ? g.lineTo : g.moveTo).call(g, X(p.x ?? p[0]), Y(p.z ?? p[1]))); };

  g.save();
  g.beginPath(); g.rect(0, 0, W, H); g.clip();
  g.fillStyle = C.out; g.fillRect(0, 0, W, H);

  // Ground areas.
  for (const a of plan.AREAS) {
    g.fillStyle = C[a.kind]; g.fillRect(...rect(a.rect));
    if (a.kind === 'cemetery' || a.kind === 'allotment') {
      g.strokeStyle = a.kind === 'cemetery' ? '#6b6b4a' : '#5f7050'; g.lineWidth = 1.5; g.strokeRect(...rect(a.rect));
    }
  }
  // 10 m grid.
  g.strokeStyle = C.grid; g.lineWidth = 1;
  for (let x = MAP.minX; x <= MAP.maxX; x += 10) { g.beginPath(); g.moveTo(X(x) + 0.5, 0); g.lineTo(X(x) + 0.5, H); g.stroke(); }
  for (let z = MAP.minZ + 6; z <= MAP.maxZ; z += 10) { g.beginPath(); g.moveTo(0, Y(z) + 0.5); g.lineTo(W, Y(z) + 0.5); g.stroke(); }

  // Roads and paths.
  for (const r of plan.ROADS) {
    g.fillStyle = C.road; g.strokeStyle = C.road;
    if (r.rect) { g.fillRect(...rect(r.rect)); continue; }
    g.lineWidth = r.w * S; g.lineJoin = 'round'; g.lineCap = 'butt';
    poly(r.pts); g.stroke();
  }
  g.setLineDash([]);
  for (const p of plan.PATHS) { g.strokeStyle = C.path; g.lineWidth = p.w * S; g.lineCap = 'butt'; poly(p.pts); g.stroke(); }

  // Pipes (dotted).
  g.lineWidth = 2; g.setLineDash([2, 4]);
  for (const p of plan.PIPES) { g.strokeStyle = p.color; poly(p.pts); g.stroke(); }
  g.setLineDash([]);

  // Lots and buildings.
  const items = plan.ITEMS;
  const order = (i) => (i.kind === 'lot' || i.kind === 'bund' || i.kind === 'table' ? 0 : i.in ? 2 : 1);
  for (const i of [...items].sort((a, b) => order(a) - order(b))) drawItem(i);
  function drawItem(i) {
    const [x, y, w, h] = rect(i.rect);
    if (i.kind === 'scale') {
      g.fillStyle = '#5e5b54'; g.fillRect(x, y, w, h);
      g.strokeStyle = '#2a2926'; g.lineWidth = 1.5; g.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
      return;
    }
    if (i.kind === 'bund') {
      g.fillStyle = C.bund; g.fillRect(x, y, w, h);
      g.strokeStyle = '#8a7a5a'; g.lineWidth = 4; g.strokeRect(x + 2, y + 2, w - 4, h - 4);
      return;
    }
    if (i.round) {
      g.fillStyle = C[i.kind]; g.beginPath(); g.arc(x + w / 2, y + h / 2, w / 2, 0, Math.PI * 2); g.fill();
      g.strokeStyle = '#2a2926'; g.lineWidth = 2; g.stroke();
      return;
    }
    if (i.parts) { drawParts(i); roof(i); return; }
    g.fillStyle = C[i.kind] || C.oldObj; g.fillRect(x, y, w, h);
    roof(i);
    g.strokeStyle = i.kind === 'table' ? C.tableEdge : '#2a2926'; g.lineWidth = i.kind === 'table' ? 2.5 : 2;
    g.strokeRect(x + 1, y + 1, w - 2, h - 2);
    if (i.kind === 'dock') { g.strokeStyle = '#6f6a5c'; g.lineWidth = 1; for (let k = x + 6; k < x + w; k += 8) { g.beginPath(); g.moveTo(k, y + 2); g.lineTo(k, y + h - 2); g.stroke(); } }
  }
  // A building of several touching rectangles: one outline round the whole shape, a thin line
  // where a lower annex meets the main block (a step in the roof), annexes a shade darker.
  function drawParts(i) {
    const bw = 2;
    g.fillStyle = '#2a2926'; for (const p of i.parts) g.fillRect(...rect(p));
    i.parts.forEach((p, k) => { const [px, py, pw, ph] = rect(p); g.fillStyle = k ? shade(C[i.kind], -14) : C[i.kind]; g.fillRect(px + bw, py + bw, pw - 2 * bw, ph - 2 * bw); });
    for (const a of i.parts) for (const b of i.parts) {
      if (a === b) continue;
      g.fillStyle = C[i.kind];
      if (Math.abs(a.x1 - b.x0) < 0.01) {
        const lo = Math.max(a.z0, b.z0), hi = Math.min(a.z1, b.z1);
        if (hi - lo > 0.01) { g.fillRect(X(a.x1) - bw, Y(hi) + bw, 2 * bw, (hi - lo) * SCALE - 2 * bw); seam(a.x1, lo, a.x1, hi); }
      }
      if (Math.abs(a.z1 - b.z0) < 0.01) {
        const lo = Math.max(a.x0, b.x0), hi = Math.min(a.x1, b.x1);
        if (hi - lo > 0.01) { g.fillRect(X(lo) + bw, Y(a.z1) - bw, (hi - lo) * SCALE - 2 * bw, 2 * bw); seam(lo, a.z1, hi, a.z1); }
      }
    }
  }
  function seam(x0, z0, x1, z1) { g.strokeStyle = 'rgba(0,0,0,0.35)'; g.lineWidth = 1; g.beginPath(); g.moveTo(X(x0) + 0.5, Y(z0) + 0.5); g.lineTo(X(x1) + 0.5, Y(z1) + 0.5); g.stroke(); }
  // Roof hints: a sawtooth roof's north-light rows, a ridge skylight along the main block.
  function roof(i) {
    if (!i.roof) return;
    const r = i.parts ? i.parts[0] : i.rect, [x, y, w, h] = rect(r);
    g.save(); g.beginPath(); g.rect(x + 2, y + 2, w - 4, h - 4); g.clip();
    if (i.roof === 'saw') {
      g.strokeStyle = 'rgba(0,0,0,0.22)'; g.lineWidth = 1.5;
      for (let k = y + 12; k < y + h; k += 3.5 * SCALE) { g.beginPath(); g.moveTo(x, k); g.lineTo(x + w, k); g.stroke(); g.strokeStyle = 'rgba(255,255,255,0.08)'; g.beginPath(); g.moveTo(x, k + 3); g.lineTo(x + w, k + 3); g.stroke(); g.strokeStyle = 'rgba(0,0,0,0.22)'; }
    } else {
      const along = w > h;
      g.fillStyle = 'rgba(255,255,255,0.16)';
      if (along) g.fillRect(x + 10, y + h / 2 - 5, w - 20, 10); else g.fillRect(x + w / 2 - 5, y + 10, 10, h - 20);
    }
    g.restore();
  }
  // Doors: a white mark on the wall line; gates: a wider pale bar with a dark rim.
  for (const i of items.filter((i) => i.doors)) for (const [x0, z0, x1, z1, kind] of i.doors) {
    const line = () => { g.beginPath(); g.moveTo(X(x0), Y(z0)); g.lineTo(X(x1), Y(z1)); g.stroke(); };
    if (kind === 'gate') { g.strokeStyle = '#2a2926'; g.lineWidth = 7; line(); g.strokeStyle = '#e6e0cc'; g.lineWidth = 4; line(); }
    else { g.strokeStyle = '#f1efe6'; g.lineWidth = 3; line(); }
  }
  // Fire walls.
  g.strokeStyle = FIRE; g.lineWidth = 5; g.setLineDash([10, 5]);
  for (const f of plan.FIRE_WALLS || []) { poly(f.pts); g.stroke(); }
  g.setLineDash([]);
  // Transfer table: the movable deck at its stop by the siding.
  {
    const tb = items.find((i) => i.kind === 'table'), t = tb.rect, deck = { x0: t.x0 + 0.3, x1: t.x1 - 0.3, ...tb.deck };
    g.fillStyle = '#b8473a'; g.fillRect(...rect(deck));
    g.strokeStyle = '#ffd0c0'; g.lineWidth = 1.5; g.strokeRect(...rect(deck));
    g.strokeStyle = 'rgba(255,184,106,0.55)'; g.lineWidth = 1; g.setLineDash([5, 5]);
    for (const xr of [t.x0 + 2, t.x1 - 2]) { g.beginPath(); g.moveTo(X(xr), Y(t.z1 - 0.5)); g.lineTo(X(xr), Y(t.z0 + 0.5)); g.stroke(); }
    g.setLineDash([]);
  }
  // Round tanks and the chimney.
  for (const [x, z, r] of plan.TANKS) {
    g.fillStyle = C.tank; g.strokeStyle = C.tree; g.lineWidth = 3;
    g.beginPath(); g.arc(X(x), Y(z), r * S, 0, Math.PI * 2); g.fill(); g.stroke();
    g.strokeStyle = '#5e5b54'; g.lineWidth = 1; g.beginPath(); g.arc(X(x), Y(z), r * S * 0.8, 0, Math.PI * 2); g.stroke();
  }
  for (const [x, z, r] of plan.CHIMNEYS) { g.fillStyle = '#3a2a22'; g.beginPath(); g.arc(X(x), Y(z), r * S, 0, Math.PI * 2); g.fill(); }

  // Tracks: pits under the hall tracks, then the rails' centre lines, buffer stops, turnouts.
  for (const t of plan.TRACKS.filter((t) => t.pit)) {
    const z = t.pts[0].z;
    g.fillStyle = C.pit; g.fillRect(...rect({ x0: t.pit.x0, x1: t.pit.x1, z0: z - t.pit.half, z1: z + t.pit.half }));
  }
  for (const t of plan.TRACKS) {
    g.strokeStyle = t.old ? C.trackOld : C.trackNew; g.lineWidth = t.narrow ? 1.5 : 2.5;
    g.setLineDash(t.narrow ? [6, 3] : t.host && !t.narrow ? [10, 4] : []);
    g.lineCap = 'butt'; poly(t.pts); g.stroke();
    g.setLineDash([]);
    if (t.stop) {
      const p = t.stop === 'start' ? t.pts[0] : t.pts[t.pts.length - 1];
      const h = (p.head ?? 0) + Math.PI / 2;
      g.strokeStyle = '#f2eee0'; g.lineWidth = 4;
      g.beginPath(); g.moveTo(X(p.x + Math.cos(h) * 1.1), Y(p.z + Math.sin(h) * 1.1)); g.lineTo(X(p.x - Math.cos(h) * 1.1), Y(p.z - Math.sin(h) * 1.1)); g.stroke();
    }
  }
  {
    const d = plan.DERAILER, h = d.head + Math.PI / 2;
    for (let k = 0; k < 4; k++) {
      g.strokeStyle = k % 2 ? '#1a1a1a' : '#f2c230'; g.lineWidth = 3;
      const a = -1.2 + k * 0.6, b = a + 0.6;
      g.beginPath(); g.moveTo(X(d.x + Math.cos(h) * a), Y(d.z + Math.sin(h) * a)); g.lineTo(X(d.x + Math.cos(h) * b), Y(d.z + Math.sin(h) * b)); g.stroke();
    }
  }

  // Fences with their gates and holes.
  for (const f of plan.FENCES) drawFence(f);
  function drawFence(f) {
    const segs = []; for (let k = 1; k < f.pts.length; k++) segs.push([f.pts[k - 1], f.pts[k]]);
    const gaps = f.gates.map((gt) => {
      if (gt.span) return { gt, a: gt.span[0], b: gt.span[1] };
      const seg = segs.find(([a, b]) => Math.abs((b[0] - a[0]) * (gt.at[1] - a[1]) - (b[1] - a[1]) * (gt.at[0] - a[0])) < 0.01);
      const v = seg && Math.abs(seg[0][0] - seg[1][0]) < 0.01, h = gt.w / 2;
      return { gt, a: v ? [gt.at[0], gt.at[1] - h] : [gt.at[0] - h, gt.at[1]], b: v ? [gt.at[0], gt.at[1] + h] : [gt.at[0] + h, gt.at[1]] };
    });
    g.strokeStyle = C.fence; g.lineWidth = 1.6; g.setLineDash([7, 4]);
    for (const [a, b] of segs) {
      // Split the segment around the gates on it.
      const L = Math.hypot(b[0] - a[0], b[1] - a[1]), ux = (b[0] - a[0]) / L, uz = (b[1] - a[1]) / L;
      const cuts = gaps.map(({ a: p, b: q }) => [((p[0] - a[0]) * ux + (p[1] - a[1]) * uz), ((q[0] - a[0]) * ux + (q[1] - a[1]) * uz), Math.abs((p[0] - a[0]) * uz - (p[1] - a[1]) * ux)])
        .filter(([, , off]) => off < 0.01).map(([s, e]) => [Math.min(s, e), Math.max(s, e)]).sort((m, n) => m[0] - n[0]);
      let s0 = 0;
      for (const [s, e] of [...cuts, [L, L]]) {
        if (s > s0) { g.beginPath(); g.moveTo(X(a[0] + ux * s0), Y(a[1] + uz * s0)); g.lineTo(X(a[0] + ux * s), Y(a[1] + uz * s)); g.stroke(); }
        s0 = Math.max(s0, e);
      }
    }
    g.setLineDash([]);
    for (const { gt, a, b } of gaps) {
      if (gt.kind === 'hole') continue;
      for (const p of [a, b]) { g.fillStyle = C.out; g.strokeStyle = '#f2eee0'; g.lineWidth = 1.5; g.fillRect(X(p[0]) - 4, Y(p[1]) - 4, 8, 8); g.strokeRect(X(p[0]) - 4, Y(p[1]) - 4, 8, 8); }
      if (gt.rail) { // a sliding gate: its leaf parked along the fence
        const v = Math.abs(a[0] - b[0]) < 0.01, top = a[1] > b[1] ? a : b;
        g.strokeStyle = '#f2eee0'; g.lineWidth = 3;
        g.beginPath(); g.moveTo(X(top[0]) + (v ? 3 : 0), Y(top[1])); g.lineTo(X(top[0]) + (v ? 3 : 0), Y(top[1] + Math.hypot(a[0] - b[0], a[1] - b[1]))); g.stroke();
      }
    }
  }

  // Footbridge: deck and stairs (stairs drawn with treads).
  {
    const d = plan.BRIDGE.deck;
    g.fillStyle = C.bridge; g.fillRect(...rect(d)); g.strokeStyle = '#8f8d84'; g.lineWidth = 1.2; g.strokeRect(...rect(d));
    for (const s of plan.BRIDGE.stairs) {
      const [x, y, w, h] = rect(s.rect);
      g.fillStyle = '#3a3c34'; g.fillRect(x, y, w, h); g.strokeStyle = '#8f8d84'; g.strokeRect(x, y, w, h);
      g.strokeStyle = '#6f6d64'; g.lineWidth = 1;
      if (w > h) for (let k = x + 3; k < x + w; k += 3) { g.beginPath(); g.moveTo(k, y); g.lineTo(k, y + h); g.stroke(); }
      else for (let k = y + 3; k < y + h; k += 3) { g.beginPath(); g.moveTo(x, k); g.lineTo(x + w, k); g.stroke(); }
    }
  }
  // Vehicles and trees.
  for (const v of plan.VEHICLES) {
    const [x, y, w, h] = rect(v.rect);
    g.fillStyle = v.color; g.fillRect(x, y, w, h); g.strokeStyle = '#2a2926'; g.lineWidth = 1.5; g.strokeRect(x, y, w, h);
    const cab = 2.2 * S; g.fillStyle = '#c8be96';
    if (v.cab === 'z0') g.fillRect(x, y + h - cab, w, cab); else g.fillRect(x, y, w, cab);
  }
  // Wagons standing on a straight track: body, and the open top of a coal wagon.
  for (const w of plan.WAGONS || []) {
    const t = plan.TRACKS.find((t) => t.id === w.track), z = t.pts[0].z;
    const [x, y, ww, hh] = rect({ x0: w.x0, x1: w.x1, z0: z - 1.5, z1: z + 1.5 });
    g.fillStyle = '#4a3a2c'; g.fillRect(x, y, ww, hh); g.strokeStyle = '#1e1813'; g.lineWidth = 2; g.strokeRect(x, y, ww, hh);
    if (w.kind === 'coal') { g.fillStyle = '#16140f'; g.fillRect(x + 6, y + 5, ww - 12, hh - 10); }
  }
  for (const [x, z] of plan.TREES) {
    g.fillStyle = C.tree; g.strokeStyle = '#2a1d14'; g.lineWidth = 1.5;
    g.beginPath(); g.arc(X(x), Y(z), 1.4 * S, 0, Math.PI * 2); g.fill(); g.stroke();
  }

  // Raised floors (mezzanines, platforms, catwalks) over everything on the ground, then stairs and ladders.
  for (const e of plan.ELEVATED || []) {
    const [x, y, w, h] = rect(e.rect);
    g.fillStyle = STEEL.fill; g.fillRect(x, y, w, h);
    g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip();
    g.strokeStyle = STEEL.hatch; g.lineWidth = 1;
    for (let k = -h; k < w; k += 6) { g.beginPath(); g.moveTo(x + k, y + h); g.lineTo(x + k + h, y); g.stroke(); }
    g.restore();
    g.strokeStyle = STEEL.edge; g.lineWidth = 1.3; g.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
  }
  for (const u of plan.STAIRS_UP || []) {
    const [x, y, w, h] = rect(u.rect);
    g.fillStyle = '#34383a'; g.fillRect(x, y, w, h);
    g.strokeStyle = STEEL.edge; g.lineWidth = 1;
    if (w > h) for (let k = x + 2.5; k < x + w; k += 2.5) { g.beginPath(); g.moveTo(k, y); g.lineTo(k, y + h); g.stroke(); }
    else for (let k = y + 2.5; k < y + h; k += 2.5) { g.beginPath(); g.moveTo(x, k); g.lineTo(x + w, k); g.stroke(); }
    g.lineWidth = 1.3; g.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
  }
  for (const l of plan.LADDERS || []) {
    const [x, y, w, h] = rect(l.rect);
    g.strokeStyle = STEEL.edge; g.lineWidth = 1.5;
    g.beginPath(); g.moveTo(x, y); g.lineTo(x, y + h); g.moveTo(x + w, y); g.lineTo(x + w, y + h);
    for (let k = y + 1.5; k < y + h; k += 2) { g.moveTo(x, k); g.lineTo(x + w, k); }
    g.stroke();
  }

  // Below ground, drawn on top so it shows: tunnels (dark, dashed edge), then stairs down.
  for (const tu of plan.UNDER?.tunnels || []) {
    const [x, y, w, h] = rect(tu.rect);
    g.fillStyle = UNDERGROUND.fill; g.fillRect(x, y, w, h);
    g.strokeStyle = UNDERGROUND.edge; g.lineWidth = 2; g.setLineDash([7, 5]); g.strokeRect(x, y, w, h); g.setLineDash([]);
  }
  for (const s of plan.UNDER?.stairs || []) {
    const [x, y, w, h] = rect(s.rect);
    g.fillStyle = '#6f6a5c'; g.fillRect(x, y, w, h); g.strokeStyle = '#1e1d1a'; g.lineWidth = 1;
    if (w > h) for (let k = x + 2.4; k < x + w; k += 2.4) { g.beginPath(); g.moveTo(k, y); g.lineTo(k, y + h); g.stroke(); }
    else for (let k = y + 2.4; k < y + h; k += 2.4) { g.beginPath(); g.moveTo(x, k); g.lineTo(x + w, k); g.stroke(); }
    g.strokeStyle = UNDERGROUND.edge; g.lineWidth = 1.3; g.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
  }

  // Labels. Every label on the map is remembered as a box, to find labels that cover each other.
  const boxes = [];
  const font = (px, bold = true) => `${bold ? '600 ' : ''}${px}px "DejaVu Sans", Arial, sans-serif`;
  function fitText(lines, maxW, maxH, start = 14) {
    for (let px = start; px >= 7; px -= 0.5) {
      g.font = font(px);
      const w = Math.max(...lines.map((l) => g.measureText(l).width));
      if (w <= maxW && lines.length * px * 1.2 <= maxH) return px;
    }
    return 0;
  }
  function text(str, x, y, px, color, opts = {}) {
    const lines = str.split('\n');
    g.font = font(px, opts.bold !== false); g.textAlign = opts.align || 'center'; g.textBaseline = 'middle';
    if (boxes.on && str.trim()) remember(str, lines, x, y, px, opts.align || 'center');
    lines.forEach((l, k) => {
      const yy = y + (k - (lines.length - 1) / 2) * px * 1.2;
      if (opts.shadow) { g.fillStyle = 'rgba(0,0,0,0.75)'; g.fillText(l, x + 1, yy + 1); }
      g.fillStyle = color; g.fillText(l, x, yy);
    });
  }
  // The box a label covers on the canvas (rotation included), shrunk 1 px so touching is not covering.
  function remember(str, lines, x, y, px, align) {
    const w = Math.max(...lines.map((l) => g.measureText(l).width)), h = lines.length * px * 1.2;
    const x0 = align === 'left' ? x : align === 'right' ? x - w : x - w / 2, y0 = y - h / 2;
    const m = g.getTransform(), pts = [[x0, y0], [x0 + w, y0], [x0, y0 + h], [x0 + w, y0 + h]].map(([a, b]) => [m.a * a + m.c * b + m.e, m.b * a + m.d * b + m.f]);
    const xs = pts.map((p) => p[0]), ys = pts.map((p) => p[1]);
    boxes.push({ str: str.split('\n')[0], x0: Math.min(...xs) + 1, x1: Math.max(...xs) - 1, y0: Math.min(...ys) + 1, y1: Math.max(...ys) - 1 });
  }
  boxes.on = true;
  for (const a of plan.AREAS.filter((a) => a.label)) {
    const [cx, cz] = a.labelAt || [(a.rect.x0 + a.rect.x1) / 2, (a.rect.z0 + a.rect.z1) / 2];
    text(a.label, X(cx), Y(cz), 14, '#b9bca6', { shadow: true });
  }
  for (const i of items) {
    if (!i.label) continue;
    const [x, y, w, h] = rect(i.rect);
    const lines = i.label.split('\n');
    const dark = LIGHT.has(i.kind) || i.kind === 'scale';
    const color = i.kind === 'scale' ? '#e8e4d6' : dark ? C.darkText : C.text;
    if (i.kind === 'table') {
      g.save(); g.translate(x + w / 2, y + h / 2 - 20); g.rotate(-Math.PI / 2);
      text(i.label, 0, 0, 16, '#fff2ea'); g.restore(); continue;
    }
    if (i.labelOut) { text(i.label, X((i.rect.x0 + i.rect.x1) / 2 + i.labelOut[0]), Y((i.rect.z0 + i.rect.z1) / 2 + i.labelOut[1]), 10.5, C.text, { shadow: true }); continue; }
    if (i.parts) {
      i.parts.forEach((p, k) => {
        const l = k ? p.label : i.label;
        if (!l) return;
        const [, , pw, ph] = rect(p), ls = l.split('\n'), fs = fitText(ls, pw - 6, ph - 4, k ? 11 : 15);
        const [cx, cz] = !k && i.labelAt ? i.labelAt : [(p.x0 + p.x1) / 2, (p.z0 + p.z1) / 2];
        if (fs) { text(l, X(cx), Y(cz), fs, color, { shadow: !dark }); return; }
        // A narrow, tall part: try the label turned along it.
        const fr = ph > pw ? fitText(ls, ph - 6, pw - 4, 11) : 0;
        if (fr) { g.save(); g.translate(X(cx), Y(cz)); g.rotate(-Math.PI / 2); text(l, 0, 0, fr, color, { shadow: !dark }); g.restore(); }
      });
      continue;
    }
    const [cx, cz] = i.labelAt || [(i.rect.x0 + i.rect.x1) / 2, (i.rect.z0 + i.rect.z1) / 2];
    const px = fitText(lines, w - 6, h - 4, i.big ? 22 : 14);
    if (px) text(i.label, X(cx), Y(cz), px, color, { shadow: !dark });
    else text(i.label, X(cx), y + h + 10, 10, C.text, { shadow: true });
  }
  for (const i of items.filter((i) => i.label2)) text(i.label2, X(i.rect.x0) - 4, Y((i.rect.z0 + i.rect.z1) / 2), 10, C.text, { align: 'right', shadow: true });
  // Track numbers in the hall, the siding, turnouts, the derailer, gates.
  plan.TRACKS.filter((t) => /^t\d$/.test(t.id)).forEach((t) => text(`tor ${t.id.slice(1)}`, X(t.pts[t.pts.length - 1].x + 2), Y(t.pts[0].z + 1.4), 10, '#ffe0c0', { align: 'left', shadow: true }));
  for (const t of plan.TURNOUTS) {
    g.fillStyle = '#ffb86a'; g.beginPath(); g.arc(X(t.x), Y(t.z), 3, 0, Math.PI * 2); g.fill();
    text(t.label || t.id, X(t.x), Y(t.z) + (t.id === 'Z5' ? 13 : -10), 10.5, '#ffcf9a', { shadow: true });
  }
  text('wykolejnica', X(plan.DERAILER.x), Y(plan.DERAILER.z) + 14, 10, '#f2c230', { shadow: true });
  for (const f of plan.FENCES) for (const gt of f.gates) {
    if (gt.labelAt) { text(gt.label, X(gt.labelAt[0]), Y(gt.labelAt[1]), 10.5, C.text, { shadow: true, align: gt.align || 'center' }); continue; }
    const [x, z] = gt.span ? [(gt.span[0][0] + gt.span[1][0]) / 2, (gt.span[0][1] + gt.span[1][1]) / 2] : gt.at;
    const right = x > 20;
    text(gt.label, X(x) + (right ? 8 : 0), Y(z) + (right ? 0 : (z > 150 ? 12 : 0)), 10.5, C.text, { shadow: true, align: right ? 'left' : 'center' });
  }
  for (const n of plan.NOTES) {
    g.save(); g.translate(X(n.at[0]), Y(n.at[1])); if (n.rot) g.rotate(n.rot);
    text(n.text, 0, 0, n.size || (n.small ? 10 : 11.5), n.color || C.text, { shadow: !n.dark, align: n.align || (n.alignRight ? 'right' : 'center') });
    g.restore();
  }
  // Height tags on the raised floors.
  for (const e of plan.ELEVATED || []) {
    const [x, y, w, h] = rect(e.rect), tag = `${e.label ? e.label + ' ' : ''}+${String(e.h).replace('.', ',')}`;
    if (e.tagAt) { text(tag, X(e.tagAt[0]), Y(e.tagAt[1]), 9.5, STEEL.text, { shadow: true }); continue; }
    if (w >= h) {
      const inside = h >= 13;
      text(tag, x + w / 2, inside ? y + h / 2 : y - 6, 9.5, STEEL.text, { shadow: true });
    } else {
      g.save(); g.translate(x + w / 2 + (w >= 13 ? 0 : -7), y + h / 2); g.rotate(-Math.PI / 2);
      text(tag, 0, 0, 9.5, STEEL.text, { shadow: true }); g.restore();
    }
  }
  // Room numbers in the back rooms (a dark disc with the number), over the mezzanine hatching.
  for (const i of items.filter((i) => i.parts)) for (const p of i.parts.filter((p) => p.no)) {
    const [nx, nz] = p.noAt || [(p.x0 + p.x1) / 2, p.z0 + 1.5], cx = X(nx), cy = Y(nz);
    g.fillStyle = '#1e1d1a'; g.beginPath(); g.arc(cx, cy, 7.5, 0, Math.PI * 2); g.fill();
    text(p.no, cx, cy + 0.5, 10, '#f1efe6');
  }
  for (const f of plan.FIRE_WALLS || []) if (f.label) text(f.label, X((f.pts[0][0] + f.pts[1][0]) / 2), Y(f.pts[0][1]) + 10, 10, '#ff9a80', { shadow: true });
  for (const tu of plan.UNDER?.tunnels || []) {
    const r = tu.rect, alongZ = r.z1 - r.z0 > r.x1 - r.x0;
    g.save(); g.translate(X(alongZ ? r.x1 + 1 : (r.x0 + r.x1) / 2), Y(alongZ ? r.z0 + 6 : r.z1 + 1)); if (alongZ) g.rotate(-Math.PI / 2);
    text(tu.label, 0, 0, 10, UNDERGROUND.text, { shadow: true }); g.restore();
  }
  boxes.on = false;
  // Labels that cover each other (worse than a pixel or two) are reported in the panel.
  const labelBad = [];
  for (let a = 0; a < boxes.length; a++) for (let b = a + 1; b < boxes.length; b++) {
    const A = boxes[a], B = boxes[b];
    if (Math.min(A.x1, B.x1) - Math.max(A.x0, B.x0) > 2 && Math.min(A.y1, B.y1) - Math.max(A.y0, B.y0) > 2) labelBad.push({ group: 'napisy', msg: `napisy nachodzą na siebie: „${A.str}” i „${B.str}”` });
  }
  // Axis numbers (metres, as in the game).
  for (let x = -80; x <= 80; x += 20) text(String(x), X(x), H - 8, 10, 'rgba(255,255,255,0.45)', { bold: false });
  for (let z = -20; z <= 140; z += 20) text(String(z), 4, Y(z), 10, 'rgba(255,255,255,0.45)', { bold: false, align: 'left' });
  g.restore();

  const all = { bad: [...checks.bad, ...labelBad], done: [...checks.done, 'napisy na mapie nie nachodzą na siebie'] };
  drawPanel(g, W, H, plan, all, text);
  return labelBad;
}

function drawPanel(g, W, H, plan, checks, text) {
  let x0 = W;
  const pad = 18;
  g.fillStyle = C.panel; g.fillRect(x0, 0, PANEL, H);
  g.strokeStyle = '#3a3c34'; g.lineWidth = 2; g.beginPath(); g.moveTo(x0 + 1, 0); g.lineTo(x0 + 1, H); g.stroke();
  let y = 30;
  const left = (str, px, color, bold = true) => { text(str, x0 + pad, y, px, color, { align: 'left', bold }); y += px * 1.45; };
  left('Depo – plan nr 6', 24, '#ffffff');
  left('wersja generowana z danych (tools/depot-plan.html)', 12, '#b9bca6', false);
  left('osie jak w grze: x na wschód, z na północ · siatka 10 m', 12, '#b9bca6', false);
  y += 4;
  // Scale bar and north arrow.
  g.fillStyle = '#c9c6b8'; g.strokeStyle = '#c9c6b8'; g.lineWidth = 1;
  for (let k = 0; k < 5; k++) { g.fillStyle = k % 2 ? '#0d0e0b' : '#c9c6b8'; g.fillRect(x0 + pad + k * 10 * SCALE, y, 10 * SCALE, 6); g.strokeRect(x0 + pad + k * 10 * SCALE, y, 10 * SCALE, 6); }
  text('0', x0 + pad, y + 16, 10, '#c9c6b8', { bold: false }); text('50 m', x0 + pad + 50 * SCALE, y + 16, 10, '#c9c6b8', { bold: false });
  g.fillStyle = '#c9c6b8'; g.beginPath(); g.moveTo(x0 + COL - 40, y - 18); g.lineTo(x0 + COL - 48, y + 4); g.lineTo(x0 + COL - 32, y + 4); g.fill();
  text('N', x0 + COL - 40, y + 16, 12, '#c9c6b8');
  y += 40;

  left('Legenda', 15, '#ffffff');
  const sw = (fill, label, draw) => {
    if (draw) draw(x0 + pad, y - 7); else { g.fillStyle = fill; g.fillRect(x0 + pad, y - 7, 22, 14); g.strokeStyle = '#2a2926'; g.strokeRect(x0 + pad, y - 7, 22, 14); }
    text(label, x0 + pad + 32, y, 12, '#e8e4d6', { align: 'left', bold: false }); y += 19;
  };
  sw(C.old, 'obecny budynek (zostaje / przeniesiony)');
  sw(C.oldObj, 'obecny obiekt (zostaje / przeniesiony)');
  sw(C.new, 'nowy budynek');
  sw(C.hall, 'nowa część zespołu hal');
  sw(C.lot, 'plac, skład, stojaki (niskie)');
  sw(C.road, 'droga (w skali)');
  sw(null, 'tory obecne / nowe', (x, yy) => {
    g.strokeStyle = C.trackOld; g.lineWidth = 2.5; g.beginPath(); g.moveTo(x, yy + 3); g.lineTo(x + 22, yy + 3); g.stroke();
    g.strokeStyle = C.trackNew; g.beginPath(); g.moveTo(x, yy + 11); g.lineTo(x + 22, yy + 11); g.stroke();
  });
  sw(null, 'kozioł oporowy (koniec toru)', (x, yy) => { g.strokeStyle = C.trackNew; g.lineWidth = 2.5; g.beginPath(); g.moveTo(x, yy + 7); g.lineTo(x + 18, yy + 7); g.stroke(); g.strokeStyle = '#f2eee0'; g.lineWidth = 4; g.beginPath(); g.moveTo(x + 18, yy); g.lineTo(x + 18, yy + 14); g.stroke(); });
  sw(null, 'płot, brama (słupki), dziura', (x, yy) => { g.strokeStyle = C.fence; g.setLineDash([7, 4]); g.lineWidth = 1.6; g.beginPath(); g.moveTo(x, yy + 7); g.lineTo(x + 22, yy + 7); g.stroke(); g.setLineDash([]); });
  sw(STEEL.fill, 'antresola, pomost, kładka (+ wysokość podłogi w m)');
  sw(null, 'schody / drabina na wyższy poziom', (x, yy) => { g.fillStyle = '#34383a'; g.fillRect(x, yy, 13, 14); g.strokeStyle = STEEL.edge; g.lineWidth = 1; for (let k = yy + 2.5; k < yy + 14; k += 2.5) { g.beginPath(); g.moveTo(x, k); g.lineTo(x + 13, k); g.stroke(); } g.beginPath(); g.moveTo(x + 16, yy); g.lineTo(x + 16, yy + 14); g.moveTo(x + 21, yy); g.lineTo(x + 21, yy + 14); for (let k = yy + 2; k < yy + 14; k += 3) { g.moveTo(x + 16, k); g.lineTo(x + 21, k); } g.stroke(); });
  sw(null, 'pod ziemią: tunel (−głębokość) i schody w dół', (x, yy) => { g.fillStyle = UNDERGROUND.fill; g.fillRect(x, yy, 22, 14); g.strokeStyle = UNDERGROUND.edge; g.setLineDash([4, 3]); g.lineWidth = 1.5; g.strokeRect(x, yy, 22, 14); g.setLineDash([]); });
  sw(null, 'drzwi, brama / ściana przeciwpożarowa / wagon na torze', (x, yy) => { g.strokeStyle = '#f1efe6'; g.lineWidth = 3; g.beginPath(); g.moveTo(x, yy + 3); g.lineTo(x + 4, yy + 3); g.stroke(); g.strokeStyle = '#e6e0cc'; g.lineWidth = 4; g.beginPath(); g.moveTo(x + 6, yy + 3); g.lineTo(x + 10, yy + 3); g.stroke(); g.strokeStyle = FIRE; g.lineWidth = 4; g.beginPath(); g.moveTo(x, yy + 11); g.lineTo(x + 22, yy + 11); g.stroke(); g.fillStyle = '#4a3a2c'; g.fillRect(x + 11, yy, 11, 6); });
  sw(null, 'rury: ciepłociąg / sprężone powietrze / olej', (x, yy) => { g.setLineDash([2, 4]); g.lineWidth = 2; for (const [c, o] of [['#d9c27a', 2], ['#9fc0c9', 7], ['#ffb86a', 12]]) { g.strokeStyle = c; g.beginPath(); g.moveTo(x, yy + o); g.lineTo(x + 22, yy + o); g.stroke(); } g.setLineDash([]); });
  y += 10;

  const { bad, done } = checks;
  left(bad.length ? `Sprawdzenie automatyczne: ${bad.length} problemów` : 'Sprawdzone automatycznie: wszystko OK', 15, bad.length ? '#ff7a6a' : '#9fd08a');
  const wrap = (str, px, color, indent = 0) => {
    g.font = `${px}px "DejaVu Sans", Arial, sans-serif`;
    const words = str.split(' '); let line = '';
    for (const w of words) {
      const t = line ? `${line} ${w}` : w;
      if (g.measureText(t).width > COL - pad * 2 - indent) { text(line, x0 + pad + indent, y, px, color, { align: 'left', bold: false }); y += px * 1.35; line = w; } else line = t;
    }
    if (line) { text(line, x0 + pad + indent, y, px, color, { align: 'left', bold: false }); y += px * 1.35; }
  };
  for (const b of bad.slice(0, 14)) wrap(`✗ ${b.msg}`, 12, '#ff9a8a', 0);
  for (const d of done) wrap(`✓ ${d}`, 12, '#c7dcb8', 0);
  y += 10;
  if (plan.ROOMS) {
    left('Zaplecze między halami (numery na mapie)', 15, '#ffffff');
    wrap(plan.ROOMS.map((r, k) => `${k + 1} ${r}`).join(' · '), 12, '#e8e4d6');
    y += 8;
  }
  left('Do etapu w grze', 15, '#ffffff');
  for (const l of plan.GAME_NOTES) { wrap(`• ${l}`, 12, '#d9c27a'); y += 2; }

  // Second column.
  x0 = W + COL; y = 30;
  g.strokeStyle = '#2a2c25'; g.lineWidth = 1; g.beginPath(); g.moveTo(x0 + 0.5, 16); g.lineTo(x0 + 0.5, H - 16); g.stroke();
  left(plan.CHANGES_TITLE || 'Zmiany względem szkicu z PR #367', 15, '#ffffff');
  for (const l of plan.CHANGES) { wrap(`• ${l}`, 12, '#e8e4d6'); y += 2; }
  y += 8;
  left('Poziomy: antresole, pomosty, kładki', 15, '#ffffff');
  for (const l of plan.VERTICAL || []) { wrap(`• ${l}`, 12, '#cfe3ec'); y += 2; }
  y += 8;
  left('Ciągi logistyczne', 15, '#ffffff');
  for (const l of plan.LOGISTICS) { wrap(`• ${l}`, 12, '#e8e4d6'); y += 2; }
}
