// Steel crafting logic (#342): what is made, making it, and the numbers other code reads
// (police share, car capacity, ledge reach). Recipes live in src/data/crafting.js.
import { CRAFTING } from '../data/crafting.js';
import { state, removeMetal } from '../state.js';
import { autosave } from '../ui/savedFlash.js';

export const isCrafted = (id) => state.crafted?.[id] === true;
export const steelKg = () => state.metals.steel ?? 0;

// Returns { ok, message } (Polish, ready to show).
export function craft(id) {
  const r = CRAFTING[id];
  if (!r) return { ok: false, message: 'Nie ma takiego przepisu.' };
  if (isCrafted(id)) return { ok: false, message: 'To już zrobione.' };
  if (steelKg() < r.steel - 1e-9) return { ok: false, message: `Za mało stali: brakuje ${(r.steel - steelKg()).toFixed(1)} kg.` };
  removeMetal('steel', r.steel);
  state.crafted[id] = true;
  autosave();
  return { ok: true, message: `Zrobiono: ${r.name} (−${r.steel} kg stali)` };
}

// Product of the "militia takes less" factors of everything made.
export function raidShareMult() {
  let m = 1;
  for (const [id, r] of Object.entries(CRAFTING)) if (r.shareMult && isCrafted(id)) m *= r.shareMult;
  return m;
}

// Extra kg the given car carries because of what you made (the Lada's roof rack).
export function extraCarryKg(vehicleId) {
  let kg = 0;
  for (const [id, r] of Object.entries(CRAFTING)) if (r.bonusKg && r.vehicle === vehicleId && isCrafted(id)) kg += r.bonusKg;
  return kg;
}

// How high you can reach onto the "friends only" ledge alone, or 0 without the rope ladder.
export const ropeReachM = () => (isCrafted('rope_ladder') ? CRAFTING.rope_ladder.reachM : 0);
