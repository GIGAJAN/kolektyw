// Selling metal at the scrapyard: what you are paid and the sale itself.
// Common metals pay the board price per kg; precious metals slide the price down on big batches (prices.js).
import { state, removeMetal } from '../state.js';
import { quoteSale, applySale } from './prices.js';
import { priceBonus } from './orders.js';
import { autosave } from '../ui/savedFlash.js';

// Whole roubles (the buyer rounds), at the board price plus the reputation bonus.
export const valueOf = (metalId, amountKg) => Math.round(quoteSale(metalId, amountKg).pay * priceBonus());

// Sells `amountKg` (default: all you have). Returns the roubles paid.
export function sellMetal(metalId, amountKg = state.metals[metalId] ?? 0) {
  const amount = Math.min(amountKg, state.metals[metalId] ?? 0);
  if (!(amount > 0)) return 0;
  const pay = valueOf(metalId, amount);
  removeMetal(metalId, amount);
  applySale(metalId, amount);
  state.money += pay;
  autosave();
  return pay;
}
