// Upgrade logic: which level a station has, what that level does, and buying.
// Prices and effects live in src/data/upgrades.js.
import { UPGRADES } from '../data/upgrades.js';
import { state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { isPowered } from './power.js';

export const levelOf = (station) => state.upgrades[station] ?? 1;

// The numbers for the level the station has now, e.g. effectsOf('stove').burnSeconds.
// An electric level (data: `electric`) without generator fuel gives its `unpowered` numbers instead.
export function effectsOf(station) {
  const levels = UPGRADES[station].levels;
  const level = levels[levelOf(station)] ?? levels[1];
  return level.electric && !isPowered() ? level.electric.unpowered : level.effects;
}

// The next level's definition (with .price), or null at the top.
export const nextLevelOf = (station) => UPGRADES[station].levels[levelOf(station) + 1] ?? null;

// Tries to buy the next level. Returns { ok, message } (message in Polish, ready to show).
export function buyUpgrade(station) {
  const next = nextLevelOf(station);
  if (!next) return { ok: false, message: 'To już najwyższy poziom.' };
  if (state.money < next.price) {
    return { ok: false, message: `Za mało pieniędzy: brakuje ${Math.ceil(next.price - state.money)} rub.` };
  }
  state.money -= next.price;
  state.upgrades[station] = levelOf(station) + 1;
  autosave();
  return { ok: true, message: `Kupiono: ${next.name}!` };
}
