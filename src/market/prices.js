// Scrapyard prices that change every day. Each new day every metal takes a
// random step up or down, sized by its volatility in data/metals.js, with a
// gentle pull back towards its base price so it never drifts off forever.
// Today's prices and the last days live in the save game (state.prices,
// state.priceHistory), so they survive save/load.
import { METALS } from '../data/metals.js';
import { MARKET, PRECIOUS } from '../data/market.js';
import { state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { eventMultiplier, rollNewsDay } from './events.js';
import { expireOrders } from './orders.js';

// First visit: everything starts at its base price.
function ensurePrices() {
  for (const [id, metal] of Object.entries(METALS)) {
    if (state.prices[id] === undefined) state.prices[id] = metal.pricePerKg;
    if (!state.priceHistory[id]) state.priceHistory[id] = [state.prices[id]];
  }
}

// Today's price per kg for one metal.
export function priceOf(metalId) {
  ensurePrices();
  return state.prices[metalId];
}

export const isPrecious = (metalId) => PRECIOUS.metals.includes(metalId);

// What a buyer pays for `amountKg` sold in one go, and the price afterwards (before the reputation bonus).
// Precious metals have limited demand: a big batch slides the price down (see PRECIOUS in data/market.js).
export function quoteSale(metalId, amountKg) {
  const price = priceOf(metalId);
  if (!isPrecious(metalId)) return { pay: amountKg * price, newPrice: price };
  const depthKg = PRECIOUS.depthGrams[metalId] / 1000;
  const k = amountKg / depthKg;
  return { pay: price * depthKg * (1 - Math.exp(-k)), newPrice: price * Math.exp(-k) };
}

// Call after a sale: precious metals stay cheaper today (and recover over the next days).
export function applySale(metalId, amountKg) {
  if (!isPrecious(metalId)) return;
  const floor = METALS[metalId].pricePerKg * 0.2; // same floor as the daily walk
  const next = Math.max(floor, Math.round(quoteSale(metalId, amountKg).newPrice * 10) / 10);
  state.prices[metalId] = next;
  state.priceHistory[metalId][state.priceHistory[metalId].length - 1] = next; // today's chart point follows
}

// Yesterday's price (or today's on day 1), to show ▲ / ▼.
export function yesterdayOf(metalId) {
  ensurePrices();
  const h = state.priceHistory[metalId];
  return h.length > 1 ? h[h.length - 2] : h[h.length - 1];
}

export function historyOf(metalId) {
  ensurePrices();
  return state.priceHistory[metalId];
}

// A random number between -1 and 1, more often near 0 (three dice make a bell curve).
const wobble = () => (Math.random() + Math.random() + Math.random() - 1.5) / 1.5;

// Call once per new in-game day (when you come home from a raid).
export function advanceDay() {
  ensurePrices();
  state.day += 1;
  expireOrders(); // special orders past their due day are lost (reputation drops)
  // News events push prices on top of the random walk (radio.js announces them).
  // Take yesterday's push off, let the price walk, then put today's push on.
  const before = {};
  for (const id of Object.keys(METALS)) before[id] = eventMultiplier(id);
  rollNewsDay();
  for (const [id, metal] of Object.entries(METALS)) {
    const now = state.prices[id] / before[id];
    const step = now * metal.volatility * MARKET.swing * wobble();
    const pull = (metal.pricePerKg - now) * MARKET.pullToBase;
    // Keep prices sensible: never below a fifth or above three times the base.
    const next = Math.min(metal.pricePerKg * 3, Math.max(metal.pricePerKg * 0.2, (now + step + pull) * eventMultiplier(id)));
    state.prices[id] = Math.round(next * 10) / 10;
    const h = state.priceHistory[id];
    h.push(state.prices[id]);
    if (h.length > MARKET.historyDays) h.shift();
  }
  autosave(); // you're home, the bag is unloaded and the day has moved on
}
