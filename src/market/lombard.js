// The pawnshop (lombard): buys only valuables (medals, watches, coins, spoons).
// Offer = base value x condition (rolled per item per day) x the day's wobble.
// You may haggle once per item per day: +15% if it works, or the owner is
// offended and takes 10% off. Haggling results are not saved (they reset on reload).
import { ITEMS } from '../data/items.js';
import { LOMBARD } from '../data/buyers.js';
import { state, removeItem } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { createBuyerPanel, row, smallButton, rub, pick, seeded } from './buyerPanel.js';
import { playBuyerSound } from './buyerSounds.js';

// haggled[`${day}:${item}`] = multiplier (1.15 or 0.9)
const haggled = {};
const key = (id) => `${state.day}:${id}`;

export function offerFor(id) {
  const [lo, hi] = LOMBARD.conditionRange;
  const condition = lo + (hi - lo) * seeded(`c${state.day}${id}`);
  const wobble = 1 + (seeded(`w${state.day}${id}`) * 2 - 1) * LOMBARD.wobble;
  return Math.round(ITEMS[id].pawnValue * condition * wobble * (haggled[key(id)] ?? 1));
}

const conditionText = (id) => {
  const v = offerFor(id) / ITEMS[id].pawnValue;
  return v < 0.75 ? 'mocno zniszczone' : v < 1 ? 'używane' : 'w dobrym stanie';
};

const valuables = () => state.inventory.filter((e) => ITEMS[e.item].valuable);

export function createLombard() {
  let quote = pick(LOMBARD.lines);
  const panel = createBuyerPanel({
    title: 'LOMBARD',
    buttonLabel: '💍 Lombard',
    tagline: () => `${LOMBARD.owner}: "${quote}"`,
    openSound: () => playBuyerSound('bell'),
    onOpen: () => { quote = pick(LOMBARD.lines); },
    fill(api) {
      const rows = valuables();
      if (rows.length === 0) {
        api.list.innerHTML = '<div style="opacity:.7;padding:10px 0">Nie masz nic wartościowego. Medale, zegarki i srebra szukaj na wyprawach.</div>';
      }
      for (const e of rows) {
        const id = e.item;
        const sell = smallButton('Sprzedaj');
        sell.addEventListener('click', () => {
          const pay = offerFor(id);
          if (!removeItem(id, 1)) return;
          state.money += pay;
          autosave();
          playBuyerSound('coins');
          api.refresh(`Sprzedano: ${ITEMS[id].name} za ${rub(pay)}`);
        });
        const haggle = smallButton('Targuj się', '#c8b98a');
        if (haggled[key(id)]) {
          haggle.disabled = true;
          haggle.style.opacity = '.4';
          haggle.style.cursor = 'default';
        }
        haggle.addEventListener('click', () => {
          if (haggled[key(id)]) return;
          const won = Math.random() < LOMBARD.haggleWin;
          haggled[key(id)] = won ? 1 + LOMBARD.haggleBonus : 1 - LOMBARD.haggleOffence;
          if (!won) playBuyerSound('grumble');
          api.refresh(`${LOMBARD.owner}: "${pick(won ? LOMBARD.win : LOMBARD.offended)}"`, !won);
        });
        api.list.appendChild(row(
          `${e.count}× ${ITEMS[id].name}<br><span style="opacity:.75;font-size:12px">${conditionText(id)}</span>`,
          rub(offerFor(id)), [haggle, sell]));
      }
    },
  });
  return panel;
}
