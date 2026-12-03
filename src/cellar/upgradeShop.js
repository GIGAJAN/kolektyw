// The upgrade shop: a 2D screen (like the scrapyard) opened with E at the
// catalogue board on the cellar wall. Lists each station, its next level,
// price and what it changes, with a "Kup" button.
import { UPGRADES } from '../data/upgrades.js';
import { state } from '../state.js';
import { createInteraction } from '../interact.js';
import { renderToolRows, renderLightRows } from '../raid/toolShopRows.js';
import { levelOf, nextLevelOf, buyUpgrade } from './upgrades.js';
import { createFuelRow } from './fuelRow.js'; // fuel for the generator (#90)

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;
import { openPanel, closePanel } from '../ui/uiLock.js';

// board: the 3D board object. onBought: called after a purchase (to update visuals).
// sfx: optional sounds { shopOpen, shopBuy, shopFail }.
export function createUpgradeShop(camera, board, isPlaying, onBought, sfx = {}) {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.72);font:14px monospace;color:#e8dfc8;';
  root.innerHTML = `
    <div style="width:min(560px,94vw);max-height:92vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:18px 20px;box-shadow:0 0 30px #000">
      <div style="font:bold 20px monospace;letter-spacing:2px;color:#e0b25a">KATALOG ULEPSZEŃ</div>
      <div style="opacity:.7;margin:2px 0 10px">Lepszy sprzęt, lepszy zarobek.</div>
      <div data-list></div>
      <div data-money style="margin-top:12px;font-weight:bold;color:#f0d68a"></div>
      <div data-note style="min-height:18px;margin-top:8px"></div>
      <div data-actions style="display:flex;justify-content:flex-end;margin-top:10px"></div>
    </div>`;
  document.body.appendChild(root);
  const list = root.querySelector('[data-list]');
  const money = root.querySelector('[data-money]');
  const note = root.querySelector('[data-note]');
  const closeBtn = button('Wróć do piwnicy (Esc)');
  closeBtn.style.background = '#8a8170';
  root.querySelector('[data-actions]').appendChild(closeBtn);

  let isOpen = false;

  function render(message = '', good = false) {
    list.innerHTML = '';
    for (const [id, def] of Object.entries(UPGRADES)) {
      const next = nextLevelOf(id);
      const row = document.createElement('div');
      row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:10px 0;border-bottom:1px dashed #5a5040;';
      const info = document.createElement('div');
      info.style.flex = '1';
      info.innerHTML = `<b>${def.name}</b> <span style="opacity:.75">· poz. ${levelOf(id)}: ${def.levels[levelOf(id)].name}</span><br>` +
        (next
          ? `<span style="color:#e0b25a">Poz. ${levelOf(id) + 1}: ${next.name}</span><br><span style="opacity:.8;font-size:12px">${next.desc}</span>`
          : '<span style="opacity:.7;font-size:12px">Najwyższy poziom (na razie).</span>');
      row.appendChild(info);
      if (next) {
        const buy = button(`Kup ${rub(next.price)}`);
        buy.addEventListener('click', () => {
          const r = buyUpgrade(id);
          if (r.ok) { onBought(); sfx.shopBuy?.(); } else sfx.shopFail?.();
          render(r.message, r.ok);
        });
        row.appendChild(buy);
      }
      list.appendChild(row);
    }
    renderToolRows(list, button, render, sfx); // tool rows (src/raid/toolShopRows.js)
    renderLightRows(list, button, render, sfx); // headlamp and flashlight bulbs/filters
    list.appendChild(createFuelRow((r) => { if (r.ok) sfx.shopBuy?.(); else sfx.shopFail?.(); render(r.message, r.ok); }));
    money.textContent = `Masz: ${rub(state.money)}`;
    note.textContent = message;
    note.style.color = good ? '#9fdc7a' : '#ff8a3c';
  }

  function open() {
    if (isOpen) return;
    isOpen = true;
    sfx.shopOpen?.();
    openPanel('upgradeShop'); // the panel takes the mouse
    render();
    root.style.display = 'flex';
  }
  function close() {
    isOpen = false;
    root.style.display = 'none';
    closePanel('upgradeShop');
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

  const use = createInteraction(camera, board, { text: 'Katalog ulepszeń', maxDistance: 2.4, onUse: open });
  return {
    update() {
      if (isPlaying() && !isOpen) use.update();
      else use.reset();
    },
    reset() { use.reset(); close(); },
  };
}

function button(label) {
  const b = document.createElement('button');
  b.textContent = label;
  b.style.cssText = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;' +
    'border-radius:3px;font:bold 13px monospace;white-space:nowrap;';
  return b;
}
