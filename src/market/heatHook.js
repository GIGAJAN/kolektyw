// Heat (police attention) is added by another feature (state.heat, src/cellar/heat.js).
// Until that exists this does nothing; once state.heat is a number it goes live.
import { state } from '../state.js';

export function addHeat(n) {
  if (typeof state.heat === 'number') state.heat = Math.min(100, state.heat + n);
}
