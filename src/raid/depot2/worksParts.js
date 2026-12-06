// Models the repair works repeats (#308): each is a few merged shapes, so placing ten of them costs a few draws.
// Every part is { geo, color }; place() in worksKit.js puts a list of them down as instances.
import { boxesGeo, cylGeo, merge } from './worksKit.js';
import { BUILD_COLORS as C } from '../../data/depot2.js';

const cache = {};
const once = (key, make) => (cache[key] ??= make());

/** A wheelset standing on its wheels (axle across x): the floor is y 0. */
export const wheelset = () => once('wheelset', () => [
  { geo: merge([cylGeo(0.46, 0.14, -0.74, 0.46, 0, 'x', 12), cylGeo(0.46, 0.14, 0.74, 0.46, 0, 'x', 12)]), color: C.rust },
  { geo: cylGeo(0.07, 1.9, 0, 0.46, 0, 'x', 6), color: C.steel },
]);

/** A bogie taken off a wagon: two side frames, two crossbeams, two wheelsets. Long side along z. */
export const bogie = () => once('bogie', () => [
  { geo: boxesGeo([[-0.9, 0.62, 0, 0.22, 0.3, 2.4], [0.9, 0.62, 0, 0.22, 0.3, 2.4], [0, 0.6, -0.8, 1.6, 0.2, 0.25], [0, 0.6, 0.8, 1.6, 0.2, 0.25]]), color: C.steel },
  { geo: merge([-0.95, 0.95].flatMap((z) => [cylGeo(0.42, 0.12, -0.76, 0.42, z, 'x', 10), cylGeo(0.42, 0.12, 0.76, 0.42, z, 'x', 10)])), color: C.coal },
]);

/** A steel shelf rack 1.8 x 0.5 m, 2.2 m high, with crates and boxes on it. */
export const shelf = () => once('shelf', () => {
  const posts = [], boards = [], goods = [], parts = [];
  for (const x of [-0.9, 0.9]) for (const z of [-0.22, 0.22]) posts.push([x, 1.1, z, 0.06, 2.2, 0.06]);
  for (const y of [0.3, 0.85, 1.4, 1.95]) boards.push([0, y, 0, 1.8, 0.04, 0.5]);
  for (const [x, y, w, h] of [[-0.55, 0.3, 0.5, 0.35], [0.1, 0.3, 0.6, 0.25], [-0.4, 0.85, 0.8, 0.3], [0.5, 0.85, 0.4, 0.4], [-0.6, 1.4, 0.4, 0.25], [0.2, 1.4, 0.7, 0.3], [-0.2, 1.95, 0.6, 0.25], [0.6, 1.95, 0.4, 0.3]]) goods.push([x, y + 0.02 + h / 2, 0, w, h, 0.38]);
  parts.push({ geo: boxesGeo(posts), color: C.steel }, { geo: boxesGeo(boards), color: C.wood }, { geo: boxesGeo(goods), color: C.rust });
  return parts;
});

/** An engine lathe, 2.6 m long (along x), faded green on steel feet. */
export const lathe = () => once('lathe', () => [
  { geo: boxesGeo([[-1.0, 0.45, 0, 0.5, 0.9, 0.6], [1.0, 0.45, 0, 0.5, 0.9, 0.6], [0, 1.0, 0, 2.6, 0.2, 0.55], [-0.95, 1.5, 0, 0.7, 0.8, 0.6], [1.05, 1.2, 0, 0.35, 0.4, 0.4], [0.1, 1.2, 0.1, 0.5, 0.2, 0.7]]), color: C.green },
  { geo: merge([cylGeo(0.2, 0.25, -0.5, 1.55, 0, 'x', 8), cylGeo(0.04, 1.6, 0.1, 1.15, 0.33, 'x', 5)]), color: C.steel },
]);

