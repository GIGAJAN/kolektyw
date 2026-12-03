// The "Zlecenia" (special orders) section of the scrapyard screen: accepted orders with
// a Deliver button, and today's offers with Accept / Decline. Logic: orders.js.
import { METALS } from '../data/metals.js';
import { ORDERS } from '../data/orders.js';
import { state } from '../state.js';
import { ensureOffers, acceptOrder, declineOrder, deliverOrder, takeNotices, maxActive, priceBonus,
  lineOf, haveFor, canDeliver, daysLeft } from './orders.js';

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;
const kg = (n) => String(Math.round(n * 10) / 10);

function btn(label, bg = '#e0b25a', off = false) {
  const b = document.createElement('button');
  b.textContent = label;
  b.disabled = off;
  b.style.cssText = `padding:4px 10px;cursor:${off ? 'default' : 'pointer'};color:#1d1a14;background:${off ? '#6b604c' : bg};` +
    'border:1px solid #8a6a2a;border-radius:3px;font:bold 12px monospace;' + (off ? 'opacity:.6;' : '');
  return b;
}

// Fills `container`; `onChange(note)` asks the scrapyard screen to redraw (money changed...).
export function renderOrders(container, onChange) {
  ensureOffers();
  const notices = takeNotices();
  const o = state.orders;
  const bonus = Math.round((priceBonus() - 1) * 1000) / 10;
  container.innerHTML = '';
  const head = document.createElement('div');
  head.style.cssText = 'font-weight:bold;margin:10px 0 2px;display:flex;justify-content:space-between;align-items:baseline';
  head.innerHTML = `<span>Zlecenia <span style="opacity:.6;font-weight:normal">(${o.active.length}/${maxActive()})</span></span>
    <span style="font-size:12px;font-weight:normal;color:#f0d68a" title="Reputacja daje stałą premię do cen w skupie">Reputacja ${Math.round(state.reputation)}/${ORDERS.maxRep}${bonus > 0 ? ` (ceny +${String(bonus).replace('.', ',')}%)` : ''}</span>`;
  container.appendChild(head);

  for (const text of notices) {
    const n = document.createElement('div');
    n.style.cssText = 'color:#ff8a6a;font-size:12px;padding:2px 0';
    n.textContent = text;
    container.appendChild(n);
  }

  for (const order of o.active) {
    const left = daysLeft(order);
    const urgent = left <= 1;
    const row = card(order, `<span style="color:${urgent ? '#ff8a6a' : '#a89f8a'}">${left > 0 ? `jeszcze ${left} dn. (do dnia ${order.due})` : 'ostatni dzień!'}</span>`
      + ` · masz ${kg(haveFor(order))} kg`);
    const go = btn('Dostarcz', '#9fdc7a', !canDeliver(order));
    go.addEventListener('click', () => {
      const pay = deliverOrder(order.id);
      onChange(pay ? `Zlecenie wykonane: +${rub(pay)} i reputacja w górę` : '');
    });
    row.appendChild(go);
    container.appendChild(row);
  }

  const full = o.active.length >= maxActive();
  for (const order of o.offers) {
    const row = card(order, `<span style="color:#a89f8a">${order.days} dni na dostawę</span>`);
    const yes = btn('Przyjmij', '#e0b25a', full);
    yes.title = full ? 'Masz już tyle zleceń, ile możesz udźwignąć' : '';
    yes.addEventListener('click', () => { if (acceptOrder(order.id)) onChange(`Przyjęto zlecenie: ${order.kg} kg, ${METALS[order.metal].name}`); });
    const no = btn('Odrzuć', '#8a8170');
    no.addEventListener('click', () => { declineOrder(order.id); onChange(''); });
    row.append(yes, no);
    container.appendChild(row);
  }
  if (o.active.length === 0 && o.offers.length === 0) {
    const none = document.createElement('div');
    none.style.cssText = 'opacity:.7;padding:6px 0;font-size:12px';
    none.textContent = 'Dziś kierownik nie ma dla ciebie zleceń. Wpadnij jutro.';
    container.appendChild(none);
  }
}

// One order: "20 kg Stal → 120 rub. (x3)", the owner's line and the deadline text.
function card(order, status) {
  const row = document.createElement('div');
  row.style.cssText = 'display:flex;align-items:center;gap:8px;padding:6px 0;border-bottom:1px dashed #5a5040;';
  const times = String(ORDERS.templates.find((t) => t.id === order.tpl)?.mult ?? 1).replace('.', ',');
  const info = document.createElement('div');
  info.style.cssText = 'flex:1;font-size:12px';
  info.innerHTML = `<b>${order.kg} kg: ${METALS[order.metal].name}</b> za <b style="color:#f0d68a">${rub(order.reward)}</b>
    <span style="opacity:.6">(×${times} ceny z tablicy)</span><br>
    <span style="font-style:italic;opacity:.8">„${lineOf(order)}”</span><br>${status}`;
  row.appendChild(info);
  return row;
}
