// Surrounding the player (issue: guards close in to baton reach instead of shouting from afar).
// Every guard closing in on the same player gets a slot on a circle round him: two stand opposite each other,
// three a third of a circle apart. Slot 0 points at the player's car, so somebody always blocks the way out.
// They first stop on a ring SURROUND_TUNING.ringRadius out, wait for each other (at most ringWait s), then all
// step in to baton reach together. Numbers: SURROUND_TUNING in src/data/guards.js. State logic: guardAI.js 'close'.
import * as THREE from 'three';
import { SURROUND_TUNING as SU } from '../data/guards.js';
import { pointInBox, segHitsBox } from './navObstacles.js';

const ENCIRCLING = ['close', 'shakedown', 'beat'];
const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const _goal = new THREE.Vector3();

/** The guards (this one included) closing in on, or standing round, the same player. Stable order: crew order. */
export function encirclers(g, target) {
  const list = (g.crew ?? [g]).filter((q) => (q === g || (ENCIRCLING.includes(q.state) && q.targetId === g.targetId))
    && ground(q.guard.position, target) <= SU.partnerRange);
  if (!list.includes(g)) list.push(g);
  return list;
}

/**
 * Which slot each guard gets: the assignment with the least total walking (n <= 4, so every permutation is tried).
 * Ties keep crew order, so every guard works out the same answer. Returns a Map guard -> angle (radians).
 */
function assignSlots(list, target, carAngle) {
  const n = list.length;
  const angles = [];
  for (let i = 0; i < n; i++) angles.push(carAngle + (i / n) * Math.PI * 2);
  const cost = list.map((q) => angles.map((a) => Math.hypot(
    q.guard.position.x - (target.x + Math.cos(a) * SU.ringRadius),
    q.guard.position.z - (target.z + Math.sin(a) * SU.ringRadius))));
  let best = null, bestCost = Infinity;
  const perm = [], used = new Array(n).fill(false);
  const walk = (i, sum) => {
    if (sum >= bestCost) return;
    if (i === n) { bestCost = sum; best = perm.slice(); return; }
    for (let s = 0; s < n; s++) {
      if (used[s]) continue;
      used[s] = true; perm[i] = s;
      walk(i + 1, sum + cost[i][s]);
      used[s] = false;
    }
  };
  if (n <= 4) walk(0, 0);
  else best = list.map((_, i) => i);   // more than four: crew order is good enough
  const out = new Map();
  list.forEach((q, i) => out.set(q, angles[best[i]]));
  return out;
}

/**
 * Where guard g should walk while closing in on `target` (the player's position), and whether the ring is closed.
 * Alone: straight at the player. With mates: his slot on the ring, then (once all stand on the ring, or one of
 * them has waited ringWait s) his slot at baton reach. A slot inside a wagon or wall: straight at the player.
 * Returns { goal, closing } — closing = the last step in has begun (the bribe clock may run).
 */
export function surroundGoal(g, target) {
  const list = encirclers(g, target);
  if (list.length < 2) { g.ringT = 0; return { goal: target, closing: true }; }

  const car = g.exitAt;
  const carAngle = car ? Math.atan2(car.z - target.z, car.x - target.x)
    : Math.atan2(list[0].guard.position.z - target.z, list[0].guard.position.x - target.x);
  const slots = assignSlots(list, target, carAngle);

  // On the ring = within ringArrive of his ring point (or already standing at baton reach).
  const onRing = (q) => {
    const a = slots.get(q);
    const d = Math.hypot(q.guard.position.x - (target.x + Math.cos(a) * SU.ringRadius), q.guard.position.z - (target.z + Math.sin(a) * SU.ringRadius));
    return d <= SU.ringArrive || ground(q.guard.position, target) <= SU.ringRadius;
  };
  if (onRing(g)) g.ringT = (g.ringT ?? 0) + (g.lastDt ?? 0); else g.ringT = 0;
  const closing = list.every(onRing) || list.some((q) => (q.ringT ?? 0) >= SU.ringWait)
    || list.some((q) => q.state === 'shakedown' || q.state === 'beat');

  const a = slots.get(g);
  const r = closing ? g.t.hitReach * SU.stopShare : SU.ringRadius;
  _goal.set(target.x + Math.cos(a) * r, target.y, target.z + Math.sin(a) * r);
  // A slot in or behind something solid: forget the slot, come straight at him.
  const boxes = g.nav ?? [];
  if (boxes.some((b) => pointInBox(_goal, b, 0.3) || segHitsBox(target, _goal, b, 0.1))) return { goal: target, closing };
  return { goal: _goal, closing };
}
