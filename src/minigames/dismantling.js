// Electronics dismantling minigame: a top-down circuit board on a 2D screen over the 3D game.
//   1. SCREWS  click the screws in the numbered order. A wrong one gets stripped (small yield loss).
//   2. DESOLDER hold the mouse on a chip; the heat bar fills. Let go in the green zone and the chip
//              comes off. Too early = still stuck (try again). Too long = the board burns, parts lost.
//   3. SORT    drag the loose parts into the 5 bins. A part in the wrong bin becomes "mixed scrap".
// Speed also matters a little (see DISMANTLING.par in src/data/minigames.js).
//
//   openDismantlingMinigame({ itemId }) -> Promise<{ quality, yields } | null>
//   quality: 0..1 (how much of the perfect value you got, before the tool's own losses),
//   yields:  metal id -> kg, ready for addMetal() (gold, palladium, silver, aluminium, copper_burnt, steel).
//   null = cancelled (Esc): nothing is used up.
import { DISMANTLING as D } from '../data/minigames.js';
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { UPGRADES } from '../data/upgrades.js';
import { effectsOf } from '../cellar/upgrades.js';
import { dismantleSfx } from './dismantlingSounds.js';

const W = 640, H = 380;
const BX = 20, BY = 44, BW = 440, BH = 290;           // the board
const SCREW_SLOTS = [[20, 20], [220, 16], [420, 20], [20, 270], [220, 274], [420, 270], [20, 145], [420, 145]];
const CHIP_SLOTS = [[60, 50, 90, 56], [190, 46, 70, 70], [300, 60, 100, 50], [70, 170, 100, 60], [200, 175, 60, 60], [290, 170, 110, 70]];
const BIN_Y = 268, BIN_W = 108, BIN_H = 90;
const BINS = [
  { id: 'gold', label: ['ZŁOTE', 'piny'] },
  { id: 'palladium', label: ['PALLAD', 'kondensatory'] },
  { id: 'silver', label: ['SREBRO', 'styki przekaźn.'] },
  { id: 'aluminium', label: ['ALUMINIUM', 'radiatory'] },
  { id: 'trash', label: ['ŚMIECI', 'plastik'] },
];
// Moodboard colours (+ PCB green #3d5a3a, added to the palette table in this PR)
const C = { text: '#e8dfc8', copper: '#c87533', good: '#9fdc7a', warm: '#ffe3a8', rust: '#8a4a35', brass: '#e0b25a',
  grey: '#8f8d84', dark: '#14160f', panel: '#2b2d27', moss: '#8a9174', pcb: '#3d5a3a', pcbDark: '#2f4a2e' };

let active = null; // only one minigame at a time

export function openDismantlingMinigame({ itemId }) {
  if (active || !ITEMS[itemId]?.yields) return Promise.resolve(null);
  return new Promise((resolve) => { active = createGame(itemId, resolve); });
}

// Closes the minigame from outside (e.g. the player left the cellar). Resolves as cancelled.
export function cancelDismantlingMinigame() {
  active?.finish(null);
}

// What a perfect dismantle gives, as metal id -> kg.
export function perfectYields(itemId) {
  const { grams, kg } = ITEMS[itemId].yields;
  const out = {};
  for (const [m, g] of Object.entries(grams)) if (g > 0) out[m] = g / 1000;
  for (const [m, amount] of Object.entries(kg)) if (amount > 0) out[m === 'copper' ? 'copper_burnt' : m] = amount;
  return out;
}

// The electronics bench level: level 1 is a screwdriver (loses some metal). The Cellar's upgrade
// (#90) can add effects { yieldMult, minigame: { zoneMult, heatMult } } to data/upgrades.js.
export function toolEffects() {
  const fx = UPGRADES.electronicsBench ? effectsOf('electronicsBench') : {};
  return { yieldMult: fx.yieldMult ?? D.baseYieldMult, zoneMult: fx.minigame?.zoneMult ?? 1, heatMult: fx.minigame?.heatMult ?? 1 };
}

const shuffle = (a) => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const valueOf = (metals) => Object.entries(metals).reduce((s, [m, kg]) => s + kg * METALS[m].pricePerKg, 0);

