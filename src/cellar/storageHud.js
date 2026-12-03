// Cellar screen, top-left: what you've got stored. Cables (in pieces) and
// metal ready to sell (in kg). Only shown while you're in the cellar.
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state } from '../state.js';
import { currentVehicle, carryCapacityKg } from './garage.js';

const kg = (n) => String(Math.round(n * 10) / 10);

export function createStorageHud() {
  const box = document.createElement('div');
  box.style.cssText = `
    position: fixed; left: 16px; top: 44px; pointer-events: none; display: none;
    color: #ddd6c4; font: 13px/1.45 monospace; text-shadow: 0 0 6px #000;`;
  document.body.appendChild(box);
  let shown = '';

  function text() {
    const lines = [`${currentVehicle().icon} ${currentVehicle().name} · udźwig ${carryCapacityKg()} kg`, '📦 W piwnicy:'];
    if (state.inventory.length === 0) lines.push('  (brak kabli)');
    for (const e of state.inventory) lines.push(`  ${e.count}× ${ITEMS[e.item].name}`);
    const metals = Object.entries(state.metals);
    if (metals.length) {
      lines.push('🔩 Metal do sprzedania:');
      for (const [id, amount] of metals) lines.push(`  ${kg(amount)} kg ${METALS[id].name}`);
    }
    return lines.join('\n');
  }

  return {
    // Cheap to call every frame: only touches the page when something changed.
    update() {
      const t = text();
      if (t !== shown) {
        shown = t;
        box.style.whiteSpace = 'pre';
        box.textContent = t;
      }
    },
    show(visible) {
      box.style.display = visible ? 'block' : 'none';
    },
  };
}
