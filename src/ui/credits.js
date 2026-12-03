// The "Autorzy" screen: the same credits text the ending rolls (src/data/credits.js).
import { CREDITS } from '../data/credits.js';
import { modal, COLORS } from './menuKit.js';

export function openCredits(z = 40) {
  return modal(z, 'Autorzy', (body) => {
    body.style.cssText += ';text-align:center;gap:4px;';
    for (const row of CREDITS) {
      if (row.big) continue; // the title is already the heading
      const d = document.createElement('div');
      if (row.head) d.style.cssText = `font:bold 14px monospace;letter-spacing:3px;color:${COLORS.brass};text-transform:uppercase;margin-top:10px`;
      else if (row.line) d.style.cssText = 'font-size:16px';
      else if (row.small) d.style.cssText = 'font-size:12px;opacity:.7';
      else d.style.height = '10px';
      d.textContent = row.head ?? row.line ?? row.small ?? '';
      body.appendChild(d);
    }
  });
}
