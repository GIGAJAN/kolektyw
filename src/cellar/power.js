// The generator's fuel (#90). Electric station levels (the ones with `electric` in
// src/data/upgrades.js) only work at full power while the tank has fuel; every use burns some.
// Kept free of other cellar imports so upgrades.js can ask "is there power?" without a loop.
import { UPGRADES, FUEL } from '../data/upgrades.js';
import { state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';

const generatorLevel = () => state.upgrades.generator ?? 0;
const generatorFx = () => (UPGRADES.generator.levels[generatorLevel()] ?? UPGRADES.generator.levels[0]).effects;

export const tankSize = () => generatorFx().tank;
export const fuelLeft = () => Math.min(state.fuel, tankSize());
// True when a generator stands in the cellar and still has fuel.
export const isPowered = () => generatorLevel() >= 1 && state.fuel > 1e-9;

// Burns the fuel one use of an electric station costs. Call it AFTER the work, so the last
// drop still powers the job it was spent on. Does nothing for hand-powered levels.
export function burnFuel(station, uses = 1) {
  const levels = UPGRADES[station].levels;
  const electric = levels[state.upgrades[station] ?? 1]?.electric;
  if (!electric || !isPowered()) return 0;
  const burnt = Math.min(state.fuel, electric.fuelPerUse * generatorFx().burnMult * uses);
  state.fuel -= burnt;
  autosave();
  return burnt;
}

// A line to show when an electric machine is running on its hand-powered fallback, else ''.
export function noPowerNote(station) {
  const level = UPGRADES[station].levels[state.upgrades[station] ?? 1];
  if (!level?.electric || isPowered()) return '';
  return generatorLevel() >= 1
    ? 'Generator bez paliwa: maszyna działa po staremu. Kup kanister w katalogu.'
    : 'Brak generatora: maszyna działa po staremu. Kup agregat w katalogu.';
}

// Shop: pour one canister into the tank. Returns { ok, message } in Polish.
export function buyFuel() {
  const room = tankSize() - state.fuel;
  if (generatorLevel() < 1) return { ok: false, message: 'Najpierw kup generator.' };
  if (room < 0.5) return { ok: false, message: 'Zbiornik jest pełny.' };
  if (state.money < FUEL.canisterPrice) return { ok: false, message: `Za mało pieniędzy: brakuje ${Math.ceil(FUEL.canisterPrice - state.money)} rub.` };
  const litres = Math.min(FUEL.canisterLitres, room);
  state.money -= FUEL.canisterPrice * (litres / FUEL.canisterLitres); // a part-filled canister costs a part
  state.fuel += litres;
  autosave();
  return { ok: true, message: `Zalano ${Math.round(litres * 10) / 10} l paliwa.` };
}
