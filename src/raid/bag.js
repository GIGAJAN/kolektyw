// The bag you carry on a raid. Things you pick up go here first; only when
// you get out through the exit do they move to the cellar (state.inventory).
// It has a weight limit, shown on screen as "12.5 / 20 kg".
import { ITEMS } from '../data/items.js';
import { PLAYER } from '../data/player.js';
import { addItem } from '../state.js';

export function createBag() {
  // One entry per thing you carry, in the order you picked them up (the inventory
  // screen shows them one by one). Kept as item ids: ['extension_cord', 'medal', ...].
  const pieces = [];
  const hud = createBagHud();
  const listeners = new Set(); // the inventory screen redraws when the bag changes

  const weight = () => pieces.reduce((kg, id) => kg + ITEMS[id].weightKg, 0);
  const refresh = () => {
    hud.set(weight(), PLAYER.bagCapacityKg);
    for (const fn of listeners) fn();
  };

  // Small tolerance so 20.0 kg still fits in a 20 kg bag despite rounding.
  const fits = (itemId) => weight() + ITEMS[itemId].weightKg <= PLAYER.bagCapacityKg + 1e-9;

  function add(itemId) {
    if (!fits(itemId)) return false;
    pieces.push(itemId);
    refresh();
    hud.bump();
    return true;
  }

  // Take one piece out (dropped on the floor from the inventory screen). Returns its id.
  function removeAt(index) {
    const [id] = pieces.splice(index, 1);
    refresh();
    return id;
  }

  // The same pieces grouped as [{ item, count }], like state.inventory.
  function contents() {
    const out = [];
    for (const id of pieces) {
      const e = out.find((x) => x.item === id);
      if (e) e.count += 1;
      else out.push({ item: id, count: 1 });
    }
    return out;
  }

  // Got out safely: everything goes to the cellar and the bag is empty again.
  function unloadToCellar() {
    for (const e of contents()) addItem(e.item, e.count);
    pieces.length = 0;
    refresh();
  }

  // Failed raid: a random share of the items (not of the weight) is lost, the rest
  // goes home. Returns what was lost, [{ item, count }], for the "you dropped..." note.
  function dropShare(share) {
    const lose = Math.min(pieces.length, Math.round(pieces.length * share));
    const lost = [];
    for (let i = 0; i < lose; i++) {
      const [id] = pieces.splice(Math.floor(Math.random() * pieces.length), 1);
      const l = lost.find((x) => x.item === id);
      if (l) l.count += 1;
      else lost.push({ item: id, count: 1 });
    }
    refresh();
    return lost;
  }

  refresh();
  return {
    dropShare,
    add,
    removeAt,
    fits,
    weight,
    contents,
    pieces,
    unloadToCellar,
    onChange: (fn) => listeners.add(fn),
    show: (visible) => hud.show(visible),
  };
}

// Raid HUD: bag icon, "12.5 / 20 kg" and a bar that turns orange, then red, as it fills.
function createBagHud() {
  const box = document.createElement('div');
  box.style.cssText = `
    position: fixed; left: 16px; top: 44px; pointer-events: none; display: none; /* shown only on a raid */
    color: #ddd6c4; font: bold 14px monospace; text-shadow: 0 0 6px #000;
    transition: transform .15s;`;
  box.innerHTML = `<div>🎒 <span></span></div>
    <div style="width: 150px; height: 6px; margin-top: 5px; background: rgba(0,0,0,.5); border: 1px solid #6b604c;">
      <div style="height: 100%; width: 0;"></div>
    </div>`;
  document.body.appendChild(box);
  const label = box.querySelector('span');
  const bar = box.lastElementChild.firstElementChild;

  return {
    set(kg, max) {
      const share = Math.min(1, kg / max);
      label.textContent = `${formatKg(kg)} / ${formatKg(max)} kg`;
      bar.style.width = `${share * 100}%`;
      bar.style.background = share >= 1 ? '#d9583b' : share > 0.75 ? '#e0a03a' : '#9fbf6a';
    },
    bump() {
      box.style.transform = 'scale(1.12)';
      setTimeout(() => (box.style.transform = ''), 150);
    },
    show(visible) {
      box.style.display = visible ? 'block' : 'none';
    },
  };
}

// 12.5 stays 12.5, 20 stays 20 (no "20.0").
const formatKg = (kg) => String(Math.round(kg * 10) / 10);
