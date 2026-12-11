// The list of raid locations. To add a new one: make a file in src/raid/ that
// exports a location (see testBuildingLocation.js for the shape), then import
// it here and add it to the list. Nothing else needs to change.
// The first one is where the cellar door leads (the game itself starts in the cellar).
import { testBuilding } from './testBuildingLocation.js';
import { depot } from './depot2/depot2Location.js';
import { kolkhoz } from './kolkhozLocation.js';
import { panelBlock } from './panelBlockLocation.js';
import { phoneExchange } from './phoneExchangeLocation.js';
import { radarBase } from './radarBaseLocation.js';
import { depot6 } from './depot6/depot6Location.js';
import { DEBUG } from '../debug.js';

export const RAID_LOCATIONS = [
  testBuilding,
  depot,
  kolkhoz, // generated: a new building every raid
  panelBlock,
  phoneExchange,
  radarBase, // tier 4: soldiers, mines, radiation, military boards
  ...(DEBUG ? [depot6] : []), // the depot sketch (#376): only with ?debug, so players don't see it and don't pay its build time
];