function createGame(itemId, resolve) {
  const cfg = { ...D.default, ...D.byItem[itemId] };
  const tool = toolEffects();
  const perfect = perfectYields(itemId);
  const mid = (D.heatZone[0] + D.heatZone[1]) / 2, halfZone = ((D.heatZone[1] - D.heatZone[0]) / 2) * tool.zoneMult;
  const zone = [Math.max(0.05, mid - halfZone), Math.min(0.95, mid + halfZone)];

  // Screws: random spots, random click order.
  const orders = shuffle([...Array(cfg.screws).keys()]);
  const screws = shuffle([...SCREW_SLOTS]).slice(0, cfg.screws).map(([x, y], i) => ({ x: BX + x, y: BY + y, order: orders[i], state: 'in' }));
  // Chips: each hides a share of the parts. Parts: every precious/aluminium metal split into pieces + plastic trash.
  const chips = shuffle([...CHIP_SLOTS]).slice(0, cfg.chips).map(([x, y, w, h]) => ({ x: BX + x, y: BY + y, w, h, state: 'on', parts: [], heatSeconds: cfg.heatSeconds * (0.85 + (w * h) / 9000) }));
  const allParts = [];
  for (const bin of BINS) {
    const total = perfect[bin.id] ?? 0;
    if (bin.id !== 'trash' && total <= 0) continue;
    const n = Math.max(bin.id === 'trash' ? 0 : 1, cfg.parts[bin.id] ?? 1);
    for (let i = 0; i < n; i++) allParts.push({ type: bin.id, kg: total / n, x: 0, y: 0, state: 'hidden' }); // hidden | tray | sorted | burnt
  }
  shuffle(allParts).forEach((p, i) => chips[i % chips.length].parts.push(p));
  const traceLines = chips.map((c) => [c.x + c.w / 2, c.y + c.h / 2]);

  const root = buildDom();
  const canvas = root.querySelector('canvas');
  const ctx = canvas.getContext('2d');
  document.body.appendChild(root);
  document.exitPointerLock?.(); // give the mouse back

  let phase = 'screws', phaseAt = 0, strips = 0, heating = null, heat = 0, hissTimer = 0;
  let pointer = { x: 0, y: 0 }, drag = null, msg = '', msgUntil = 0, verdict = null, ended = false;
  const binFlash = {};
  const started = performance.now();
  let last = started, raf = 0, now = started;

  const toCanvas = (e) => {
    const r = canvas.getBoundingClientRect();
    pointer = { x: (e.clientX - r.left) * (W / r.width), y: (e.clientY - r.top) * (H / r.height) };
  };
  const say = (text) => { msg = text; msgUntil = now + 1600; };

  // While open, nothing reaches the 3D game: keys and mouse are caught here first.
  const swallow = (e) => e.stopImmediatePropagation();
  const onKey = (e) => { if (e.code === 'Escape' && e.type === 'keydown') finish(null); swallow(e); };
  const onMouse = (e) => {
    if (e.type === 'mousemove') toCanvas(e);
    else if (e.type === 'mousedown' && e.button === 0) { toCanvas(e); press(); }
    else if (e.type === 'mouseup' && e.button === 0) { toCanvas(e); release(); }
    swallow(e);
  };
  const onBlur = () => { heating = null; heat = 0; drag = null; };
  const noMenu = (e) => e.preventDefault();
  const events = [
    ...['keydown', 'keyup'].map((t) => [t, onKey]),
    ...['mousedown', 'mouseup', 'mousemove'].map((t) => [t, onMouse]),
    ['blur', onBlur], ['contextmenu', noMenu],
  ];
  for (const [t, f] of events) window.addEventListener(t, f, true);

  function press() {
    if (ended) return;
    const { x, y } = pointer;
    if (phase === 'screws') {
      const s = screws.find((q) => q.state === 'in' && Math.hypot(q.x - x, q.y - y) < 14);
      if (!s) return;
      const next = Math.min(...screws.filter((q) => q.state === 'in').map((q) => q.order));
      if (s.order === next) { s.state = 'out'; dismantleSfx('squeak'); }
      else { s.state = 'stripped'; strips++; dismantleSfx('squeak', { rate: 0.6, volume: 0.8 }); say('ŚRUBA ZERWANA! Zła kolejność.'); }
      if (screws.every((q) => q.state !== 'in')) nextPhase('chips');
    } else if (phase === 'chips') {
      const c = chips.find((q) => q.state === 'on' && x >= q.x && x <= q.x + q.w && y >= q.y && y <= q.y + q.h);
      if (c) { heating = c; heat = 0; hissTimer = 0; }
    } else if (phase === 'sort') {
      const p = [...allParts].reverse().find((q) => q.state === 'tray' && Math.hypot(q.x - x, q.y - y) < 18);
      if (p) drag = p;
    }
  }

  function release() {
    if (phase === 'chips' && heating) {
      const c = heating;
      heating = null;
      if (heat >= zone[0] && heat <= zone[1]) {
        c.state = 'off';
        c.parts.forEach(dropToTray);
        dismantleSfx('clink', { volume: 0.5, rate: 0.8 });
        say('Układ zdjęty!');
      } else say('Za zimno: lut jeszcze trzyma. Spróbuj dłużej.');
      heat = 0;
      checkChips();
    } else if (phase === 'sort' && drag) {
      const p = drag;
      drag = null;
      const bi = BINS.findIndex((_, i) => pointer.x >= 20 + i * 118 && pointer.x <= 20 + i * 118 + BIN_W && pointer.y >= BIN_Y && pointer.y <= BIN_Y + BIN_H);
      if (bi < 0) return; // dropped on the table: stays there
      const ok = BINS[bi].id === p.type;
      p.state = 'sorted';
      p.ok = ok;
      binFlash[bi] = { until: now + 450, ok };
      dismantleSfx('clink', ok ? {} : { rate: 0.6, volume: 0.35 });
      if (!ok) say('Wymieszane! To tylko mieszany złom.');
      if (allParts.every((q) => q.state !== 'tray' && q.state !== 'hidden')) complete();
    }
  }

  // Loose parts land on the table at random free-ish spots.
  function dropToTray(p) {
    for (let tries = 0; tries < 30; tries++) {
      p.x = 50 + Math.random() * (W - 100);
      p.y = 78 + Math.random() * 150;
      if (!allParts.some((q) => q !== p && q.state === 'tray' && Math.hypot(q.x - p.x, q.y - p.y) < 40)) break;
    }
    p.state = 'tray';
  }

  function checkChips() {
    if (chips.some((c) => c.state === 'on')) return;
    if (allParts.some((p) => p.state === 'tray')) nextPhase('sort');
    else complete(); // everything burnt
  }

  function nextPhase(name) { phase = name; phaseAt = now; }

  function tick(t) {
    now = t;
    const dt = Math.min(0.05, (t - last) / 1000);
    last = t;
    if (phase === 'screws' && screws.every((q) => q.state !== 'in')) nextPhase('chips');
    if (phase === 'chips' && heating) {
      heat += dt / (heating.heatSeconds / tool.heatMult);
      hissTimer -= dt;
      if (hissTimer <= 0) { dismantleSfx('hiss', { volume: 0.3 + heat * 0.4 }); hissTimer = 0.45; }
      if (heat >= 1) {
        const c = heating;
        c.state = 'burnt';
        c.parts.forEach((p) => { p.state = 'burnt'; });
        heating = null; heat = 0;
        dismantleSfx('crackle', { volume: 0.7 });
        say('SPALONE! Część płyty przepadła.');
        checkChips();
      }
    }
    draw();
    raf = requestAnimationFrame(tick);
  }

  function complete() {
    if (ended) return;
    ended = true;
    phase = 'done';
    const seconds = (now - started) / 1000;
    // Raw: what the board gave, counting wrong bins, burnt chips and stripped screws.
    const raw = {};
    const add = (m, kg) => { raw[m] = (raw[m] ?? 0) + kg; };
    const frame = Math.max(D.minScrewMult, 1 - strips * D.screwLoss);
    for (const m of ['copper_burnt', 'steel']) if (perfect[m]) add(m, perfect[m]);
    for (const p of allParts) {
      if (p.state !== 'sorted' || p.type === 'trash') continue;
      if (p.ok) add(p.type, p.kg);
      else add('steel', Math.max(D.mixedKgPerPart, p.kg * D.mixedShare));
    }
    for (const m of Object.keys(raw)) raw[m] *= frame;
    const quality = Math.max(0, Math.min(1, valueOf(raw) / valueOf(perfect)));
    // Speed: at par it is neutral; faster up to +speedBonus, slower down to -speedBonus.
    const speed = 1 + D.speedBonus * Math.max(-1, Math.min(1, (cfg.par - seconds) / cfg.par));
    const yields = {};
    for (const [m, kg] of Object.entries(raw)) yields[m] = Math.round(kg * speed * tool.yieldMult * 1e6) / 1e6;
    verdict = { quality, yields, seconds };
    setTimeout(() => finish(verdict), 2600); // a moment to read the result
  }

  function finish(result) {
    if (active !== game) return; // already closed
    active = null;
    cancelAnimationFrame(raf);
    for (const [t, f] of events) window.removeEventListener(t, f, true);
    root.remove();
    // After playing, take the mouse back so you can look around again (not possible after Esc).
    if (result) {
      try { document.body.requestPointerLock?.()?.catch?.(() => {}); } catch { /* click to play instead */ }
    }
    resolve(result);
  }

  // ---------- drawing ----------
  function drawBoard() {
    ctx.fillStyle = C.pcb; ctx.fillRect(BX, BY, BW, BH);
    ctx.strokeStyle = C.pcbDark; ctx.lineWidth = 3; ctx.strokeRect(BX + 1.5, BY + 1.5, BW - 3, BH - 3);
    // copper traces: L-shaped lines joining the chips
    ctx.strokeStyle = C.copper; ctx.globalAlpha = 0.55; ctx.lineWidth = 2;
    ctx.beginPath();
    traceLines.forEach(([x, y], i) => { if (i === 0) ctx.moveTo(x, y); else { ctx.lineTo(traceLines[i - 1][0], y); ctx.lineTo(x, y); } });
    ctx.stroke(); ctx.globalAlpha = 1;
    for (const c of chips) drawChip(c);
    for (const s of screws) drawScrew(s);
  }

  function drawChip(c) {
    if (c.state === 'off') { // empty solder pads
      ctx.fillStyle = C.grey;
      for (let i = 0; i < 6; i++) { ctx.fillRect(c.x + 6 + (i * (c.w - 18)) / 5, c.y + 3, 6, 4); ctx.fillRect(c.x + 6 + (i * (c.w - 18)) / 5, c.y + c.h - 7, 6, 4); }
      return;
    }
    ctx.fillStyle = c.state === 'burnt' ? '#2b2725' : C.dark; ctx.fillRect(c.x, c.y, c.w, c.h);
    ctx.fillStyle = C.grey; // legs, grey solder
    for (let i = 0; i < 6; i++) { ctx.fillRect(c.x + 6 + (i * (c.w - 18)) / 5, c.y - 3, 6, 4); ctx.fillRect(c.x + 6 + (i * (c.w - 18)) / 5, c.y + c.h - 1, 6, 4); }
    if (c.state === 'burnt') { ctx.fillStyle = C.rust; ctx.fillRect(c.x + 8, c.y + 8, c.w - 16, 5); return; }
    ctx.strokeStyle = C.panel; ctx.lineWidth = 1; ctx.strokeRect(c.x + 0.5, c.y + 0.5, c.w - 1, c.h - 1);
    ctx.fillStyle = C.panel; ctx.beginPath(); ctx.arc(c.x + 9, c.y + 9, 3, 0, 7); ctx.fill();
    if (heating === c) { ctx.fillStyle = C.warm; ctx.globalAlpha = Math.min(0.75, heat * 0.8); ctx.fillRect(c.x, c.y, c.w, c.h); ctx.globalAlpha = 1; }
    else if (phase === 'chips') { ctx.strokeStyle = C.warm; ctx.globalAlpha = 0.5; ctx.setLineDash([4, 4]); ctx.strokeRect(c.x - 4, c.y - 6, c.w + 8, c.h + 12); ctx.setLineDash([]); ctx.globalAlpha = 1; }
  }

  function drawScrew(s) {
    if (s.state !== 'in') {
      ctx.fillStyle = C.dark; ctx.beginPath(); ctx.arc(s.x, s.y, 7, 0, 7); ctx.fill();
      if (s.state === 'stripped') { ctx.fillStyle = C.rust; ctx.beginPath(); ctx.arc(s.x, s.y, 4, 0, 7); ctx.fill(); }
      return;
    }
    ctx.fillStyle = C.grey; ctx.beginPath(); ctx.arc(s.x, s.y, 9, 0, 7); ctx.fill();
    ctx.strokeStyle = C.dark; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(s.x - 6, s.y - 1); ctx.lineTo(s.x + 6, s.y + 2); ctx.stroke();
    if (phase === 'screws') {
      ctx.fillStyle = C.warm; ctx.font = 'bold 14px monospace'; ctx.textAlign = 'center';
      ctx.fillText(String(s.order + 1), s.x, s.y - 14);
    }
  }

  function drawHeatBar() {
    const x = 520, y = 70, w = 34, h = 230, py = (v) => y + h - v * h;
    ctx.fillStyle = C.panel; ctx.fillRect(x, y, w, h);
    ctx.fillStyle = C.rust; ctx.fillRect(x, y, w, py(zone[1]) - y);
    ctx.fillStyle = C.good; ctx.fillRect(x, py(zone[1]), w, py(zone[0]) - py(zone[1]));
    ctx.strokeStyle = C.grey; ctx.lineWidth = 1; ctx.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
    ctx.fillStyle = heating ? C.warm : C.grey; ctx.fillRect(x - 6, py(heat) - 2, w + 12, 4);
    ctx.fillStyle = C.grey; ctx.font = '11px monospace'; ctx.textAlign = 'center';
    ctx.fillText('SPALONE', x + w / 2, y - 6); ctx.fillText('ZA ZIMNO', x + w / 2, y + h + 14);
    ctx.fillText('lut', x + w / 2, y + h + 28);
  }

  function drawSort() {
    ctx.fillStyle = C.panel; ctx.fillRect(10, 40, W - 20, 216);
    ctx.strokeStyle = C.grey; ctx.lineWidth = 1; ctx.strokeRect(10.5, 40.5, W - 21, 215);
    BINS.forEach((b, i) => {
      const x = 20 + i * 118, f = binFlash[i] && binFlash[i].until > now ? binFlash[i] : null;
      ctx.fillStyle = f ? (f.ok ? C.good : C.rust) : C.dark; ctx.globalAlpha = f ? 0.55 : 1; ctx.fillRect(x, BIN_Y, BIN_W, BIN_H); ctx.globalAlpha = 1;
      ctx.strokeStyle = drag && pointer.x >= x && pointer.x <= x + BIN_W && pointer.y >= BIN_Y ? C.warm : C.grey;
      ctx.lineWidth = 2; ctx.strokeRect(x, BIN_Y, BIN_W, BIN_H);
      drawPart(b.id, x + BIN_W / 2, BIN_Y + 28, 1.1);
      ctx.fillStyle = C.text; ctx.font = 'bold 11px monospace'; ctx.textAlign = 'center';
      ctx.fillText(b.label[0], x + BIN_W / 2, BIN_Y + 62);
      ctx.fillStyle = C.grey; ctx.font = '10px monospace'; ctx.fillText(b.label[1], x + BIN_W / 2, BIN_Y + 76);
    });
    for (const p of allParts) if (p.state === 'tray' && p !== drag) drawPart(p.type, p.x, p.y, 1.3);
    if (drag) drawPart(drag.type, pointer.x, pointer.y, 1.5);
  }

  function drawPart(type, x, y, s) {
    ctx.save(); ctx.translate(x, y); ctx.scale(s, s);
    if (type === 'gold') { // brass pins in a dark strip
      ctx.fillStyle = C.dark; ctx.fillRect(-12, -2, 24, 6);
      ctx.fillStyle = C.brass; for (const i of [-8, 0, 8]) ctx.fillRect(i - 1.5, -11, 3, 22);
    } else if (type === 'palladium') { // cream ceramic capacitor on two legs
      ctx.fillStyle = C.grey; ctx.fillRect(-5, 4, 2, 9); ctx.fillRect(3, 4, 2, 9);
      ctx.fillStyle = C.text; ctx.beginPath(); ctx.arc(0, -2, 9, 0, 7); ctx.fill();
      ctx.fillStyle = C.rust; ctx.fillRect(-4, -4, 8, 3);
    } else if (type === 'silver') { // grey relay contact: square with two rivets
      ctx.fillStyle = C.grey; ctx.fillRect(-10, -8, 20, 16);
      ctx.fillStyle = C.dark; ctx.beginPath(); ctx.arc(-5, 0, 2.5, 0, 7); ctx.moveTo(7.5, 0); ctx.arc(5, 0, 2.5, 0, 7); ctx.fill();
      ctx.strokeStyle = C.text; ctx.lineWidth = 1; ctx.strokeRect(-9.5, -7.5, 19, 15);
    } else if (type === 'aluminium') { // moss-grey heatsink comb
      ctx.fillStyle = C.moss; ctx.fillRect(-11, 4, 22, 5);
      for (const i of [-9, -3, 3, 9]) ctx.fillRect(i - 1.5, -10, 3, 15);
    } else { // plastic trash: a dark blob with a rust edge
      ctx.fillStyle = C.dark; ctx.strokeStyle = C.rust; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(-10, 4); ctx.lineTo(-6, -8); ctx.lineTo(4, -9); ctx.lineTo(11, 0); ctx.lineTo(5, 9); ctx.closePath(); ctx.fill(); ctx.stroke();
    }
    ctx.restore();
  }

  function draw() {
    ctx.clearRect(0, 0, W, H);
    ctx.textAlign = 'left';
    const titles = { screws: '1/3  ŚRUBY: klikaj po kolei 1, 2, 3...', chips: '2/3  ODLUTOWANIE: przytrzymaj układ, puść w zielonym', sort: '3/3  SORTOWANIE: przeciągnij części do skrzynek', done: 'GOTOWE' };
    ctx.font = 'bold 14px monospace'; ctx.fillStyle = C.text; ctx.fillText(titles[phase], 20, 24);
    if (phase === 'screws' || phase === 'chips') {
      drawBoard();
      if (phase === 'chips') drawHeatBar();
    } else if (phase === 'sort') drawSort();
    else drawResult();
    if (msg && now < msgUntil) {
      ctx.font = 'bold 14px monospace'; ctx.textAlign = 'center';
      ctx.fillStyle = /ZERWANA|SPALONE|Wymieszane/.test(msg) ? '#ff8a6a' : C.warm; // lighter red: rust is hard to read on dark
      ctx.fillText(msg, phase === 'chips' ? BX + BW / 2 : W / 2, phase === 'sort' ? 262 : H - 14);
      ctx.textAlign = 'left';
    }
  }

  function drawResult() {
    ctx.fillStyle = C.panel; ctx.fillRect(10, 40, W - 20, 330);
    if (!verdict) return;
    const q = verdict.quality;
    ctx.textAlign = 'center';
    ctx.font = 'bold 22px monospace';
    ctx.fillStyle = q > 0.8 ? C.good : q > 0.5 ? C.warm : '#ff8a6a';
    ctx.fillText(q > 0.8 ? 'CZYSTA ROBOTA!' : q > 0.5 ? 'CAŁKIEM NIEŹLE' : 'POPSUTE...', W / 2, 90);
    ctx.font = '15px monospace'; ctx.fillStyle = C.text;
    ctx.fillText(`Jakość ${Math.round(q * 100)}%   Czas ${Math.round(verdict.seconds)} s`, W / 2, 125);
    const lines = Object.entries(verdict.yields).map(([m, kg]) => (['gold', 'palladium', 'silver'].includes(m) ? `${(kg * 1000).toFixed(1)} g` : `${kg.toFixed(2)} kg`) + ' ' + METALS[m].name);
    lines.forEach((l, i) => ctx.fillText(l, W / 2, 165 + i * 24));
    ctx.textAlign = 'left';
  }

  const game = { finish };
  raf = requestAnimationFrame(tick);
  return game;
}

function buildDom() {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:30;display:flex;align-items:center;justify-content:center;' +
    'background:rgba(20,22,15,.82);font:14px monospace;color:#e8dfc8;user-select:none;cursor:crosshair;';
  root.innerHTML = `
    <div style="width:min(660px,96vw);background:#2b2d27;border:2px solid #8f8d84;border-radius:6px;padding:14px 16px;box-shadow:0 0 30px #000">
      <div style="font:bold 18px monospace;letter-spacing:2px;color:#c87533">ROZBIERZ ELEKTRONIKĘ</div>
      <canvas width="${W}" height="${H}" style="display:block;width:100%;height:auto;background:#14160f;margin:8px 0;border:1px solid #8f8d84"></canvas>
      <div style="opacity:.85">Śruby po kolei, lutownica nie dłużej niż trzeba, części do właściwych skrzynek.<br>
        Szybciej = trochę więcej metalu.</div>
      <div style="opacity:.65;margin-top:6px">Esc – anuluj (nic się nie zużyje)</div>
    </div>`;
  return root;
}
