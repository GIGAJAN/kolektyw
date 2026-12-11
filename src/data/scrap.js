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

// How loud pulling a piece out is, per tool (#339). `level` is the noise on the HAŁAS bar (0..1, x100; 1 = as loud as
// running): a guard hears level x ~32 m in the open on a quiet night (hearRunning 30-36 m), walls muffle it.
// `hold` = s the bar stays up after each clang (the grinder is one long whine, so it bridges the gap between events).
// kind 'grinder' = the same event as cutting thick cable (carries 50 m, guards.js / workerSight.js noiseRadius.grinder).
export const EXTRACT_NOISE = {
  hands:         { level: 0.7, hold: 0.6, kind: 'pickup' },   // ~22 m: dragging and banging steel rods and rims on gravel
  crowbar:       { level: 0.8, hold: 0.6, kind: 'pickup' },   // ~26 m: levering with a bar adds a metallic screech and sharp knocks
  wrench:        { level: 0.18, hold: 0.6, kind: 'pickup' },  // ~6 m: unscrewing nuts, a few small ratchet clicks
  angle_grinder: { level: 1.6, hold: 1.2, kind: 'grinder' },  // ~50 m: a cutting disc screams through steel, one of the loudest things on a night yard
};

// What you hear while pulling (one per clang, src/raid/scrapHeaps.js): a buffer from raidSounds.js, how loud, how fast/slow it is played.
export const EXTRACT_SOUND = {
  hands:         { buffer: 'creak', volume: 0.3,  rate: 1.0 },    // scraping metal
  crowbar:       { buffer: 'creak', volume: 0.4,  rate: 0.8 },    // lower and harder: a bar groaning
  wrench:        { buffer: 'click', volume: 0.22, rate: 0.7 },    // small ratchet clicks
  angle_grinder: { buffer: 'grind', volume: 0.55, rate: 1.0 },    // the same whine as cutting a thick cable
};

/** Seconds to pull `itemId` out with `toolId` ('hands' for none), or null if it can't be done. */
export function extractSeconds(itemId, toolId = 'hands') {
  return EXTRACT_SECONDS[itemId]?.[toolId] ?? null;
}

/** Roubles for selling a raw scrap piece as it is. */
export function rawScrapValue(itemId) {
  return ITEMS[itemId].weightKg * SCRAP.pricePerKg;
}
