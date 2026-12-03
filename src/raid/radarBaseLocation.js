// Military radar base: a generated location, tier 4 (needs the UAZ). A bunker
// of control rooms and racks of military boards (gold, palladium) inside a fenced
// compound with a big lattice antenna. Dangers: soldiers on patrol, mines in the
// field, a radiation hot room. Needs bolt cutters for the gate, or a long walk to a gap.
import { makeGeneratedLocation } from './generator/generatedLocation.js';

export const radarBase = makeGeneratedLocation({
  id: 'radarBase',
  name: 'Baza radarowa',
  tier: 4,
  blurb: 'Wojskowa baza za płotem: stalowa antena, bunkier pełen płyt ze złotem i palladem. Żołnierze na patrolu, miny w polu i pokój, który świeci. Przyda się nożyce i dobre oko.',
  type: 'radarBase',
  soundsLike: 'building',
});
