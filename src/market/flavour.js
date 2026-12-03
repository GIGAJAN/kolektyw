// Picks today's flavour line for the radio. Plain lines can come up any day; lines with
//   stage: [from, to]   only while the elevator's stage index is in that range
//   orders: n           only after you delivered at least n special orders
//   missed: n           only after you missed at least n orders
// are picked more often when they fit (they react to your progress).
import { FLAVOUR } from '../data/news.js';
import { state } from '../state.js';

const REACTIVE_WEIGHT = 3;

export function pickFlavourId() {
  const stage = state.elevator.stage;
  const fits = (f) => (!f.stage || (stage >= f.stage[0] && stage <= f.stage[1]))
    && (!f.orders || state.orders.delivered >= f.orders)
    && (!f.missed || state.orders.missed >= f.missed);
  const pool = FLAVOUR.filter(fits);
  const weight = (f) => (f.stage || f.orders || f.missed ? REACTIVE_WEIGHT : 1);
  let roll = Math.random() * pool.reduce((s, f) => s + weight(f), 0);
  return (pool.find((f) => (roll -= weight(f)) < 0) ?? pool[0]).id;
}
