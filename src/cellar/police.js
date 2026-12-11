// The militia raid on your cellar (#29): the rules. The scene itself is policeRaid.js.
// Heat (heat.js) above POLICE.raidHeat when you come home from a raid means they knock.
// They take a share of your stored scrap (more the higher the Heat), then Heat drops a lot.
import { POLICE, POLICE_NEWS } from '../data/police.js';
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state, removeItem, removeMetal } from '../state.js';
import { addHeat, effectiveHeat } from './heat.js';
import { raidShareMult } from './crafting.js';
import { autosave } from '../ui/savedFlash.js';

let due = false; // set when you come home hot; the cellar plays the scene on arrival

const hasCabinets = () => (state.upgrades.storage ?? 1) >= POLICE.cabinetLevel;
const hasScanner = () => (state.upgrades.radio ?? 1) >= POLICE.radioLevelScanner;

// Called when you get home from a raid, after the night's cooling.
export function armRaidCheck() {
  due = effectiveHeat() >= POLICE.raidHeat;
}
export const raidDue = () => due;

// Share of the ordinary scrap they take at this Heat (0..1).
export function confiscationShare(heat = effectiveHeat()) {
  const t = Math.max(0, Math.min(1, (heat - POLICE.raidHeat) / (100 - POLICE.raidHeat)));
  const share = POLICE.shareAtRaidHeat + (POLICE.shareAtMaxHeat - POLICE.shareAtRaidHeat) * t;
  return (hasCabinets() ? share * POLICE.cabinetShareMult : share) * raidShareMult();
}

// Takes the stuff, cools Heat down, saves. Returns what to tell the player:
// { items: [{ name, count }], metals: [{ name, kg }], safeMetals: bool }
export function carryOutRaid() {
  due = false;
  const share = confiscationShare();
  const items = [];
  for (const e of [...state.inventory]) {
    const n = Math.round(e.count * share);
    if (n > 0 && removeItem(e.item, n)) items.push({ name: ITEMS[e.item].name, count: n });
  }
  const metals = [];
  for (const [id, kg] of Object.entries({ ...state.metals })) {
    if (hasCabinets() && POLICE.safeMetals.includes(id)) continue;
    const take = Math.round(kg * share * 10) / 10;
    if (take > 0 && removeMetal(id, Math.min(take, kg))) metals.push({ name: METALS[id].name, kg: take });
  }
  addHeat(POLICE.heatAfter - state.heat);
  autosave();
  const kept = hasCabinets() && POLICE.safeMetals.some((id) => (state.metals[id] ?? 0) > 0);
  return { items, metals, safeMetals: kept };
}

// Radio bulletin items about the militia (shown above the market news when Heat is high).
export function policeBulletin() {
  const warnAt = hasScanner() ? POLICE.warnHeatScanner : POLICE.warnHeat;
  if (effectiveHeat() < warnAt) return [];
  const n = hasScanner() ? POLICE_NEWS.scanner : POLICE_NEWS.warning;
  return [{ headline: n.headline, detail: n.detail, meaning: '', note: '' }];
}
