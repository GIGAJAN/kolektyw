// The extra buyers in the city: the pawnshop and the shady garage.
// Their buttons sit in a row left of the "Skup złomu" button, in the cellar only.
import { createLombard } from './lombard.js';
import { createGarage } from './garage.js';

export function createBuyers() {
  const panels = [createLombard(), createGarage()];
  const bar = document.createElement('div');
  bar.style.cssText = 'position:fixed;top:82px;right:168px;z-index:10;display:none;gap:8px;';
  for (const p of panels) bar.appendChild(p.button);
  document.body.appendChild(bar);
  for (const p of panels) p.button.style.display = 'block';
  return {
    showButtons(visible) {
      bar.style.display = visible ? 'flex' : 'none';
      if (!visible) panels.forEach((p) => p.close());
    },
    get isOpen() { return panels.some((p) => p.isOpen); },
  };
}
