// Turning cable into metal in the cellar. Two ways:
//   burning (barrel stove): fast, copper comes out as burnt copper, plastic burns off
//   stripping (bench):      slow, copper comes out as bright copper (pays more), plastic is thrown out
// Other metals inside (aluminium, lead, steel) come out as themselves either way.
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state, removeItem, addMetal } from '../state.js';

export function hasCables() {
  return state.inventory.some((e) => ITEMS[e.item].kind === 'cable');
}

// One kind of cable, `count` pieces of it. copperAs: 'copper_burnt' or 'copper_bright'.
// Returns the metal you got, e.g. { copper_bright: 0.8 }.
export function processCable(itemId, count, copperAs) {
  if (!removeItem(itemId, count)) return {};
  const got = {};
  for (const [material, kg] of Object.entries(ITEMS[itemId].contains)) {
    if (material === 'plastic') continue; // burnt away or thrown out
    const metal = material === 'copper' ? copperAs : material;
    if (!METALS[metal]) throw new Error(`Unknown metal after processing: ${metal}`);
    got[metal] = (got[metal] ?? 0) + kg * count;
  }
  for (const [metal, kg] of Object.entries(got)) addMetal(metal, kg);
  return got;
}

// Burns every cable in the cellar.
// Returns { pieces: 3, metals: { copper_burnt: 1.9, ... }, plasticKg: 3.1 } (plastic = smoke).
export function burnAllCables() {
  const result = { pieces: 0, metals: {}, plasticKg: 0 };
  for (const entry of [...state.inventory]) {
    if (ITEMS[entry.item].kind !== 'cable') continue;
    const count = entry.count;
    result.pieces += count;
    result.plasticKg += (ITEMS[entry.item].contains.plastic ?? 0) * count;
    addUp(result.metals, processCable(entry.item, count, 'copper_burnt'));
  }
  return result;
}

// The next single cable to strip on the bench (the one with the most copper first).
export function nextCableToStrip() {
  const cables = state.inventory.filter((e) => ITEMS[e.item].kind === 'cable');
  cables.sort((a, b) => (ITEMS[b.item].contains.copper ?? 0) - (ITEMS[a.item].contains.copper ?? 0));
  return cables[0]?.item ?? null;
}

export function countCables() {
  return state.inventory.reduce((n, e) => n + (ITEMS[e.item].kind === 'cable' ? e.count : 0), 0);
}

export function addUp(total, more) {
  for (const [metal, kg] of Object.entries(more)) total[metal] = (total[metal] ?? 0) + kg;
  return total;
}
