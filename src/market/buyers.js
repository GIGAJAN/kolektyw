// The extra buyers in the city: the pawnshop and the shady garage.
// They are opened from the landline phone in the cellar (src/cellar/phone.js).
import { createLombard } from './lombard.js';
import { createGarage } from './garage.js';

export function createBuyers() {
  const panels = { pawnshop: createLombard(), garage: createGarage() };
  return {
    open(name) { panels[name]?.open(); },
    closeAll() { Object.values(panels).forEach((p) => p.close()); },
    get isOpen() { return Object.values(panels).some((p) => p.isOpen); },
  };
}
