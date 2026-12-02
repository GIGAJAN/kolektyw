// The "Narzędzia" rows for a shop screen (used by src/cellar/upgradeShop.js).
// list: the element to add rows to. button: the shop's own button maker.
// done(message, ok): called after a click so the shop redraws itself.
import { TOOL_SHOP_ROWS } from '../data/tools.js';
import { hasTool, buyTool } from './tools.js';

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
