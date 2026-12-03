// Your flashlight gear: the lamp (hand flashlight or the headlamp upgrade) and
// the bulb/filter in it (a sidegrade). Owning something puts its id in
// state.tools ('headlamp', 'filter_red', 'filter_cold'); the filter you've put
// in is state.lightFilter. Numbers live in src/data/flashlight.js.
import { state } from '../state.js';
import { LAMPS, FILTERS } from '../data/flashlight.js';
import { autosave } from '../ui/savedFlash.js';

const owns = (id) => state.tools.includes(id);
export const hasHeadlamp = () => owns('headlamp');
export const currentLamp = () => (hasHeadlamp() ? LAMPS.headlamp : LAMPS.hand);
export const ownsFilter = (f) => f === 'white' || owns(`filter_${f}`);
export const currentFilterId = () => (FILTERS[state.lightFilter] && ownsFilter(state.lightFilter) ? state.lightFilter : 'white');
export const currentFilter = () => FILTERS[currentFilterId()];

const rub = (n) => `${Math.ceil(n)} rub.`;
function pay(id, price, name) {
  if (owns(id)) return { ok: false, message: 'Już to masz.' };
  if (state.money < price) return { ok: false, message: `Za mało pieniędzy: brakuje ${rub(price - state.money)}` };
  state.money -= price;
  state.tools.push(id);
  autosave();
  return { ok: true, message: `Kupiono: ${name}!` };
}

export const buyHeadlamp = () => pay('headlamp', LAMPS.headlamp.price, LAMPS.headlamp.name);

// Buying a filter also puts it straight in.
export function buyFilter(f) {
  const r = pay(`filter_${f}`, FILTERS[f].price, FILTERS[f].name);
  if (r.ok) state.lightFilter = f;
  return r;
}

export function useFilter(f) {
  if (!ownsFilter(f)) return false;
  state.lightFilter = f;
  autosave();
  return true;
}

// The beam's colour: the plain bulb takes the lamp's own tint (the hand torch is yellowish), a coloured bulb its own.
export const beamColor = () => (currentFilterId() === 'white' ? currentLamp().color : currentFilter().color);
// 'retro' (uneven hand-torch beam) or 'clean': the cold bulb always gives a clean one.
export const beamCookie = () => (currentFilterId() === 'cold' ? 'clean' : currentLamp().cookie);
