// The hall's two inspection pits (#308): a channel between the rails you can climb down into (a hide), 1.5 m deep,
// with a ramp at the south end. The ground (terrain.js), the rails (tracks.js) and the hall's interior share these numbers.
import { PLACES as P, TRACKS as T } from '../../data/depot2.js';

const K = P.hall.pit;
export const PIT = K;
/** One rectangle per hall track: { x (track centre), x0, x1, z0, z1 }. */
export const pits = T.hallTrackX.map((x) => ({ x, x0: x - K.half, x1: x + K.half, z0: K.z0, z1: K.z1 }));

/** Ground height inside a pit (0 outside): the ramp slopes down over its first metres, then the floor is flat. */
export function pitDepthAt(x, z) {
  for (const p of pits) {
    if (x > p.x0 && x < p.x1 && z >= p.z0 && z <= p.z1) return -K.depth * Math.min(1, (z - p.z0) / K.ramp);
  }
  return 0;
}

/** Is this spot (a ballast piece or a sleeper) over a pit? The rails stay; the bed under them is left out. */
export function overPit(x, z) {
  for (const p of pits) if (Math.abs(x - p.x) < 2.2 && z > p.z0 - 0.75 && z < p.z1 + 0.75) return true;
  return false;
}
