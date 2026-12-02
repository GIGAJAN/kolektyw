// Burning cable in the barrel stove: the insulation burns off and what's
// left is metal. Copper comes out as burnt copper (cheaper than bright
// copper from stripping). Other metals (aluminium, lead, steel) come out
// as themselves, and plastic is gone.
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state, removeItem, addMetal } from '../state.js';

// Which metal you get from each material inside a cable when it's burnt.
const BURNT = { copper: 'copper_burnt', plastic: null };

export function hasCablesToBurn() {
  return state.inventory.some((e) => ITEMS[e.item].kind === 'cable');
}

// Burns every cable in the cellar. Returns what happened, for the message:
// { pieces: 3, metals: { copper_burnt: 1.9, aluminium: 0.5 } }
export function burnAllCables() {
  const result = { pieces: 0, metals: {} };
  for (const entry of [...state.inventory]) {
    const item = ITEMS[entry.item];
    if (item.kind !== 'cable') continue;
    const count = entry.count;
    removeItem(entry.item, count);
    result.pieces += count;
    for (const [material, kg] of Object.entries(item.contains)) {
      const metal = material in BURNT ? BURNT[material] : material;
      if (!metal) continue; // plastic: burnt away
      if (!METALS[metal]) throw new Error(`Unknown metal after burning: ${metal}`);
      result.metals[metal] = (result.metals[metal] ?? 0) + kg * count;
    }
  }
  for (const [metal, kg] of Object.entries(result.metals)) addMetal(metal, kg);
  return result;
}
