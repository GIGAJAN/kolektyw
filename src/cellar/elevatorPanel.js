// The build site panel (#88): a 2D screen like the upgrade shop, opened with E at the site.
// Shows the current stage, what it needs (have / missing, progress bars) and "Dołóż" buttons
// that call donate() from src/elevator.js. Donated metal can't be sold again, and the panel says so.
import { ELEVATOR_STAGES } from '../data/elevator.js';
import { METALS } from '../data/metals.js';
import { DONATE_STEP } from '../data/courtyard.js';
import { state } from '../state.js';
import { createInteraction } from '../interact.js';
import { autosave } from '../ui/savedFlash.js';
import { currentStage, stillNeeded, canDonate, donate, stageIndex } from '../elevator.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const fmtNum = (n) => (n >= 10 ? String(Math.round(n)) : String(Math.round(n * 100) / 100)).replace('.', ',');
const unit = (id) => (id === 'money' ? 'rub.' : 'kg');
const label = (id) => (id === 'money' ? 'Pieniądze' : METALS[id]?.name ?? id);
const amount = (id, n) => `${id === 'money' ? Math.round(n).toLocaleString('pl-PL') : fmtNum(n)} ${unit(id)}`;

// hit: the invisible box over the build site. sfx: { clank }.
export function createElevatorPanel(camera, hit, isPlaying, sfx = {}) {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.72);font:14px monospace;color:#e8dfc8;';
  root.innerHTML = `
    <div style="width:min(580px,94vw);max-height:92vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:18px 20px;box-shadow:0 0 30px #000">
      <div style="font:bold 20px monospace;letter-spacing:2px;color:#e0b25a">WINDA KOSMICZNA</div>
      <div data-stage style="margin:6px 0 2px;font-weight:bold;color:#f0d68a"></div>
      <div data-blurb style="opacity:.8;margin-bottom:10px"></div>
      <div data-list></div>
      <div style="margin-top:12px;padding:8px 10px;border:1px dashed #ff8a3c;color:#ff8a3c;font-size:12px">
        Uwaga: to, co dołożysz do windy, zostaje w windzie. Nie da się tego już sprzedać.
      </div>
      <div data-note style="min-height:18px;margin-top:8px"></div>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:10px"></div>
    </div>`;
  document.body.appendChild(root);
  const q = (sel) => root.querySelector(sel);
  const closeBtn = button('Wróć na podwórko (Esc)');
  closeBtn.style.background = '#8a8170';
  q('[data-actions]').appendChild(closeBtn);

  let isOpen = false;

  function render(message = '', good = false) {
    const list = q('[data-list]');
    list.innerHTML = '';
    const stage = currentStage();
    if (!stage) {
      q('[data-stage]').textContent = 'Wszystkie etapy ukończone';
      q('[data-blurb]').textContent = 'Wieża stoi, lina znika we mgle. Kapsuła czeka na podwórku.';
    } else {
      q('[data-stage]').textContent = `Etap ${stageIndex() + 1} z ${ELEVATOR_STAGES.length}: ${stage.name}`;
      q('[data-blurb]').textContent = stage.blurb;
    }
    const missing = stillNeeded();
    for (const [id, need] of Object.entries(stage?.needs ?? {})) {
      const done = state.elevator.donated[id] ?? 0;
      const have = id === 'money' ? state.money : (state.metals[id] ?? 0);
      const row = document.createElement('div');
      row.style.cssText = 'padding:10px 0;border-bottom:1px dashed #5a5040;';
      const pct = Math.min(100, Math.round((done / need) * 100));
      row.innerHTML = `<div style="display:flex;justify-content:space-between"><b>${label(id)}</b>
        <span>${amount(id, done)} / ${amount(id, need)}</span></div>
        <div style="height:10px;background:#14120e;border:1px solid #5a5040;margin:5px 0"><div style="height:100%;width:${pct}%;background:#c87533"></div></div>
        <div style="opacity:.8;font-size:12px">${missing[id] ? `Brakuje: ${amount(id, missing[id])} · ` : 'Komplet. · '}Masz: ${amount(id, have)}</div>`;
      const buttons = document.createElement('div');
      buttons.style.cssText = 'display:flex;gap:8px;justify-content:flex-end;margin-top:6px';
      const step = id === 'money' ? DONATE_STEP.money : DONATE_STEP.metal;
      const can = canDonate(id);
      if (missing[id] > step) buttons.appendChild(donateButton(id, `Dołóż ${amount(id, step)}`, step, can));
      buttons.appendChild(donateButton(id, `Dołóż wszystko (${amount(id, can)})`, Infinity, can));
      row.appendChild(buttons);
      list.appendChild(row);
    }
    const note = q('[data-note]');
    note.textContent = message;
    note.style.color = good ? '#9fdc7a' : '#ff8a3c';
  }

  function donateButton(id, text, step, can) {
    const b = button(text);
    if (can <= 0) { b.disabled = true; b.style.opacity = '.4'; b.style.cursor = 'default'; }
    b.addEventListener('click', () => {
      const before = stageIndex();
      const used = donate(id, step);
      if (used <= 0) return;
      sfx.clank?.();
      autosave();
      if (stageIndex() !== before) { close(); return; } // a stage finished: go and watch it grow
      render(`Dołożono: ${amount(id, used)}.`, true);
    });
    return b;
  }

  function open() {
    if (isOpen) return;
    isOpen = true;
    openPanel('elevatorPanel'); // the panel takes the mouse
    render();
    root.style.display = 'flex';
  }
  function close() {
    isOpen = false;
    root.style.display = 'none';
    closePanel('elevatorPanel');
  }

  // While the screen is open, keys don't reach the game (no walking behind it).
  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);
  closeBtn.addEventListener('click', close);

  const use = createInteraction(camera, hit, { text: 'Plac budowy windy', maxDistance: 4.5, onUse: open });
  return {
    update() {
      if (isPlaying() && !isOpen) use.update();
      else use.reset();
    },
    reset() { use.reset(); close(); },
    get isOpen() { return isOpen; },
  };
}

function button(text) {
  const b = document.createElement('button');
  b.textContent = text;
  b.style.cssText = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;' +
    'border-radius:3px;font:bold 13px monospace;white-space:nowrap;';
  return b;
}
