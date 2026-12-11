// Garage logic (#24): which vehicle you own, what it carries and where it can
// go. Numbers live in src/data/vehicles.js; the owned vehicle id is saved in
// state.vehicle. Buying is a one-way upgrade (bicycle -> Lada -> UAZ).
import { VEHICLES, START_VEHICLE } from '../data/vehicles.js';
import { PLAYER } from '../data/player.js';
import { state } from '../state.js';
import { extraCarryKg } from './crafting.js';
import { autosave } from '../ui/savedFlash.js';

const ORDER = Object.keys(VEHICLES);

export const currentVehicle = () => VEHICLES[state.vehicle] ?? VEHICLES[START_VEHICLE];
export const vehicleId = () => (VEHICLES[state.vehicle] ? state.vehicle : START_VEHICLE);

// Bag size on a raid: the base bag plus what the vehicle adds.
const BASE_BAG_KG = PLAYER.bagCapacityKg;
export const carryCapacityKg = () => BASE_BAG_KG + currentVehicle().bonusKg + extraCarryKg(vehicleId());

// The raid code reads PLAYER.bagCapacityKg (bag.js, pickup.js), so make that
// number follow the vehicle instead of editing those files. This runs when the
// cellar loads, i.e. at game start.
Object.defineProperty(PLAYER, 'bagCapacityKg', { get: carryCapacityKg, enumerable: true, configurable: true });

export const canReachTier = (tier) => tier <= currentVehicle().maxTier;

// The cheapest vehicle that reaches a tier (for "you need ..." texts), or null.
export function vehicleForTier(tier) {
  const id = ORDER.find((v) => VEHICLES[v].maxTier >= tier);
  return id ? VEHICLES[id] : null;
}

export const ownsVehicle = (id) => ORDER.indexOf(id) <= ORDER.indexOf(vehicleId());

// Returns { ok, message } (Polish, ready to show).
export function buyVehicle(id) {
  const v = VEHICLES[id];
  if (!v) return { ok: false, message: 'Nie ma takiego pojazdu.' };
  if (ownsVehicle(id)) return { ok: false, message: 'Już to masz (albo coś lepszego).' };
  if (state.money < v.price) return { ok: false, message: `Za mało pieniędzy: brakuje ${Math.ceil(v.price - state.money)} rub.` };
  state.money -= v.price;
  state.vehicle = id;
  autosave();
  return { ok: true, message: `Kupiono: ${v.name}!` };
}

export const vehicleIds = () => ORDER;
