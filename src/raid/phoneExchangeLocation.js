// Telephone exchange: a generated location, tier 2. Long relay halls with rack
// rows, cable trays full of thin telephone cable, a dark vault below.
// Dangers: darkness (dim lamps, near fog) and rotten floor patches
// (src/raid/hazards/rotFloor.js).
import { makeGeneratedLocation } from './generator/generatedLocation.js';

export const phoneExchange = makeGeneratedLocation({
  id: 'phoneExchange',
  name: 'Centrala telefoniczna',
  tier: 2,
  blurb: 'Hale przekaźników i korytka pełne cienkiego kabla telefonicznego. Ciemno, a pod butami czai się zbutwiała podłoga.',
  type: 'phoneExchange',
  soundsLike: 'building',
});
