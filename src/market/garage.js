// The shady garage buyer (Wiktor): pays 20-40% over the board for metal and buys
// "hot" cable (catenary wire, lead-sheathed cable) as it is. Pays even more while
// the milicja crackdown news is running. But every deal raises Heat, and now and
// then the scales "lie" and you get paid less.
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { GARAGE } from '../data/buyers.js';
import { state, removeItem, removeMetal } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { priceOf } from './prices.js';
import { formatPrice } from './priceBoard.js';
import { addHeat } from './heatHook.js';
import { createBuyerPanel, row, smallButton, rub, pick, seeded } from './buyerPanel.js';
import { playBuyerSound } from './buyerSounds.js';

const kg = (n) => String(Math.round(n * 10) / 10);

export const crackdownOn = () => state.news.active.some((a) => a.id === 'militia_crackdown' && a.real);

// Today's markup over the board (the same all day).
export function markupToday() {
  const [lo, hi] = GARAGE.markup;
  return lo + (hi - lo) * seeded(`g${state.day}`) + (crackdownOn() ? GARAGE.crackdownBonus : 0);
}

// Hot items are paid by the metal inside (copper at the burnt price, since it is still in its insulation).
const hotValue = (id) => Object.entries(ITEMS[id].contains ?? {}).reduce(
  (sum, [m, amount]) => sum + (m === 'plastic' ? 0 : amount * priceOf(m === 'copper' ? 'copper_burnt' : m)), 0);
const hotRate = () => 1 + markupToday() + GARAGE.hotBonus;

const metalPay = (id, amount) => Math.round(amount * priceOf(id) * (1 + markupToday() + (isHotMetal(id, amount) ? GARAGE.hotBonus : 0)));
const isHotMetal = (id, amount) => id === 'copper_bright' && amount >= GARAGE.hotCopperKg;

export function createGarage() {
  let quote = pick(GARAGE.lines);

  // Pays out one deal. `promised` is what the scales claim; returns the note to show.
  function settle(promised, hot) {
    const ripped = Math.random() < GARAGE.ripoffChance;
    const [lo, hi] = GARAGE.ripoffPays;
    const pay = ripped ? Math.round(promised * (lo + (hi - lo) * Math.random())) : promised;
    state.money += pay;
    addHeat(hot ? GARAGE.heatPerHotDeal : GARAGE.heatPerDeal);
    autosave();
    playBuyerSound(ripped ? 'grumble' : 'coins');
    if (ripped) return [`${pick(GARAGE.ripoff)} Dostajesz ${rub(pay)} zamiast ${rub(promised)}.`, true];
    return [`Dobito targu: ${rub(pay)}. Wiktor chowa pieniądze w dłoń i nic nie mówi.`, false];
  }

  return createBuyerPanel({
    title: 'GARAŻ U WIKTORA',
    buttonLabel: '🔧 Garaż (lewy skup)',
    tagline: () => `${GARAGE.owner}: "${quote}"`,
    openSound: () => playBuyerSound('bell'),
    onOpen: () => { quote = pick(GARAGE.lines); },
    fill(api) {
      const pct = Math.round(markupToday() * 100);
      api.info.innerHTML = `<div style="font-size:12px;margin-bottom:8px;color:#e0b25a">Dziś płaci: cena z tablicy +${pct}%` +
        (crackdownOn() ? ' (milicja robi naloty, więc lewy skup jest w cenie!)' : '') +
        `<br><span style="opacity:.75;color:#e8dfc8">Uwaga: waga bywa nieszczera, a każdy interes zwraca uwagę milicji.</span></div>`;

      const hot = state.inventory.filter((e) => GARAGE.hotItems.includes(e.item));
      const metals = Object.entries(state.metals);
      if (hot.length === 0 && metals.length === 0) {
        api.list.innerHTML = '<div style="opacity:.7;padding:10px 0">Nie masz nic do sprzedania. Wiktor ziewa.</div>';
      }
      for (const e of hot) {
        const id = e.item;
        const pay = Math.round(hotValue(id) * hotRate());
        const btn = smallButton('Sprzedaj 1 szt.');
        btn.addEventListener('click', () => {
          if (!removeItem(id, 1)) return;
          const [note, warn] = settle(pay, true);
          api.refresh(`${ITEMS[id].name}: ${note}`, warn);
        });
        api.list.appendChild(row(
          `${e.count}× ${ITEMS[id].name} <span style="color:#ff8a6a;font-size:12px">gorący towar</span><br>` +
          `<span style="opacity:.75;font-size:12px">bez obdzierania z izolacji, bez pytań</span>`, rub(pay), [btn]));
      }
      for (const [id, amount] of metals) {
        const hotMetal = isHotMetal(id, amount);
        const pay = metalPay(id, amount);
        const btn = smallButton('Sprzedaj');
        btn.addEventListener('click', () => {
          if (!removeMetal(id, amount)) return;
          const [note, warn] = settle(pay, hotMetal);
          api.refresh(`${METALS[id].name}: ${note}`, warn);
        });
        api.list.appendChild(row(
          `${METALS[id].name}${hotMetal ? ' <span style="color:#ff8a6a;font-size:12px">gorący towar</span>' : ''}<br>` +
          `<span style="opacity:.75;font-size:12px">${kg(amount)} kg × ${formatPrice(priceOf(id) * (1 + markupToday()))} rub./kg</span>`,
          rub(pay), [btn]));
      }
    },
  });
}
