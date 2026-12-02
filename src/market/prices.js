// Scrapyard prices that change every day. Each new day every metal takes a
// random step up or down, sized by its volatility in data/metals.js, with a
// gentle pull back towards its base price so it never drifts off forever.
// Today's prices and the last days live in the save game (state.prices,
// state.priceHistory), so they survive save/load.
import { METALS } from '../data/metals.js';
import { MARKET } from '../data/market.js';
import { state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';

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
  for (const [id, metal] of Object.entries(METALS)) {
    const now = state.prices[id];
    const step = now * metal.volatility * MARKET.swing * wobble();
    const pull = (metal.pricePerKg - now) * MARKET.pullToBase;
    // Keep prices sensible: never below a fifth or above three times the base.
    const next = Math.min(metal.pricePerKg * 3, Math.max(metal.pricePerKg * 0.2, now + step + pull));
    state.prices[id] = Math.round(next * 10) / 10;
    const h = state.priceHistory[id];
    h.push(state.prices[id]);
    if (h.length > MARKET.historyDays) h.shift();
  }
  autosave(); // you're home, the bag is unloaded and the day has moved on
}
