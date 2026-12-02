// The space elevator's progress (shared by the cellar build site #88 and the
// market's elevator economy #89). Stages and their needs: src/data/elevator.js.
// Saved in state.elevator = { stage, donated }:
//   stage   = index of the stage being built (ELEVATOR_STAGES.length = finished)
//   donated = what's already been put into the current stage: { steel: 120, money: 500 }
import { ELEVATOR_STAGES } from './data/elevator.js';
import { state, removeMetal } from './state.js';

const listeners = new Set();
// fn({ stage, finished }) runs when a stage completes (visuals, sounds, Heat, radio...).
export function onStageComplete(fn) { listeners.add(fn); return () => listeners.delete(fn); }

export const stageIndex = () => state.elevator.stage;
export const isFinished = () => state.elevator.stage >= ELEVATOR_STAGES.length;
export const currentStage = () => ELEVATOR_STAGES[state.elevator.stage] ?? null;

// What the current stage still needs: { steel: 180 } (empty when nothing is missing).
export function stillNeeded() {
  const stage = currentStage();
  if (!stage) return {};
  const left = {};
  for (const [id, need] of Object.entries(stage.needs)) {
    const missing = need - (state.elevator.donated[id] ?? 0);
    if (missing > 1e-9) left[id] = missing;
  }
  return left;
}

// How much of `id` you could put in right now (limited by what you have and what's missing).
export function canDonate(id) {
  const missing = stillNeeded()[id] ?? 0;
  const have = id === 'money' ? state.money : (state.metals[id] ?? 0);
  return Math.max(0, Math.min(missing, have));
}

// Put up to `amount` of metal (or money) into the current stage. Returns what was used.
// Completes the stage when nothing is missing any more.
export function donate(id, amount = Infinity) {
  const use = Math.min(amount, canDonate(id));
  if (use <= 0) return 0;
  if (id === 'money') state.money -= use;
  else if (!removeMetal(id, use)) return 0;
  state.elevator.donated[id] = (state.elevator.donated[id] ?? 0) + use;
  if (Object.keys(stillNeeded()).length === 0) completeStage();
  return use;
}

function completeStage() {
  const stage = currentStage();
  state.elevator.stage += 1;
  state.elevator.donated = {};
  for (const fn of listeners) fn({ stage, finished: isFinished() });
}
