// The inventory screen on a raid (I or Tab): your backpack drawn on the left,
// bulging as it fills; on the right an RPG-style grid where every piece takes
// as many squares as it is big, your tools as equipment slots, and details for
// the piece you pick, with a button to drop it on the floor.
// The grid is only for show: the WEIGHT is still the one limit of the bag.
import { ITEMS } from '../data/items.js';
import { PLAYER } from '../data/player.js';
import { TOOLS } from '../data/tools.js';
import { SCRAP, rawScrapValue } from '../data/scrap.js';
import { INVENTORY as INV, sizeOf } from '../data/inventory.js';
import { COLORS, FONT } from '../ui/menuKit.js';
import { openPanel, closePanel } from '../ui/uiLock.js';
import { describeCore } from './inspect.js';
import { hasTool } from './tools.js';
import { drawIcon, drawTool, drawBackpack } from './inventoryIcons.js';
import { FILTERS } from '../data/flashlight.js';
import { currentLamp, ownsFilter, currentFilterId, useFilter } from './lightGear.js';
import { CONTROLS } from '../data/controls.js';

// bag: from bag.js. onDrop(itemId): put that piece back into the world in front of you.
export function createInventory({ bag, onDrop }) {
  const ui = buildScreen();
  let isOpen = false;
  let layout = [];      // [{ index, id, x, y, w, h }] in grid squares
  let selected = -1;    // index into bag.pieces
  let hovered = -1;

  // While the screen is open, keys don't reach the game (no walking behind it).
  const onKey = (e) => {
    if (!isOpen) return;
    if (e.type === 'keydown' && ['Escape', 'KeyI', 'Tab'].includes(e.code)) {
      e.preventDefault();
      close();
    }
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', onKey, true);
  window.addEventListener('keyup', onKey, true);
  bag.onChange(() => { if (isOpen) render(); });

  ui.grid.addEventListener('mousemove', (e) => {
    const i = pieceAt(e);
    if (i !== hovered) { hovered = i; render(); }
  });
  ui.grid.addEventListener('mouseleave', () => { hovered = -1; render(); });
  ui.grid.addEventListener('click', (e) => {
    const i = pieceAt(e);
    selected = i === selected ? -1 : i;
    render();
  });
  ui.drop.addEventListener('click', () => {
    if (selected < 0) return;
    const index = selected;
    selected = -1; // before removing: the bag redraws this screen straight away
    onDrop(bag.removeAt(index));
  });
  ui.close.addEventListener('click', () => close());

  function pieceAt(e) {
    const r = ui.grid.getBoundingClientRect();
    const cx = (e.clientX - r.left) / INV.cellPx, cy = (e.clientY - r.top) / INV.cellPx;
    const hit = layout.find((p) => cx >= p.x && cx < p.x + p.w && cy >= p.y && cy < p.y + p.h);
    return hit ? hit.index : -1;
  }

  function open() {
    if (isOpen) return;
    isOpen = true;
    selected = -1;
    hovered = -1;
    openPanel('inventory'); // the panel takes the mouse (no pause screen)
    ui.root.style.display = 'flex';
    render();
  }

  function close() {
    if (!isOpen) return;
    isOpen = false;
    ui.root.style.display = 'none';
    closePanel('inventory'); // straight back into the raid, no pause screen in between
  }

  function render() {
    const pieces = bag.pieces;
    if (selected >= pieces.length) selected = -1;
    const { placed, rows } = pack(pieces);
    layout = placed;

    // Left: the backpack and its numbers.
    const kg = bag.weight(), max = PLAYER.bagCapacityKg, fill = kg / max;
    drawBackpack(ui.packCtx, ui.pack.width, ui.pack.height, fill, [...pieces].reverse());
    ui.kg.textContent = `${fmt(kg)} / ${fmt(max)} kg`;
    ui.bar.style.width = `${Math.min(1, fill) * 100}%`;
    ui.bar.style.background = fill >= 1 ? '#d9583b' : fill > 0.75 ? '#e0a03a' : '#9fbf6a';
    ui.stats.innerHTML = statsHtml(pieces);

    // Right: the grid.
    const c = INV.cellPx;
    ui.grid.width = INV.cols * c;
    ui.grid.height = rows * c;
    const g = ui.gridCtx;
    g.fillStyle = COLORS.inset;
    g.fillRect(0, 0, ui.grid.width, ui.grid.height);
    g.strokeStyle = '#3a342a';
    g.lineWidth = 1;
    for (let x = 0; x <= INV.cols; x++) { g.beginPath(); g.moveTo(x * c + 0.5, 0); g.lineTo(x * c + 0.5, rows * c); g.stroke(); }
    for (let y = 0; y <= rows; y++) { g.beginPath(); g.moveTo(0, y * c + 0.5); g.lineTo(INV.cols * c, y * c + 0.5); g.stroke(); }
    for (const p of placed) {
      const x = p.x * c + 2, y = p.y * c + 2, w = p.w * c - 4, h = p.h * c - 4;
      g.fillStyle = p.index === selected ? '#4a3f2c' : p.index === hovered ? '#3f382b' : '#35302a';
      g.fillRect(x, y, w, h);
      drawIcon(g, p.id, x + 3, y + 3, w - 6, h - 6);
      g.strokeStyle = p.index === selected ? COLORS.brass : p.index === hovered ? '#8a7a55' : COLORS.wood;
      g.lineWidth = p.index === selected ? 2 : 1;
      g.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
      // Weight in the corner, on a dark tag so it stays readable over the picture.
      const tag = `${fmt(ITEMS[p.id].weightKg)}kg`;
      g.font = 'bold 9px monospace';
      const tw = g.measureText(tag).width + 4;
      g.fillStyle = 'rgba(20,18,14,.8)';
      g.fillRect(x + w - tw - 1, y + h - 12, tw, 11);
      g.fillStyle = COLORS.text;
      g.textAlign = 'right';
      g.fillText(tag, x + w - 3, y + h - 3);
    }
    if (pieces.length === 0) {
      g.fillStyle = 'rgba(232,223,200,.45)';
      g.font = '13px monospace';
      g.textAlign = 'center';
      g.fillText(`Pusto. Podnoś kable klawiszem ${CONTROLS.use.label}.`, ui.grid.width / 2, ui.grid.height / 2);
    }

    // Tools you own, as equipment slots.
    const tg = ui.toolsCtx, s = ui.tools.height;
    tg.clearRect(0, 0, ui.tools.width, s);
    Object.keys(TOOLS).forEach((id, i) => {
      const x = i * (s + 8);
      tg.fillStyle = COLORS.inset;
      tg.fillRect(x, 0, s, s);
      tg.globalAlpha = hasTool(id) ? 1 : 0.18;
      drawTool(tg, id, x, 0, s);
      tg.globalAlpha = 1;
      tg.strokeStyle = hasTool(id) ? COLORS.brass : COLORS.wood;
      tg.strokeRect(x + 0.5, 0.5, s - 1, s - 1);
    });
    ui.toolNames.textContent = Object.entries(TOOLS).filter(([id]) => hasTool(id)).map(([, t]) => t.name).join(' · ') || 'Brak narzędzi (kupisz je w piwnicy).';

    // Your flashlight: which lamp, and swap the bulb/filter you own (sidegrades, bought in the cellar shop).
    ui.light.innerHTML = '';
    const lampLabel = document.createElement('span');
    lampLabel.textContent = `🔦 ${currentLamp().name}:`;
    ui.light.appendChild(lampLabel);
    for (const [id, f] of Object.entries(FILTERS)) {
      if (!ownsFilter(id)) continue;
      const on = currentFilterId() === id;
      const b = document.createElement('button');
      b.textContent = f.name;
      b.title = f.desc;
      b.style.cssText = `padding:3px 8px;cursor:pointer;font:bold 11px monospace;border-radius:3px;
        color:${on ? COLORS.panel : COLORS.text};background:${on ? COLORS.brass : COLORS.inset};
        border:1px solid #${f.color.toString(16).padStart(6, '0')}`;
      b.addEventListener('click', () => { useFilter(id); render(); });
      ui.light.appendChild(b);
    }

    // Details of the piece under the mouse, or the selected one.
    const show = hovered >= 0 ? hovered : selected;
    ui.details.innerHTML = show >= 0 ? detailsHtml(pieces[show]) : '<span style="opacity:.6">Najedź na rzecz, żeby ją obejrzeć. Kliknij, żeby ją wybrać.</span>';
    ui.drop.style.visibility = selected >= 0 ? 'visible' : 'hidden';
    ui.drop.textContent = selected >= 0 ? `Wyrzuć: ${ITEMS[pieces[selected]].name}` : '';
  }

  return { open, close, get isOpen() { return isOpen; } };
}

// Put every piece into the grid: biggest first, each in the first spot it fits.
// The grid grows taller when it runs out of room (weight is the real limit).
function pack(pieces) {
  const order = pieces.map((id, index) => ({ id, index, size: sizeOf(id, ITEMS[id].weightKg) }))
    .sort((a, b) => b.size[0] * b.size[1] - a.size[0] * a.size[1] || a.index - b.index);
  const taken = [];
  const free = (x, y, w, h) => {
    for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) if (taken[j]?.[i]) return false;
    return true;
  };
  const placed = [];
  let rows = INV.minRows;
  for (const p of order) {
    const [w, h] = p.size;
    for (let y = 0; ; y++) {
      let spot = -1;
      for (let x = 0; x + w <= INV.cols; x++) if (free(x, y, w, h)) { spot = x; break; }
      if (spot < 0) continue;
      for (let j = y; j < y + h; j++) for (let i = spot; i < spot + w; i++) (taken[j] ??= [])[i] = true;
      placed.push({ index: p.index, id: p.id, x: spot, y, w, h });
      rows = Math.max(rows, y + h);
      break;
    }
  }
  return { placed, rows };
}

