// The Komisariat: where you pay off a militia summons (wezwanie na milicję).
// You get the summons when the old depot guard (МУСОР) handcuffs you (src/raid/depot.js); while
// it is unpaid, Heat counts +POLICE.summonsHeat higher (heat.js effectiveHeat). The only way to
// clear it is to pay POLICE.summonsBribe rubles here. The panel lives on the map screen.
import { POLICE } from '../data/police.js';
import { state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;

export const hasSummons = () => !!state.summons;

// Pays the bribe. Returns { ok, message }; changes nothing if you can't pay.
export function paySummons() {
  if (!state.summons) return { ok: false, message: 'Nie masz żadnego wezwania.' };
  if (state.money < POLICE.summonsBribe) return { ok: false, message: `Brakuje ci pieniędzy: potrzeba ${rub(POLICE.summonsBribe)}` };
  state.money -= POLICE.summonsBribe;
  state.summons = false;
  autosave();
  return { ok: true, message: 'Dyżurny chowa kopertę. „Wezwanie? Jakie wezwanie?”' };
}

// onChanged: the map redraws (money, Heat). sfx: { shopBuy, shopFail }.
export function createKomisariatPanel(onChanged = () => {}, sfx = {}) {
  const el = document.createElement('div');
  el.style.cssText = 'margin-top:12px;border-top:2px solid #5a4632;padding-top:8px';
  let message = '', good = false;

  function render() {
    el.replaceChildren();
    const title = document.createElement('div');
    title.style.cssText = 'font:bold 16px monospace;color:#e0b25a';
    title.textContent = 'KOMISARIAT';
    el.appendChild(title);
    const row = document.createElement('div');
    row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:6px 0';
    const text = document.createElement('div');
    text.style.cssText = 'flex:1;opacity:.85;font-size:13px';
    if (state.summons) {
      text.textContent = `Masz wezwanie na milicję (zakuty na bocznicy). Dopóki go nie załatwisz, Heat jest o ${POLICE.summonsHeat} wyższy.`;
      const pay = document.createElement('button');
      pay.textContent = `Załatw sprawę ${rub(POLICE.summonsBribe)}`;
      pay.style.cssText = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;border-radius:3px;font:bold 13px monospace;white-space:nowrap';
      pay.addEventListener('click', () => {
        const r = paySummons();
        if (r.ok) sfx.shopBuy?.(); else sfx.shopFail?.();
        message = r.message; good = r.ok;
        onChanged();
      });
      row.append(text, pay);
    } else {
      text.textContent = 'Żadnych wezwań. Dyżurny nie zna cię z widzenia.';
      row.append(text);
    }
    const note = document.createElement('div');
    note.style.cssText = `min-height:18px;color:${good ? '#9fdc7a' : '#ff8a3c'}`;
    note.textContent = message;
    el.append(row, note);
  }
  return { el, render };
}
