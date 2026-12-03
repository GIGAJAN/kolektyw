// Special orders from the scrapyard owner ("I need 50 kg of brass by Friday, I'll pay double")
// and the reputation they build. Numbers and flavour lines: src/data/orders.js.
// Saved in state.orders (see state.js): offers = today's board, active = accepted orders,
// each { id, tpl, metal, kg, reward, days, due? }. due = last day you may still deliver.
// state.reputation (0-100) gives a small price bonus at the official scrapyard.
import { ORDERS } from '../data/orders.js';
import { METALS } from '../data/metals.js';
import { state, removeMetal } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { playOrderSound } from './orderSounds.js';

const templateOf = (order) => ORDERS.templates.find((t) => t.id === order.tpl);
const rand = (a, b) => a + Math.floor(Math.random() * (b - a + 1));
const clampRep = (n) => Math.max(0, Math.min(ORDERS.maxRep, n));

export const lineOf = (order) => templateOf(order)?.line ?? '';
export const haveFor = (order) => state.metals[order.metal] ?? 0;
export const canDeliver = (order) => haveFor(order) >= order.kg - 1e-9;
export const daysLeft = (order) => order.due - state.day;

// Official scrapyard price multiplier from reputation, e.g. 1.03 = +3%.
export const priceBonus = () => 1 + state.reputation * ORDERS.priceBonusPerPoint;

// How many orders you may carry at once at your reputation.
export function maxActive() {
  return ORDERS.slots.reduce((n, s) => (state.reputation >= s.minRep ? s.n : n), 1);
}

// Rolls today's offers once per in-game day (called when the screen opens).
export function ensureOffers() {
  const o = state.orders;
  if (o.offeredDay === state.day) return;
  o.offeredDay = state.day;
  o.offers = [];
  const taken = new Set(o.active.map((a) => a.tpl));
  const pool = ORDERS.templates.filter((t) => t.minRep <= state.reputation && !taken.has(t.id));
  for (let i = 0; i < ORDERS.offersPerDay && pool.length; i++) {
    const total = pool.reduce((s, t) => s + t.weight, 0);
    let roll = Math.random() * total;
    const t = pool.find((p) => (roll -= p.weight) < 0) ?? pool[pool.length - 1];
    pool.splice(pool.indexOf(t), 1);
    const kg = Math.max(1, Math.round(rand(...t.kg) * (1 + state.reputation * ORDERS.kgGrowthPerPoint)));
    // The reward is fixed now, from the board price (so a price swing can't cheat you).
    const price = state.prices[t.metal] ?? METALS[t.metal].pricePerKg;
    o.offers.push({ id: o.nextId++, tpl: t.id, metal: t.metal, kg, reward: Math.round(kg * price * t.mult), days: rand(...t.days) });
  }
  autosave();
}

// Accept an offer. Returns false when your slots are full.
export function acceptOrder(id) {
  const o = state.orders;
  const offer = o.offers.find((x) => x.id === id);
  if (!offer || o.active.length >= maxActive()) return false;
  o.offers.splice(o.offers.indexOf(offer), 1);
  o.active.push({ ...offer, due: state.day + offer.days });
  autosave();
  playOrderSound('accepted');
  return true;
}

export function declineOrder(id) {
  const o = state.orders;
  o.offers = o.offers.filter((x) => x.id !== id);
  autosave();
}

// Hand over the metal from storage. Returns the reward paid (0 if you can't).
export function deliverOrder(id) {
  const o = state.orders;
  const order = o.active.find((x) => x.id === id);
  if (!order || !canDeliver(order) || !removeMetal(order.metal, order.kg)) return 0;
  o.active.splice(o.active.indexOf(order), 1);
  state.money += order.reward;
  state.reputation = clampRep(state.reputation + (templateOf(order)?.rep ?? 0));
  o.delivered += 1;
  autosave();
  playOrderSound('delivered');
  return order.reward;
}

// Call when a new day starts (prices.js advanceDay): orders past their due day are lost.
export function expireOrders() {
  const o = state.orders;
  const late = o.active.filter((a) => a.due < state.day);
  if (late.length === 0) return;
  o.active = o.active.filter((a) => a.due >= state.day);
  for (const a of late) {
    const lose = templateOf(a)?.lose ?? 5;
    state.reputation = clampRep(state.reputation - lose);
    o.missed += 1;
    o.notices.push(`Nie dowiozłeś na czas: ${a.kg} kg (${METALS[a.metal].name}). Reputacja −${lose}.`);
  }
  o.notices = o.notices.slice(-5);
}

// Messages about orders that expired while you were away (shown once, then cleared).
export function takeNotices() {
  const list = state.orders.notices;
  if (list.length === 0) return [];
  state.orders.notices = [];
  autosave();
  playOrderSound('missed');
  return list;
}