// "What's this?" for one piece.
function detailsHtml(id) {
  const it = ITEMS[id];
  const lines = [`<b style="color:${COLORS.brass}">${it.name}</b> · ${fmt(it.weightKg)} kg`];
  if (it.kind === 'cable') {
    lines.push(describeCore(id));
    const cu = it.contains?.copper ?? 0;
    if (cu) lines.push(`Miedzi w środku: ${fmt(cu)} kg`);
    lines.push('<span style="opacity:.7">W piwnicy: spal w piecu albo obierz na stole.</span>');
  } else if (it.kind === 'electronics') {
    lines.push('Elektronika: srebro, złoto i miedź w środku.');
    lines.push('<span style="opacity:.7">W piwnicy: rozbierz na stole do elektroniki.</span>');
  } else if (it.kind === 'scrap') {
    lines.push(`Złom stalowy: ok. ${fmt(it.weightKg * SCRAP.yield)} kg stali, w skupie ok. ${Math.round(rawScrapValue(id))} rub.`);
    lines.push('<span style="opacity:.7">W piwnicy: przetop na stal albo sprzedaj w skupie.</span>');
  } else {
    lines.push(`Kosztowność: w lombardzie ok. ${it.pawnValue} rub.`);
  }
  return lines.join('<br>');
}

