// Inspecting a cable (R): cut the end and look at the core.
// Copper is orange, aluminium silver, steel grey, lead dark grey.
// Look-alike cables (looksLike in items.js) only show their real name and
// weight after you've inspected them (or picked them up).
import { ITEMS } from '../data/items.js';

const CORE_WORDS = {
  copper: 'miedź (pomarańczowa)',
  aluminium: 'aluminium (srebrne)',
  steel: 'stal (szara)',
  lead: 'ołów (ciemnoszary)',
  brass: 'mosiądz (żółty)',
};

// What the player can tell about this cable lying in front of them.
export function labelFor(model) {
  const item = ITEMS[model.userData.itemId];
  const known = !item.looksLike || model.userData.inspected;
  return {
    name: known ? item.name : item.looksLike,
    weight: known ? `${item.weightKg} kg` : '? kg',
    known,
  };
}

// "Rdzeń: miedź (pomarańczowa)" or "Rdzeń: ołów (ciemnoszary) + miedź (pomarańczowa) + stal (szara)".
export function describeCore(itemId) {
  const metals = Object.entries(ITEMS[itemId].contains ?? {})
    .filter(([material]) => material !== 'plastic')
    .sort((a, b) => b[1] - a[1]) // most of it first
    .map(([material]) => CORE_WORDS[material] ?? material);
  return `Rdzeń: ${metals.join(' + ')}`;
}

// A short verdict, so you know whether it's worth the space in your bag.
export function verdict(itemId) {
  const { contains = {}, weightKg } = ITEMS[itemId];
  const copperShare = (contains.copper ?? 0) / weightKg;
  if (copperShare >= 0.6) return 'Dobry towar, dużo miedzi.';
  if (contains.aluminium && !contains.copper) return 'Samo aluminium. Tańsze niż miedź.';
  if (copperShare >= 0.3) return 'Sporo miedzi.';
  return 'Mało miedzi jak na tę wagę.';
}
