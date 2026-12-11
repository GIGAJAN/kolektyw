// The garage section of the map screen: your vehicles, what they carry and
// where they reach, with a "Kup" button for the ones you don't own yet.
import { VEHICLES } from '../data/vehicles.js';
import { state } from '../state.js';
import { extraCarryKg } from './crafting.js';
import { buyVehicle, ownsVehicle, vehicleIds, carryCapacityKg, vehicleId } from './garage.js';

const rub = (n) => `${Math.round(n).toLocaleString('pl-PL')} rub.`;

// onChanged: called after a purchase (the map redraws its locks). sfx: { shopBuy, shopFail }.
export function createGaragePanel(onChanged, sfx = {}) {
  const el = document.createElement('div');
  el.style.cssText = 'margin-top:12px;border-top:2px solid #5a4632;padding-top:8px';
  let message = '', good = false;

  function render() {
    el.replaceChildren();
    const title = document.createElement('div');
    title.style.cssText = 'font:bold 16px monospace;color:#e0b25a';
    title.textContent = `GARAŻ · udźwig na wyprawie: ${carryCapacityKg()} kg`;
    el.appendChild(title);
    for (const id of vehicleIds()) {
      const v = VEHICLES[id];
      const row = document.createElement('div');
      row.style.cssText = 'display:flex;align-items:center;gap:12px;padding:6px 0;border-bottom:1px dashed #5a5040';
      const text = document.createElement('div');
      text.style.flex = '1';
      const owned = ownsVehicle(id), current = vehicleId() === id;
      const name = document.createElement('b');
      name.textContent = `${v.icon} ${v.name}`;
      const meta = document.createElement('span');
      meta.style.opacity = '.75';
      meta.textContent = ` · +${v.bonusKg + extraCarryKg(id)} kg${extraCarryKg(id) ? ' (z bagażnikiem)' : ''} · lokacje do poz. ${v.maxTier}${current ? ' · TWÓJ' : ''}`;
      const desc = document.createElement('div');
      desc.style.cssText = 'opacity:.8;font-size:12px';
      desc.textContent = v.desc;
      text.append(name, meta, desc);
      row.appendChild(text);
      if (!owned) {
        const buy = document.createElement('button');
        buy.textContent = `Kup ${rub(v.price)}`;
        buy.style.cssText = 'padding:6px 12px;cursor:pointer;color:#1d1a14;background:#e0b25a;border:1px solid #8a6a2a;border-radius:3px;font:bold 13px monospace;white-space:nowrap';
        buy.addEventListener('click', () => {
          const r = buyVehicle(id);
          if (r.ok) sfx.shopBuy?.(); else sfx.shopFail?.();
          message = r.message; good = r.ok;
          onChanged();
        });
        row.appendChild(buy);
      }
      el.appendChild(row);
    }
    const money = document.createElement('div');
    money.style.cssText = 'margin-top:8px;font-weight:bold;color:#f0d68a';
    money.textContent = `Masz: ${rub(state.money)}`;
    const note = document.createElement('div');
    note.style.cssText = `min-height:18px;margin-top:4px;color:${good ? '#9fdc7a' : '#ff8a3c'}`;
    note.textContent = message;
    el.append(money, note);
  }
  return { el, render };
}
