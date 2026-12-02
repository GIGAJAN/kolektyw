// The save game: everything about the player that carries over between raids.
// This is the contract between the three areas:
//   🔦 the raid ADDS items to the inventory (addItem)
//   🔥 the cellar turns items into metal (removeItem + addMetal) and spends money on upgrades
//   💰 the market turns metal into money (removeMetal + money)
//
// Example after bringing home two extension cords and burning one of them:
//   state.money     = 0
//   state.inventory = [{ item: 'extension_cord', count: 1 }]
//   state.metals    = { copper_burnt: 0.4 }
import { ITEMS } from './data/items.js';

const SAVE_KEY = 'zlomiarz-save-v1';

function freshState() {
  return {
    money: 0,          // roubles
    day: 1,            // in-game day, goes up after each raid
    heat: 0,           // 0–100: how suspicious the neighbours are of the smoke (src/cellar/heat.js)
    inventory: [],     // things stored in the cellar: [{ item: 'extension_cord', count: 2 }]
    metals: {},        // processed metal ready to sell, in kg: { copper_burnt: 0.8 }
    prices: {},        // today's scrapyard price per kg: { copper_burnt: 63 } (filled by src/market/prices.js)
    priceHistory: {},  // the last days' prices, oldest first: { copper_burnt: [60, 58, 63] }
    upgrades: {        // station levels (see GAME_DESIGN section 5); 0 = don't have it yet
      stove: 1,
      strippingBench: 1,
      electronicsBench: 1,
      chemLab: 1,
      powerTools: 1,
      generator: 0,
      storage: 1,
      radio: 1,
      garage: 1,
    },
  };
}

export const state = freshState();

// ---- Items (things like cables, counted in pieces) ----

export function addItem(itemId, count = 1) {
  if (!ITEMS[itemId]) throw new Error(`Unknown item: ${itemId}`); // catch typos early
  const entry = state.inventory.find((e) => e.item === itemId);
  if (entry) entry.count += count;
  else state.inventory.push({ item: itemId, count });
}

// Returns false (and changes nothing) if you don't have enough.
export function removeItem(itemId, count = 1) {
  const entry = state.inventory.find((e) => e.item === itemId);
  if (!entry || entry.count < count) return false;
  entry.count -= count;
  if (entry.count === 0) state.inventory.splice(state.inventory.indexOf(entry), 1);
  return true;
}

export function countItem(itemId) {
  return state.inventory.find((e) => e.item === itemId)?.count ?? 0;
}

export function inventoryWeight() {
  return state.inventory.reduce((kg, e) => kg + ITEMS[e.item].weightKg * e.count, 0);
}

// ---- Metals (processed, measured in kg) ----

export function addMetal(metalId, kg) {
  state.metals[metalId] = (state.metals[metalId] ?? 0) + kg;
}

// Returns false (and changes nothing) if you don't have enough.
export function removeMetal(metalId, kg) {
  const have = state.metals[metalId] ?? 0;
  if (have < kg - 1e-9) return false; // tiny tolerance for rounding
  const left = have - kg;
  if (left < 1e-9) delete state.metals[metalId];
  else state.metals[metalId] = left;
  return true;
}

// ---- Saving in the browser (when to save is decided in #19) ----

export function saveGame() {
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(state));
    return true;
  } catch {
    return false; // private window or storage blocked: the game still works, just doesn't save
  }
}

export function loadGame() {
  try {
    const saved = JSON.parse(localStorage.getItem(SAVE_KEY));
    if (!saved) return false;
    resetState();
    Object.assign(state, saved, { upgrades: { ...state.upgrades, ...saved.upgrades } });
    return true;
  } catch {
    return false;
  }
}

export function resetState() {
  Object.assign(state, freshState());
}
