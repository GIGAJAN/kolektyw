// The "Narzędzia" rows for a shop screen (used by src/cellar/upgradeShop.js).
// list: the element to add rows to. button: the shop's own button maker.
// done(message, ok): called after a click so the shop redraws itself.
import { TOOL_SHOP_ROWS } from '../data/tools.js';
import { hasTool, buyTool } from './tools.js';
import { LAMPS, FILTERS } from '../data/flashlight.js';
import { hasHeadlamp, buyHeadlamp, ownsFilter, currentFilterId, buyFilter, useFilter } from './lightGear.js';

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;

export function renderToolRows(list, button, done, sfx = {}) {
  const head = document.createElement('div');
  head.style.cssText = 'font:bold 16px monospace;letter-spacing:1px;color:#e0b25a;margin-top:14px';
  head.textContent = 'NARZĘDZIA';
  list.appendChild(head);
  for (const t of TOOL_SHOP_ROWS) {
    const row = document.createElement('div');
    row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:10px 0;border-bottom:1px dashed #5a5040;';
    const info = document.createElement('div');
    info.style.flex = '1';
    info.innerHTML = `<b>${t.name}</b><br><span style="opacity:.8;font-size:12px">${t.desc}</span>`;
    row.appendChild(info);
    if (hasTool(t.id)) {
      const own = document.createElement('span');
      own.style.cssText = 'color:#9fdc7a;font-weight:bold';
      own.textContent = 'Masz';
      row.appendChild(own);
    } else {
      const buy = button(`Kup ${rub(t.price)}`);
      buy.addEventListener('click', () => {
        const r = buyTool(t.id);
        if (r.ok) sfx.shopBuy?.(); else sfx.shopFail?.();
        done(r.message, r.ok);
      });
      row.appendChild(buy);
    }
    list.appendChild(row);
  }
}

// The "Latarka" rows: the headlamp upgrade, and bulbs/filters (sidegrades) you buy once and swap freely.
export function renderLightRows(list, button, done, sfx = {}) {
  const head = document.createElement('div');
  head.style.cssText = 'font:bold 16px monospace;letter-spacing:1px;color:#e0b25a;margin-top:14px';
  head.textContent = 'LATARKA';
  list.appendChild(head);
  const row = (name, desc, right) => {
    const r = document.createElement('div');
    r.style.cssText = 'display:flex;align-items:center;gap:12px;padding:10px 0;border-bottom:1px dashed #5a5040;';
    const info = document.createElement('div');
    info.style.flex = '1';
    info.innerHTML = `<b>${name}</b><br><span style="opacity:.8;font-size:12px">${desc}</span>`;
    r.append(info, right);
    list.appendChild(r);
  };
  const label = (text) => {
    const s = document.createElement('span');
    s.style.cssText = 'color:#9fdc7a;font-weight:bold';
    s.textContent = text;
    return s;
  };
  const buyBtn = (price, act) => {
    const b = button(`Kup ${rub(price)}`);
    b.addEventListener('click', () => { const r = act(); if (r.ok) sfx.shopBuy?.(); else sfx.shopFail?.(); done(r.message, r.ok); });
    return b;
  };
  const H = LAMPS.headlamp;
  row(H.name, H.desc, hasHeadlamp() ? label('Masz') : buyBtn(H.price, buyHeadlamp));
  for (const [id, f] of Object.entries(FILTERS)) {
    let right;
    if (currentFilterId() === id) right = label('W latarce');
    else if (ownsFilter(id)) {
      right = button('Załóż');
      right.addEventListener('click', () => { useFilter(id); done(`Założono: ${f.name}.`, true); });
    } else right = buyBtn(f.price, () => buyFilter(id));
    row(`<span style="color:#${f.color.toString(16).padStart(6, '0')}">●</span> ${f.name}`, f.desc, right);
  }
}
