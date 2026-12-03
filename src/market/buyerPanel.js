// A small 2D screen shared by the pawnshop and the garage: same dark panel as
// the scrapyard (moodboard: #26221b panel, cream text, brass title).
// Each buyer gives it a `fill(api)` that draws the rows; api.refresh(note) redraws.
import { state } from '../state.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

export const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;
export const pick = (list) => list[Math.floor(Math.random() * list.length)];

// Same number for the same text, 0..1 (so today's offer doesn't change on every redraw).
export function seeded(text) {
  let h = 2166136261;
  for (const c of text) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
  return ((h >>> 0) % 10000) / 10000;
}

export function smallButton(label, bg = '#e0b25a') {
  const b = document.createElement('button');
  b.textContent = label;
  b.style.cssText = `padding:6px 12px;cursor:pointer;color:#1d1a14;background:${bg};border:1px solid #8a6a2a;` +
    'border-radius:3px;font:bold 13px monospace;';
  return b;
}

// One row: left text (html), right text, and some buttons.
export function row(html, right, buttons) {
  const el = document.createElement('div');
  el.style.cssText = 'display:flex;align-items:center;gap:10px;padding:8px 0;border-bottom:1px dashed #5a5040;';
  el.innerHTML = `<div style="flex:1">${html}</div><div style="min-width:80px;text-align:right">${right}</div>`;
  for (const b of buttons) el.appendChild(b);
  return el;
}

export function createBuyerPanel({ title, tagline, buttonLabel, onOpen, fill, openSound }) {
  const button = document.createElement('button');
  button.textContent = buttonLabel;
  button.style.cssText = 'display:none;padding:8px 14px;cursor:pointer;color:#e8dfc8;background:rgba(20,18,15,.75);' +
    'border:1px solid #6b604c;border-radius:4px;font:bold 14px monospace;';

  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.72);font:14px monospace;color:#e8dfc8;';
  root.innerHTML = `
    <div style="width:min(560px,94vw);max-height:92vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:18px 20px;box-shadow:0 0 30px #000">
      <div style="display:flex;align-items:baseline;gap:12px">
        <div style="font:bold 20px monospace;letter-spacing:2px;color:#e0b25a">${title}</div>
        <div data-day style="opacity:.7"></div>
      </div>
      <div data-quote style="opacity:.8;margin:4px 0 10px;font-style:italic"></div>
      <div data-info></div>
      <div data-list></div>
      <div data-money style="margin-top:14px;font-weight:bold;color:#f0d68a"></div>
      <div data-note style="min-height:18px;margin-top:8px;color:#9fdc7a"></div>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:10px"></div>
    </div>`;
  document.body.appendChild(root);
  const $ = (name) => root.querySelector(`[data-${name}]`);
  const close = smallButton('Wróć do piwnicy (Esc)', '#8a8170');
  $('actions').appendChild(close);

  let isOpen = false;
  const api = {
    list: $('list'),
    info: $('info'),
    refresh(note = '', warn = false) {
      $('day').textContent = `dzień ${state.day}`;
      $('quote').textContent = tagline();
      $('list').innerHTML = '';
      $('info').innerHTML = '';
      fill(api);
      $('money').textContent = `Masz: ${rub(state.money)}`;
      $('note').style.color = warn ? '#ff8a6a' : '#9fdc7a';
      $('note').textContent = note;
    },
  };

  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') panel.close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  const panel = {
    button,
    get isOpen() { return isOpen; },
    open() {
      if (isOpen) return;
      isOpen = true;
      openPanel('buyer');
      onOpen?.();
      api.refresh();
      root.style.display = 'flex';
      openSound?.();
    },
    close() {
      isOpen = false;
      root.style.display = 'none';
      closePanel('buyer');
    },
  };
  close.addEventListener('click', () => panel.close());
  button.addEventListener('click', (e) => {
    e.stopPropagation(); // don't also count as a click on the pause screen
    panel.open();
  });
  return panel;
}
