// At most a few path searches (A*, navGraph.js findPath) per frame for ALL guards together. A guard who is told to
// wait keeps walking his old route and asks again next frame; whoever has waited longest goes first. A guard with
// no route at all (or one made for another kind of goal) is never made to wait. If nobody calls beginFrame()
// (another place, a test) everyone just searches as before.

import { AI_LEVELS } from '../data/aiLevels.js';

let active = false;
let frame = 0;
let used = 0;
let bypass = 0;
const waiting = new Map();   // walker memory (navGraph.js st) -> frame when it last asked, in the order they started waiting
export const pathStats = { granted: 0, delayed: 0 };

export function beginFrame() { active = true; frame++; used = 0; }
export function endFrame() { active = false; }

/** Run fn with no limit (a sleeping guard catching up on his route while hidden). */
export function unlimited(fn) { bypass++; try { return fn(); } finally { bypass--; } }

/** Asked by followPath before it plans: true = search now, false = keep following the old route this frame. */
export function pathGate(st) {
  if (!active || bypass > 0 || !st.path) return true;
  for (const [w, f] of waiting) if (frame - f > 2) waiting.delete(w);   // gave up asking (state changed): forget him
  const head = waiting.keys().next().value;
  const mine = head === undefined || head === st;
  if (used < AI_LEVELS.pathsPerFrame && mine) {
    used++; waiting.delete(st); pathStats.granted++;
    return true;
  }
  waiting.set(st, frame);   // (keeps his place in line if he is already in it: Map order is by first insertion)
  pathStats.delayed++;
  return false;
}
