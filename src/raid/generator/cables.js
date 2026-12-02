// What lies in a room: cable (and rarely a small valuable) rolled from the
// loot table of the location type (src/data/loot.js), scaled by how rich the
// room template is. Returns a list of item ids.
import { LOOT } from '../../data/loot.js';
import { ITEMS } from '../../data/items.js';

export function chooseLoot(rng, lootType, tplName) {
  const table = LOOT.types[lootType];
  const mult = LOOT.roomMultiplier[tplName] ?? 1;
  const known = (entries) => entries.filter(([id]) => ITEMS[id]); // skip ids that don't exist (yet)
  const cables = known(table.cables);
  const valuables = known(LOOT.valuables);

  // Average pieces for this room, rounded up or down by chance so 0.6 means "sometimes one".
  const [lo, hi] = table.perRoom;
  const wanted = rng.range(lo, hi + 1) * mult;
  let n = Math.floor(wanted) + (rng.chance(wanted % 1) ? 1 : 0);
  if (!cables.length) n = 0;
  const out = [];
  for (let i = 0; i < n; i++) out.push(rng.weighted(cables));
  if (valuables.length && rng.chance(table.valuableChance * mult)) out.push(rng.weighted(valuables));
  return out;
}
