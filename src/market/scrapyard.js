// The scrapyard (skup złomu): a 2D screen over the game where you sell the
// metal from your cellar at today's price per kg, plus the money counter
// that's always on screen. Opened with the "🏭 Skup złomu" button in the cellar.
// Prices change every day (prices.js); the board on top shows the trend.
import { METALS } from '../data/metals.js';
import { state, removeMetal } from '../state.js';
import { priceOf } from './prices.js';
import { autosave } from '../ui/savedFlash.js';
import { renderPriceBoard, formatPrice } from './priceBoard.js';
import { createBuyers } from './buyers.js';
import { renderElevatorBox, needSentence } from './elevatorNeeds.js';
import { renderOrders } from './ordersPanel.js';
import { priceBonus } from './orders.js';
import { stillNeeded } from '../elevator.js';

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;
const kg = (n) => String(Math.round(n * 10) / 10);

// Selling pays whole roubles (the buyer rounds), at today's board price plus the reputation bonus.
const valueOf = (metalId, amountKg) => Math.round(amountKg * priceOf(metalId) * priceBonus());

export function createScrapyard() {
  const money = createMoneyCounter();
  const openButton = createOpenButton();
  const screen = createScreen();
  const buyers = createBuyers(); // pawnshop + shady garage buttons
  let isOpen = false;
  const askedOnDay = {}; // metal id -> day we already asked "the elevator needs this, sell?"

  // "Sell or build": the first time each day you sell a metal the elevator still needs, ask once.
  function confirmThen(ids, action) {
    const asks = ids.filter((id) => stillNeeded()[id] && askedOnDay[id] !== state.day);
    if (asks.length === 0) return action();
    screen.confirmText.textContent = asks.map(needSentence).join(' ') + ' Sprzedać?';
    screen.confirm.style.display = 'block';
    screen.confirmYes.onclick = () => { asks.forEach((id) => (askedOnDay[id] = state.day)); action(); };
    screen.confirmNo.onclick = () => { screen.confirm.style.display = 'none'; };
  }

  function sell(metalId) {
    const amount = state.metals[metalId];
    if (!amount) return 0;
    const pay = valueOf(metalId, amount);
    removeMetal(metalId, amount);
    state.money += pay;
    autosave();
    return pay;
  }

  function sellAll() {
    return Object.keys(state.metals).reduce((sum, id) => sum + sell(id), 0);
  }

  // While the screen is open, keys don't reach the game (no walking behind it).
  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  function open() {
    if (isOpen) return;
    isOpen = true;
    document.exitPointerLock?.(); // give the mouse back so you can click the buttons
    render();
    screen.root.style.display = 'flex';
  }

  function close() {
    isOpen = false;
    screen.root.style.display = 'none';
  }

  function render(note = '') {
    screen.day.textContent = `dzień ${state.day}`;
    screen.confirm.style.display = 'none';
    renderElevatorBox(screen.elevator);
    renderPriceBoard(screen.board);
    renderOrders(screen.orders, render);
    const rows = Object.entries(state.metals);
    screen.list.innerHTML = '';
    if (rows.length === 0) {
      screen.list.innerHTML = '<div style="opacity:.7;padding:10px 0">Nie masz metalu do sprzedania. Spal kable w piecu w piwnicy.</div>';
    }
    for (const [id, amount] of rows) {
      const row = document.createElement('div');
      row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:8px 0;border-bottom:1px dashed #5a5040;';
      row.innerHTML = `
        <div style="flex:1">${METALS[id].name}<br>
          <span style="opacity:.75;font-size:12px">${kg(amount)} kg × ${formatPrice(priceOf(id))} rub./kg</span></div>
        <div style="min-width:90px;text-align:right">${rub(valueOf(id, amount))}</div>`;
      const btn = button('Sprzedaj');
      btn.addEventListener('click', () => confirmThen([id], () => {
        const pay = sell(id);
        render(`Sprzedano: ${METALS[id].name} za ${rub(pay)}`);
      }));
      row.appendChild(btn);
      screen.list.appendChild(row);
    }
    screen.sellAll.style.display = rows.length > 1 ? 'inline-block' : 'none';
    screen.money.textContent = `Masz: ${rub(state.money)}`;
    screen.note.textContent = note;
  }

  screen.sellAll.addEventListener('click', () => confirmThen(Object.keys(state.metals), () => {
    const pay = sellAll();
    render(`Sprzedano wszystko za ${rub(pay)}`);
  }));
  screen.close.addEventListener('click', close);
  openButton.addEventListener('click', (e) => {
    e.stopPropagation(); // don't also count as a click on the pause screen
    open();
  });

  return {
    // Call every frame: keeps the money counter up to date.
    update() { money.set(state.money); },
    // The "Skup złomu" button only makes sense in the cellar.
    showButton(visible) {
      openButton.style.display = visible ? 'block' : 'none';
      buyers.showButtons(visible);
      if (!visible) close();
    },
    get isOpen() { return isOpen || buyers.isOpen; },
  };
}

