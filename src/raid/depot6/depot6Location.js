// Depot 6 (the sketch, #376 / docs/DEPOT6_BUILD.md): a debug-only raid place for building the new works step by step.
// The place itself is in depot6.js.
import { createDepot6 } from './depot6.js';

export const depot6 = {
  id: 'depot6',
  name: 'Zajezdnia 6 (szkic)',
  tier: 3,
  noVehicleNeeded: true,
  blurb: 'Szkic nowej zajezdni: zakład, plac garaży, bocznica. Tylko do testów.',
  create: (ctx) => createDepot6(ctx),
};