/** A workbench 1.8 x 0.8 m with a vise. */
export const bench = () => once('bench', () => [
  { geo: boxesGeo([[0, 0.9, 0, 1.8, 0.08, 0.8]]), color: C.wood },
  { geo: boxesGeo([[-0.8, 0.45, -0.3, 0.07, 0.9, 0.07], [0.8, 0.45, -0.3, 0.07, 0.9, 0.07], [-0.8, 0.45, 0.3, 0.07, 0.9, 0.07], [0.8, 0.45, 0.3, 0.07, 0.9, 0.07], [0, 0.35, 0, 1.6, 0.05, 0.6], [-0.7, 1.0, 0.25, 0.2, 0.12, 0.2]]), color: C.steel },
]);

/** A 200-litre drum, standing. */
export const drum = () => once('drum', () => [{ geo: cylGeo(0.3, 0.88, 0, 0.44, 0, 'y', 9), color: C.leaf2 }]);
/** A gas cylinder (welding), standing. */
export const bottle = () => once('bottle', () => [{ geo: merge([cylGeo(0.11, 1.3, 0, 0.65, 0, 'y', 7)]), color: C.green }, { geo: cylGeo(0.05, 0.12, 0, 1.36, 0, 'y', 5), color: C.steel }]);

/** An electric motor on a cradle (along x): grey housing, copper windings showing at the open end. */
export const motor = () => once('motor', () => [
  { geo: merge([cylGeo(0.5, 1.2, 0, 0.8, 0, 'x', 10), cylGeo(0.12, 0.5, 0.85, 0.8, 0, 'x', 6)]), color: C.rail },
  { geo: cylGeo(0.42, 0.3, -0.7, 0.8, 0, 'x', 10), color: C.copper },
  { geo: boxesGeo([[-0.35, 0.15, 0, 0.12, 0.3, 0.9], [0.35, 0.15, 0, 0.12, 0.3, 0.9], [0, 0.04, 0, 1.0, 0.08, 0.9]]), color: C.steel },
]);

/** A scrap skip, 3 x 2.4 x 2.4 m, open at the top, with scrap in it. Along x. */
export const skip = () => once('skip', () => [
  { geo: boxesGeo([[0, 0.1, 0, 3, 0.2, 2.4], [0, 1.25, -1.16, 3, 2.3, 0.08], [0, 1.25, 1.16, 3, 2.3, 0.08], [-1.46, 1.25, 0, 0.08, 2.3, 2.4], [1.46, 1.25, 0, 0.08, 2.3, 2.4]]), color: C.rust },
  { geo: boxesGeo([[-1.0, 1.25, -1.2, 0.1, 2.3, 0.1], [0, 1.25, -1.2, 0.1, 2.3, 0.1], [1.0, 1.25, -1.2, 0.1, 2.3, 0.1], [-1.0, 1.25, 1.2, 0.1, 2.3, 0.1], [0, 1.25, 1.2, 0.1, 2.3, 0.1], [1.0, 1.25, 1.2, 0.1, 2.3, 0.1], [0, 2.4, -1.2, 3.1, 0.1, 0.1], [0, 2.4, 1.2, 3.1, 0.1, 0.1]]), color: C.steel },
  { geo: boxesGeo([[-0.6, 1.5, 0.2, 1.2, 0.5, 1.0], [0.5, 1.7, -0.3, 1.0, 0.7, 0.9], [0.9, 1.45, 0.5, 0.6, 0.4, 0.7], [-0.3, 1.95, 0.0, 0.4, 0.3, 0.4]]), color: C.mud },
]);

/** An air compressor: a horizontal tank on legs with a motor on top and a pipe. Along x. */
export const compressor = () => once('compressor', () => [
  { geo: merge([cylGeo(0.5, 2.2, 0, 1.0, 0, 'x', 10), cylGeo(0.05, 1.2, 0.6, 1.9, 0.3, 'y', 5)]), color: C.green },
  { geo: boxesGeo([[-0.8, 0.35, 0, 0.1, 0.7, 0.7], [0.8, 0.35, 0, 0.1, 0.7, 0.7], [-0.3, 1.7, 0, 0.8, 0.5, 0.6], [0.4, 1.6, 0.0, 0.3, 0.3, 0.3]]), color: C.steel },
]);