// A few RPG-style numbers about the whole load.
function statsHtml(pieces) {
  const copper = pieces.reduce((kg, id) => kg + (ITEMS[id].contains?.copper ?? 0), 0);
  const valuables = pieces.filter((id) => ITEMS[id].kind === 'valuable').length;
  const electronics = pieces.filter((id) => ITEMS[id].kind === 'electronics').length;
  const slow = Math.round(PLAYER.loadSlow * 100 * Math.min(1, pieces.reduce((kg, id) => kg + ITEMS[id].weightKg, 0) / PLAYER.bagCapacityKg));
  return [
    `Rzeczy: ${pieces.length}`,
    slow > 0 ? `Ciężar spowalnia cię: −${slow}%` : '',
    `Miedź w kablach: ~${fmt(copper)} kg`,
    electronics ? `Elektronika: ${electronics}` : '',
    valuables ? `Kosztowności: ${valuables}` : '',
  ].filter(Boolean).join('<br>');
}

const fmt = (kg) => String(Math.round(kg * 10) / 10);

function buildScreen() {
  const root = document.createElement('div');
  root.style.cssText = `position:fixed;inset:0;z-index:30;display:none;align-items:center;justify-content:center;
    background:rgba(10,10,8,.82);color:${COLORS.text};font:13px/1.5 monospace;user-select:none;`;
  root.innerHTML = `
    <div style="display:flex;flex-direction:column;gap:12px;padding:16px 20px;max-height:94vh;overflow:auto;
      background:${COLORS.panel};border:2px solid ${COLORS.wood};border-radius:6px;box-shadow:0 0 30px #000">
      <div style="display:flex;justify-content:space-between;align-items:baseline;gap:20px">
        <div style="font:bold 20px monospace;letter-spacing:3px;color:${COLORS.brass}">🎒 PLECAK</div>
        <div style="opacity:.6">I / Tab / Esc – zamknij</div>
      </div>
      <div style="display:flex;gap:20px;align-items:flex-start">
        <div style="width:220px;display:flex;flex-direction:column;gap:6px">
          <canvas data-pack width="220" height="270"></canvas>
          <div data-kg style="font:${FONT};text-align:center"></div>
          <div style="height:8px;background:rgba(0,0,0,.5);border:1px solid #6b604c"><div data-bar style="height:100%;width:0"></div></div>
          <div data-stats style="margin-top:6px;opacity:.85"></div>
        </div>
        <div style="display:flex;flex-direction:column;gap:10px">
          <canvas data-grid style="border:1px solid ${COLORS.wood};cursor:pointer"></canvas>
          <div>
            <div style="color:${COLORS.brass};letter-spacing:2px;margin-bottom:4px">NARZĘDZIA</div>
            <canvas data-tools width="${4 * 48}" height="40"></canvas>
            <div data-toolnames style="opacity:.75;font-size:12px"></div>
            <div data-light style="margin-top:6px;display:flex;gap:6px;align-items:center;flex-wrap:wrap;font-size:12px"></div>
          </div>
          <div data-details style="min-height:76px;padding:8px 10px;background:${COLORS.inset};border:1px solid ${COLORS.wood}"></div>
          <div style="display:flex;justify-content:space-between;gap:10px">
            <button data-drop style="padding:6px 12px;cursor:pointer;color:${COLORS.text};background:#3a2a20;border:1px solid #8a4a35;border-radius:3px;font:bold 12px monospace"></button>
            <button data-close style="padding:6px 14px;cursor:pointer;color:${COLORS.panel};background:${COLORS.brass};border:none;border-radius:3px;font:bold 13px monospace;letter-spacing:2px">WRÓĆ</button>
          </div>
        </div>
      </div>
    </div>`;
  document.body.appendChild(root);
  root.addEventListener('click', (e) => e.stopPropagation()); // never fall through to the pause screen
  const q = (k) => root.querySelector(`[data-${k}]`);
  const pack = q('pack'), grid = q('grid'), tools = q('tools');
  return {
    root, pack, grid, tools,
    packCtx: pack.getContext('2d'), gridCtx: grid.getContext('2d'), toolsCtx: tools.getContext('2d'),
    kg: q('kg'), bar: q('bar'), stats: q('stats'), toolNames: q('toolnames'), light: q('light'),
    details: q('details'), drop: q('drop'), close: q('close'),
  };
}
