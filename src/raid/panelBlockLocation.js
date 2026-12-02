// Panel block (khrushchyovka): a generated location, tier 1. Stairwell, landings,
// flats (kitchen, rooms, bathroom), wiring torn from walls, old TVs and fridges.
// Danger: noise near residents' doors (src/raid/hazards/residents.js).
import { makeGeneratedLocation } from './generator/generatedLocation.js';

export const panelBlock = makeGeneratedLocation({
  id: 'panelBlock',
  name: 'Blok z wielkiej płyty',
  tier: 1,
  blurb: 'Pięć pięter wielkiej płyty: kable wyrwane ze ścian, stare telewizory i lodówki. Za drzwiami mieszkańcy, którzy słyszą każdy twój krok.',
  type: 'panelBlock',
  soundsLike: 'building',
});
