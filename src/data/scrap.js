// Raw steel scrap (#337): the numbers behind the "scrap -> steel -> elevator" plan.
// The pieces themselves (weights, steel inside) live in items.js with kind 'scrap'.
import { ITEMS } from './items.js';

export const SCRAP = {
  pricePerKg: 1.5,      // roubles per kg of raw scrap at the scrapyard (clean steel from metals.js pays 2)
  yield: 0.85,          // melting scrap down gives this share of its weight as steel (#341)
  yieldUpgraded: 0.92,  // ...with the station upgrade
};

// Ids of all scrap pieces, for loot tables and the cellar station.
export const SCRAP_IDS = Object.keys(ITEMS).filter((id) => ITEMS[id].kind === 'scrap');

// How a piece is pulled out of a heap (#340): seconds per tool, null = impossible with it.
// 'hands' is the bare-hands default; the other keys are tool ids from tools.js (crowbar and
// wrench are added there in #340). A tool you don't own is simply skipped.
export const EXTRACT_SECONDS = {
  scrap_rod:      { hands: 3,    crowbar: 2,    wrench: 1.5, angle_grinder: 1.5 },
  scrap_radiator: { hands: 6,    crowbar: 3,    wrench: 1.5, angle_grinder: 2 },   // wrench: just unscrew it
  scrap_rim:      { hands: 4,    crowbar: 2.5,  wrench: 1.5, angle_grinder: 2 },   // wrench: wheel nuts
  scrap_beam:     { hands: null, crowbar: 10,   wrench: null, angle_grinder: 5 },
};

// How loud pulling a piece out is, per tool. Relative numbers (0 = silent, 1 = a medium clang);
// #339 turns them into real noise radii and tunes them.
export const EXTRACT_NOISE = {
  hands:         0.6,
  crowbar:       0.7,
  wrench:        0.25,
  angle_grinder: 1.6,
};

/** Seconds to pull `itemId` out with `toolId` ('hands' for none), or null if it can't be done. */
export function extractSeconds(itemId, toolId = 'hands') {
  return EXTRACT_SECONDS[itemId]?.[toolId] ?? null;
}

/** Roubles for selling a raw scrap piece as it is. */
export function rawScrapValue(itemId) {
  return ITEMS[itemId].weightKg * SCRAP.pricePerKg;
}
