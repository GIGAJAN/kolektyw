// Which raid locations you can travel to, and what unlocks the rest.
// Tier 1 is open from the start; higher tiers need a better vehicle from the
// garage (src/data/vehicles.js, src/cellar/garage.js).
import { canReachTier, vehicleForTier } from './garage.js';

export const tierOf = (loc) => loc.tier ?? 1;

// Returns { locked, need }: `need` is the cheapest vehicle that opens it ('' if none needed).
export function accessOf(loc) {
  const tier = tierOf(loc);
  const need = tier <= 1 ? '' : (vehicleForTier(tier)?.name ?? '');
  return { locked: !canReachTier(tier), need };
}
