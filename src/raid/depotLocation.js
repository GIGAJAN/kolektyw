// The railway depot as a raid location (guards and dogs, at night).
// The place itself is in depot.js; the shared raid wiring is in raidLocation.js.
import { createDepot } from './depot.js';

export const depot = {
  id: 'depot',
  name: 'Zajezdnia (noc)',
  tier: 3,
  noVehicleNeeded: true, // reachable on foot from the start, whatever the garage holds
  blurb: 'Nocna zajezdnia kolejowa: drut trakcyjny, strażnicy i psy.',
  create: (ctx) => createDepot(ctx),
};