function button(label) {
  const b = document.createElement('button');
  b.textContent = label;
  b.style.cssText = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;' +
    'border-radius:3px;font:bold 13px monospace;';
  return b;
}

// Top-right, under the switch button: "💰 1 234 rub.", with a short flash when it goes up.
function createMoneyCounter() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;top:52px;right:14px;z-index:10;pointer-events:none;color:#f0d68a;' +
    'font:bold 15px monospace;text-shadow:0 0 6px #000;transition:transform .2s;';
  document.body.appendChild(el);
  let shown = null;
  return {
    set(amount) {
      if (amount === shown) return;
      if (shown !== null && amount > shown) {
        el.style.transform = 'scale(1.25)';
        setTimeout(() => (el.style.transform = ''), 200);
      }
      shown = amount;
      el.textContent = `💰 ${rub(amount)}`;
    },
  };
}

function createOpenButton() {
  const b = document.createElement('button');
  b.textContent = '🏭 Skup złomu';
  b.style.cssText = 'position:fixed;top:82px;right:14px;z-index:10;display:none;padding:8px 14px;cursor:pointer;' +
    'color:#e8dfc8;background:rgba(20,18,15,.75);border:1px solid #6b604c;border-radius:4px;font:bold 14px monospace;';
  document.body.appendChild(b);
  return b;
}

// The scrapyard board itself: a dark panel over a dimmed game.
function createScreen() {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.72);font:14px monospace;color:#e8dfc8;';
  root.innerHTML = `
    <div style="width:min(560px,94vw);max-height:92vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:18px 20px;box-shadow:0 0 30px #000">
      <div style="display:flex;align-items:baseline;gap:12px">
        <div style="font:bold 20px monospace;letter-spacing:2px;color:#e0b25a">SKUP ZŁOMU</div>
        <div data-day style="opacity:.7"></div>
      </div>
      <div style="opacity:.7;margin:2px 0 10px">Płacimy gotówką. Ceny zmieniają się codziennie.</div>
      <div data-elevator></div>
      <div data-board></div>
      <div style="font-weight:bold;margin:4px 0 2px">Twój metal</div>
      <div data-list></div>
      <div data-confirm style="display:none;margin-top:10px;padding:8px 10px;border:1px solid #e0b25a;background:#2f2a21">
        <div data-confirm-text style="margin-bottom:8px"></div>
        <div style="display:flex;gap:8px" data-confirm-buttons></div>
      </div>
      <div data-orders></div>
      <div style="display:flex;align-items:center;gap:10px;margin-top:14px">
        <div data-money style="flex:1;font-weight:bold;color:#f0d68a"></div>
      </div>
      <div data-note style="min-height:18px;margin-top:8px;color:#9fdc7a"></div>
      <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:10px"></div>
    </div>`;
  document.body.appendChild(root);
  const actions = root.querySelector('[data-note]').nextElementSibling;
  const sellAll = button('Sprzedaj wszystko');
  const close = button('Wróć do piwnicy (Esc)');
  close.style.background = '#8a8170';
  actions.append(sellAll, close);
  const confirmYes = button('Sprzedaj mimo to');
  const confirmNo = button('Zostaw dla windy');
  confirmNo.style.background = '#8a8170';
  root.querySelector('[data-confirm-buttons]').append(confirmYes, confirmNo);
  return {
    root,
    elevator: root.querySelector('[data-elevator]'),
    orders: root.querySelector('[data-orders]'),
    confirm: root.querySelector('[data-confirm]'),
    confirmText: root.querySelector('[data-confirm-text]'),
    confirmYes,
    confirmNo,
    list: root.querySelector('[data-list]'),
    board: root.querySelector('[data-board]'),
    day: root.querySelector('[data-day]'),
    money: root.querySelector('[data-money]'),
    note: root.querySelector('[data-note]'),
    sellAll,
    close,
  };
}
