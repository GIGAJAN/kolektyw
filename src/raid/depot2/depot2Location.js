// The new depot (#311, docs/DEPOT_REBUILD.md) as a raid location. Only reachable with ?debug&scene=depot2 while it is
// being built: it is NOT in locations.js, so the cellar map does not show it. The place itself is in depot2.js.
import { createDepot2 } from './depot2.js';

export const depot2 = {
  id: 'depot2',
  name: 'Zajezdnia 2 (budowa)',
  tier: 3,
  noVehicleNeeded: true,
  blurb: 'Nowa zajezdnia, szkielet z szarych brył.',
  soundsLike: 'depot', // night railway yard ambience from the old depot
  create: (ctx) => createDepot2(ctx),
};
