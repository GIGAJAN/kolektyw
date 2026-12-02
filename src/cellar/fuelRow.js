// The "fuel canister" row of the upgrade shop (#90): shows the generator's tank and sells fuel.
// Kept out of upgradeShop.js so that file only gets a couple of lines. onBuy(result) re-draws the shop.
import { FUEL } from '../data/upgrades.js';
import { levelOf } from './upgrades.js';
import { buyFuel, fuelLeft, tankSize } from './power.js';

export function createFuelRow(onBuy) {
  const row = document.createElement('div');
  row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:10px 0;border-bottom:1px dashed #5a5040;';
  const have = levelOf('generator') >= 1;
  const info = document.createElement('div');
  info.style.flex = '1';
  info.innerHTML = '<b>Paliwo do generatora</b>' + (have
    ? ` <span style="opacity:.75">· w zbiorniku ${fuelLeft().toFixed(1)} / ${tankSize()} l</span><br>` +
      `<span style="opacity:.8;font-size:12px">Kanister ${FUEL.canisterLitres} l. Maszyny poz. 3 palą paliwo przy każdej pracy; bez paliwa chodzą po staremu.</span>`
    : '<br><span style="opacity:.8;font-size:12px">Najpierw kup generator.</span>');
  row.appendChild(info);
  if (have) {
    const b = document.createElement('button');
    b.textContent = `Kup kanister ${FUEL.canisterPrice} rub.`;
    b.style.cssText = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;' +
      'border-radius:3px;font:bold 13px monospace;white-space:nowrap;';
    b.addEventListener('click', () => onBuy(buyFuel()));
    row.appendChild(b);
  }
  return row;
}
