// "Skup metali szlachetnych": the part of the scrapyard screen for silver, gold, palladium and platinum.
// Everything here is in grams. Big batches lower the price (limited demand), so the row shows
// what the whole stock would really pay. Selling goes through the same "sell or build" question
// as the other metals when the elevator still needs that metal (confirmThen, from scrapyard.js).
import { METALS } from '../data/metals.js';
import { PRECIOUS } from '../data/market.js';
import { state } from '../state.js';
import { priceOf } from './prices.js';
import { formatPrice } from './priceBoard.js';
import { stillNeeded } from '../elevator.js';
import { formatNeed } from './elevatorNeeds.js';
import { valueOf, sellMetal } from './selling.js';

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;
const grams = (kg) => `${(Math.round(kg * 10000) / 10).toLocaleString('pl-PL')} g`; // 0.0123 kg -> "12,3 g"

export function renderPrecious(container, { confirmThen, onSold }) {
  const owned = PRECIOUS.metals.filter((id) => state.metals[id]);
  const needed = stillNeeded();
  container.innerHTML = `
    <div style="font-weight:bold;margin:12px 0 2px;color:#e0b25a">Skup metali szlachetnych</div>
    <div style="opacity:.7;font-size:12px;margin-bottom:4px">Płacimy za gramy. Duża partia na raz zbija cenę: popyt jest ograniczony.</div>`;
  if (owned.length === 0) {
    container.insertAdjacentHTML('beforeend', '<div style="opacity:.7;padding:6px 0">Nie masz złota ani srebra. Rozbieraj elektronikę na stole w piwnicy.</div>');
  }
  for (const id of owned) {
    const have = state.metals[id];
    const full = valueOf(id, have), plain = Math.round(have * priceOf(id));
    const cut = plain > 0 ? Math.round((1 - full / plain) * 100) : 0;
    const row = document.createElement('div');
    row.style.cssText = 'display:flex;align-items:center;gap:8px;padding:8px 0;border-bottom:1px dashed #5a5040;';
    row.innerHTML = `
      <div style="flex:1">${METALS[id].name} ${needed[id] ? `<span style="color:#e0b25a;font-size:11px">🛰 winda: ${formatNeed(id, needed[id])}</span>` : ''}<br>
        <span style="opacity:.75;font-size:12px">${grams(have)} × ${formatPrice(priceOf(id) / 1000)} rub./g${cut >= 1 ? `, cała partia: o ${cut}% mniej` : ''}</span></div>
      <div style="min-width:80px;text-align:right">${rub(full)}</div>`;
    const sellBtn = (label, kg) => {
      const b = document.createElement('button');
      b.textContent = label;
      b.style.cssText = 'padding:6px 10px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;border-radius:3px;font:bold 12px monospace;';
      b.addEventListener('click', () => confirmThen([id], () => {
        const pay = sellMetal(id, kg);
        onSold(`Sprzedano: ${grams(Math.min(kg, have))} ${METALS[id].name} za ${rub(pay)}`);
      }));
      row.appendChild(b);
    };
    const quick = PRECIOUS.quickSellGrams / 1000;
    if (have > quick * 1.0001) sellBtn(`${PRECIOUS.quickSellGrams} g`, quick);
    sellBtn('Wszystko', have);
    container.appendChild(row);
  }
}
