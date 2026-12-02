// "Sell or build": what the next elevator stage still needs, shown at the scrapyard
// and on its price board, so selling metal you'll need later is a conscious choice.
import { METALS } from '../data/metals.js';
import { ELEVATOR_STAGES } from '../data/elevator.js';
import { state } from '../state.js';
import { stillNeeded, currentStage, stageIndex } from '../elevator.js';

// "of steel": the genitive for sentences like "80 kg stali".
const OF = { steel: 'stali', aluminium: 'aluminium', lead: 'ołowiu', brass: 'mosiądzu', copper_burnt: 'miedzi opalonej',
  copper_bright: 'miedzi błyszczącej', silver: 'srebra', gold: 'złota', palladium: 'palladu', platinum: 'platyny' };

// 80 -> "80 kg", 0.05 -> "50 g", money -> "20 000 rub."
export function formatNeed(id, amount) {
  if (id === 'money') return `${Math.round(amount).toLocaleString('pl-PL')} rub.`;
  if (amount < 1) return `${Math.max(1, Math.round(amount * 1000))} g`;
  return `${Math.round(amount * 10) / 10} kg`;
}

// "Winda potrzebuje jeszcze 80 kg stali." (or '' if the elevator doesn't need this metal)
export function needSentence(id) {
  const missing = stillNeeded()[id];
  return missing ? `Winda potrzebuje jeszcze ${formatNeed(id, missing)} ${OF[id] ?? METALS[id].name}.` : '';
}

// A panel for the scrapyard screen: stage name and each missing material with what you have.
export function renderElevatorBox(container) {
  const stage = currentStage();
  if (!stage) {
    container.innerHTML = '<div style="margin:0 0 10px;padding:8px 10px;border:1px solid #5a5040;color:#9fdc7a">🛰 Winda gotowa. Nic już nie trzeba.</div>';
    return;
  }
  const rows = Object.entries(stillNeeded()).map(([id, missing]) => {
    const have = id === 'money' ? state.money : (state.metals[id] ?? 0);
    const name = id === 'money' ? 'Pieniądze' : METALS[id].name;
    const enough = have >= missing - 1e-9;
    return `<span style="white-space:nowrap;margin-right:12px">${name}: <b style="color:${enough ? '#9fdc7a' : '#f0d68a'}">${formatNeed(id, missing)}</b>
      <span style="opacity:.65">(masz ${formatNeed(id, have)})</span></span>`;
  });
  container.innerHTML = `
    <div style="margin:0 0 10px;padding:8px 10px;border:1px solid #6b604c;background:#2f2a21">
      <div style="color:#e0b25a;font-weight:bold;margin-bottom:3px">🛰 Winda, etap ${stageIndex() + 1}/${ELEVATOR_STAGES.length}: ${stage.name}</div>
      <div style="font-size:12px;line-height:1.6">${rows.join('')}</div>
      <div style="font-size:11px;opacity:.6;margin-top:3px">Metal sprzedany tutaj nie trafi do windy. Wybór należy do ciebie.</div>
    </div>`;
}
