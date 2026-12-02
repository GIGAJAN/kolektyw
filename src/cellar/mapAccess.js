// Which raid locations you can travel to, and what unlocks the rest.
// Tier 1 is open from the start. Higher tiers will be gated by your vehicle
// (the garage, issue #24); until then everything is reachable but the
// requirement is already shown on the map.

// What a tier asks for, in words (shown on the map).
const NEEDS = {
  2: 'Lada 2105 (garaż)',
  3: 'Lada 2105 (garaż)',
  4: 'Furgon UAZ (garaż)',
};

export const tierOf = (loc) => loc.tier ?? 1;

// Returns { locked, need } for a location; `need` is '' for tier 1.
export function accessOf(loc) {
  return { locked: false, need: NEEDS[tierOf(loc)] ?? '' };
}
