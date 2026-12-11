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
import { ELEVATOR_STAGES } from './data/elevator.js';
import { EVENTS, FLAVOUR } from './data/news.js';
import { VEHICLES, START_VEHICLE } from './data/vehicles.js';
import { METALS } from './data/metals.js';
import { ORDERS } from './data/orders.js';
import { TOOLS } from './data/tools.js';
import { TIME } from './data/time.js';
import { CRAFTING } from './data/crafting.js';

const SAVE_KEY = 'zlomiarz-save-v1';
const LIGHT_GEAR_IDS = ['headlamp', 'filter_red', 'filter_cold']; // flashlight gear (data/flashlight.js), kept in state.tools

function freshState() {
  return {
    money: 0,          // roubles
    day: 1,            // in-game day; a new day starts when the world clock passes midnight (src/world/clock.js)
    minutes: TIME.startMinutes, // time of day, minutes after midnight (src/world/clock.js)
    worldSeed: Math.floor(Math.random() * 1e9), // this save's weather (src/world/weather.js)
    heat: 0,           // 0–100: how suspicious the neighbours are of the smoke (src/cellar/heat.js)
    summons: false,    // a summons to the militia (handcuffed by the old depot guard): +20 effective Heat until you pay at the Komisariat (src/cellar/komisariat.js)
    inventory: [],     // things stored in the cellar: [{ item: 'extension_cord', count: 2 }]
    metals: {},        // processed metal ready to sell, in kg: { copper_burnt: 0.8 }
    prices: {},        // today's scrapyard price per kg: { copper_burnt: 63 } (filled by src/market/prices.js)
    priceHistory: {},  // the last days' prices, oldest first: { copper_burnt: [60, 58, 63] }
    vehicle: START_VEHICLE, // id from src/data/vehicles.js: sets bag size and which map tiers you can reach
    elevator: { stage: 0, donated: {} }, // the space elevator's progress (src/elevator.js, data/elevator.js)
    crafted: {},       // what you made from steel, once each: { window_bars: true } (src/cellar/crafting.js, data/crafting.js)
    tools: [],         // tool ids you own (src/raid/tools.js, data/tools.js), also 'headlamp', 'filter_red', 'filter_cold'
    lightFilter: 'white', // the bulb/filter in your flashlight (src/raid/lightGear.js, data/flashlight.js)
    reputation: 0,     // 0-100 with the scrapyard owner: small price bonus, unlocks bigger orders (src/market/orders.js)
    // Special orders: offers = on the board today, active = accepted (with a due day), plus counters for the radio.
    orders: { active: [], offers: [], offeredDay: 0, nextId: 1, delivered: 0, missed: 0, notices: [] },
    news: { active: [], today: null }, // market events from the radio: active = [{ id, left, days, real }] (src/market/events.js)
    chemNotes: {},     // the chemical lab's recipe notebook: { gold: ['bath', 'temp', 'time'] } = what you've found out (src/minigames/chemLab.js)
    fuel: 0,           // litres of fuel in the generator's tank (src/cellar/power.js)
    upgrades: {        // station levels (see GAME_DESIGN section 5); 0 = don't have it yet
      stove: 1,
      strippingBench: 1,
      electronicsBench: 1,
      chemLab: 1,
      powerTools: 1,
      scrapStation: 1,   // the torch and anvil that melt steel scrap into steel (src/cellar/scrapStation.js, #341)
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

// ---- Saving in the browser (autosave is triggered from market/prices.js and market/scrapyard.js) ----

const SAVE_VERSION = 1; // bump when the saved shape changes in a way old saves can't cope with

// Playing in a friend's shared cellar (src/net/sharedCellar.js): your own save is left alone.
let savingEnabled = true;
export function setSavingEnabled(on) { savingEnabled = on; }

export function saveGame() {
  if (!savingEnabled) return false;
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify({ version: SAVE_VERSION, ...state }));
    return true;
  } catch {
    return false; // private window or storage blocked: the game still works, just doesn't save
  }
}

const isObj = (v) => v && typeof v === 'object' && !Array.isArray(v);
const isNum = (v) => typeof v === 'number' && Number.isFinite(v);

// Copies only valid saved values over fresh defaults, so fields added to
// freshState() later keep their defaults and a damaged save can't break the game.
function applySave(saved) {
  const fresh = freshState();
  if (isNum(saved.money)) fresh.money = saved.money;
  if (isNum(saved.day)) fresh.day = saved.day;
  if (isNum(saved.minutes) && saved.minutes >= 0 && saved.minutes < 1440) fresh.minutes = saved.minutes;
  if (isNum(saved.worldSeed)) fresh.worldSeed = saved.worldSeed;
  if (isNum(saved.heat)) fresh.heat = Math.max(0, Math.min(100, saved.heat));
  if (saved.summons === true) fresh.summons = true;
  if (Array.isArray(saved.inventory)) {
    fresh.inventory = saved.inventory.filter((e) => e && ITEMS[e.item] && isNum(e.count) && e.count > 0)
      .map((e) => ({ item: e.item, count: e.count }));
  }
  if (isObj(saved.metals)) {
    for (const [id, kg] of Object.entries(saved.metals)) if (isNum(kg) && kg > 0) fresh.metals[id] = kg;
  }
  if (isObj(saved.prices)) {
    for (const [id, p] of Object.entries(saved.prices)) if (isNum(p)) fresh.prices[id] = p;
  }
  if (isObj(saved.priceHistory)) {
    for (const [id, h] of Object.entries(saved.priceHistory)) {
      if (Array.isArray(h) && h.length > 0 && h.every(isNum)) fresh.priceHistory[id] = h;
    }
  }
  if (isObj(saved.news)) {
    if (Array.isArray(saved.news.active)) {
      fresh.news.active = saved.news.active
        .filter((a) => a && EVENTS.some((e) => e.id === a.id) && isNum(a.left) && a.left > 0 && isNum(a.days) && a.days >= a.left)
        .map((a) => ({ id: a.id, left: a.left, days: a.days, real: a.real !== false }));
    }
    const t = saved.news.today;
    if (isObj(t) && (t.kind === 'quiet' || (t.kind === 'event' && EVENTS.some((e) => e.id === t.id)) || (t.kind === 'flavour' && FLAVOUR.some((f) => f.id === t.id)))) {
      fresh.news.today = { kind: t.kind, id: t.id };
    }
  }
  if (Array.isArray(saved.tools)) fresh.tools = [...new Set(saved.tools.filter((id) => Object.hasOwn(TOOLS, id) || LIGHT_GEAR_IDS.includes(id)))];
  if (['white', 'red', 'cold'].includes(saved.lightFilter)) fresh.lightFilter = saved.lightFilter;
  if (isNum(saved.reputation)) fresh.reputation = Math.max(0, Math.min(ORDERS.maxRep, saved.reputation));
  if (isObj(saved.orders)) {
    const o = saved.orders;
    const order = (x, needDue) => isObj(x) && Number.isInteger(x.id) && ORDERS.templates.some((t) => t.id === x.tpl)
      && Object.hasOwn(METALS, x.metal) && isNum(x.kg) && x.kg > 0 && isNum(x.reward) && x.reward >= 0
      && Number.isInteger(x.days) && x.days > 0 && (!needDue || isNum(x.due));
    const keep = (x) => ({ id: x.id, tpl: x.tpl, metal: x.metal, kg: x.kg, reward: x.reward, days: x.days, ...(isNum(x.due) ? { due: x.due } : {}) });
    if (Array.isArray(o.active)) fresh.orders.active = o.active.filter((x) => order(x, true)).map(keep);
    if (Array.isArray(o.offers)) fresh.orders.offers = o.offers.filter((x) => order(x, false)).map(keep);
    if (Number.isInteger(o.offeredDay) && o.offeredDay >= 0) fresh.orders.offeredDay = o.offeredDay;
    if (Number.isInteger(o.nextId) && o.nextId >= 1) fresh.orders.nextId = o.nextId;
    // never reuse an id that is still on the board
    for (const x of [...fresh.orders.active, ...fresh.orders.offers]) fresh.orders.nextId = Math.max(fresh.orders.nextId, x.id + 1);
    if (Number.isInteger(o.delivered) && o.delivered >= 0) fresh.orders.delivered = o.delivered;
    if (Number.isInteger(o.missed) && o.missed >= 0) fresh.orders.missed = o.missed;
    if (Array.isArray(o.notices)) fresh.orders.notices = o.notices.filter((n) => typeof n === 'string').slice(0, 5);
  }
  if (isObj(saved.upgrades)) {
    for (const key of Object.keys(fresh.upgrades)) if (isNum(saved.upgrades[key])) fresh.upgrades[key] = saved.upgrades[key];
  }
  if (isObj(saved.chemNotes)) {
    for (const [metal, parts] of Object.entries(saved.chemNotes)) {
      if (Array.isArray(parts) && Object.hasOwn(METALS, metal)) fresh.chemNotes[metal] = [...new Set(parts.filter((p) => p === 'bath' || p === 'temp' || p === 'time'))];
    }
  }
  if (isObj(saved.crafted)) {
    for (const id of Object.keys(CRAFTING)) if (saved.crafted[id] === true) fresh.crafted[id] = true;
  }
  if (isNum(saved.fuel) && saved.fuel >= 0) fresh.fuel = Math.min(saved.fuel, 1000);
  if (Object.hasOwn(VEHICLES, saved.vehicle)) fresh.vehicle = saved.vehicle;
  if (isObj(saved.elevator)) {
    const st = saved.elevator.stage;
    if (Number.isInteger(st) && st >= 0 && st <= ELEVATOR_STAGES.length) fresh.elevator.stage = st;
    if (isObj(saved.elevator.donated)) {
      for (const [id, kg] of Object.entries(saved.elevator.donated)) if (isNum(kg) && kg > 0) fresh.elevator.donated[id] = kg;
    }
  }
  Object.assign(state, fresh);
}

// Replace the whole state with one received from the host of a shared cellar (checked like a save).
export function replaceState(snapshot) {
  if (isObj(snapshot)) applySave(snapshot);
}

// Returns true if a save was found and loaded; otherwise the state stays fresh.
export function loadGame() {
  try {
    const saved = JSON.parse(localStorage.getItem(SAVE_KEY));
    if (!isObj(saved) || saved.version !== SAVE_VERSION) return false;
    applySave(saved);
    return true;
  } catch {
    resetState(); // corrupt save: start fresh
    return false;
  }
}

// True if a save game is stored in this browser (the title screen shows "Kontynuuj" only then).
export function hasSave() {
  try { return localStorage.getItem(SAVE_KEY) !== null; } catch { return false; }
}

export function resetState() {
  Object.assign(state, freshState());
}

// On page load: "?newgame" wipes the save, otherwise continue where you left off.
try {
  const params = new URLSearchParams(location.search);
  if (params.has('newgame')) {
    localStorage.removeItem(SAVE_KEY);
    params.delete('newgame'); // so a reload doesn't wipe the new game again
    const query = params.toString();
    history.replaceState(null, '', location.pathname + (query ? '?' + query : '') + location.hash);
  } else {
    loadGame();
  }
} catch {
  // no storage / no address bar (e.g. a test): just stay fresh
}
