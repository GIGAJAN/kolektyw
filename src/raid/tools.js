// Which tools you own (state.tools: a list of ids from src/data/tools.js) and
// the rules they gate. Prices and numbers live in src/data/tools.js.
//   bolt_cutters      locked gates and grates (gates.js)
//   angle_grinder     thick cables (needsGrinder, pickup.js)
//   insulated_gloves  grab a live cable without a shock (pickup.js)
//   voltage_tester    marks live cables (pickup.js)
import { state } from '../state.js';
import { ITEMS } from '../data/items.js';
import { TOOLS, TOOL_RULES } from '../data/tools.js';
import { autosave } from '../ui/savedFlash.js';

export const hasTool = (id) => state.tools.includes(id);

// Thick cable: too heavy and tough to grab without an angle grinder.
export const needsGrinder = (itemId) => ITEMS[itemId].kind === 'cable' && ITEMS[itemId].weightKg >= TOOL_RULES.thickCableKg;

// Returns { ok, message } (Polish, ready to show), like cellar/upgrades.js buyUpgrade.
export function buyTool(id) {
  const tool = TOOLS[id];
  if (!tool) return { ok: false, message: 'Nie ma takiego narzędzia.' };
  if (hasTool(id)) return { ok: false, message: 'Już to masz.' };
  if (state.money < tool.price) return { ok: false, message: `Za mało pieniędzy: brakuje ${Math.ceil(tool.price - state.money)} rub.` };
  state.money -= tool.price;
  state.tools.push(id);
  autosave();
  return { ok: true, message: `Kupiono: ${tool.name}!` };
}
