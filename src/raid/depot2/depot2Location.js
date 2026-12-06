// The depot as a raid location (guards and dogs, at night): the rebuilt one (#311, docs/DEPOT_REBUILD.md) that
// replaced the first depot in #314. The place itself is in depot2.js; the shared raid wiring is in raidLocation.js.
import { createDepot2 } from './depot2.js';

export const depot = {
  id: 'depot', // the old id, so saves, the cellar map, multiplayer and the night-yard sounds keep working
  name: 'Zajezdnia (noc)',
  tier: 3,
  noVehicleNeeded: true, // reachable on foot from the start, whatever the garage holds
  blurb: 'Nocna zajezdnia: dworzec, hala warsztatowa, cmentarz wagonów, strażnicy i pies na łańcuchu.',
  create: (ctx) => createDepot2(ctx),
};
