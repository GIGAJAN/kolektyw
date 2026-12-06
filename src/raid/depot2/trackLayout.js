// The new depot's track centre lines (#311), worked out from the numbers in src/data/depot2.js.
// Pure geometry, no Three.js: each track is a list of points {x, z} about 1.5 m apart, plus
// its heading. Other files lay rails, sleepers, colliders and catenary along these.
// x grows east, z grows north. A heading is an angle: 0 = towards +x (east), PI/2 = towards +z (north).
import { MAP, TRACKS as T } from '../../data/depot2.js';

const STEP = 1.5;

// Walk a path made of pieces: [length, curvature] (curvature > 0 turns left, i.e. anticlockwise).
function walk(x, z, head, pieces, step = STEP) {
  const pts = [{ x, z, head }];
  for (const [len, k] of pieces) {
    const n = Math.max(1, Math.ceil(len / step));
    const ds = len / n;
    for (let i = 0; i < n; i++) {
      const h2 = head + k * ds;
      const hm = (head + h2) / 2;      // exact enough: average heading over the step
      x += Math.cos(hm) * ds;
      z += Math.sin(hm) * ds;
      head = h2;
      pts.push({ x, z, head });
    }
  }
  return pts;
}

/** Two equal arcs of radius R that shift a track sideways by d: angle and length along the line. */
export function sCurve(d, R) {
  const a = Math.acos(1 - Math.abs(d) / (2 * R));
  return { angle: a, along: 2 * R * Math.sin(a), arc: R * a };
}

/** S-curve from (x, z) heading east (+1) or west (-1), shifting by dz (north +). */
function sPieces(dz, R, dir) {
  const { arc } = sCurve(dz, R);
  const left = (dz > 0) === (dir > 0) ? 1 : -1; // turning towards +z while going east is a left turn
  return [[arc, left / R], [arc, -left / R]];
}

function straight(x0, z, x1) {
  const dir = Math.sign(x1 - x0), n = Math.max(1, Math.ceil(Math.abs(x1 - x0) / STEP)), pts = [];
  for (let i = 0; i <= n; i++) pts.push({ x: x0 + (x1 - x0) * i / n, z, head: dir > 0 ? 0 : Math.PI });
  return pts;
}

export function buildTrackLayout() {
  const R = T.stationR;
  const loopS = sCurve(T.loopZ - T.mainZ, R).along;     // ~36.3 m
  const goodsS = sCurve(T.goodsZ - T.loopZ, R).along;
  const west = MAP.minX - MAP.trackOverrun, east = MAP.maxX + MAP.trackOverrun;

  const main = straight(west, T.mainZ, east);
  // Loop: Z1 toe, S up to z 4.8, straight, S down into Z2 (walked from Z2 westwards).
  const loopA = walk(T.z1X, T.mainZ, 0, sPieces(T.loopZ - T.mainZ, R, 1));
  const loopB = walk(T.z2X, T.mainZ, Math.PI, sPieces(T.loopZ - T.mainZ, R, -1)).reverse()
    .map((p) => ({ ...p, head: p.head - Math.PI }));
  const loop = [...loopA, ...straight(T.z1X + loopS, T.loopZ, T.z2X - loopS).slice(1, -1), ...loopB];
  // Z3: from the loop up to the goods track.
  const goodsLink = walk(T.z3X, T.loopZ, 0, sPieces(T.goodsZ - T.loopZ, R, 1));
  const goods = straight(T.goodsWestX, T.goodsZ, east);
  // Works line: from the goods track's west end, heading west, a curve turning north (right turn).
  const worksCurve = walk(T.goodsWestX, T.goodsZ, Math.PI, [[T.worksR * Math.PI / 2, -1 / T.worksR]]);
  // Z4 at the curve's end, then the hall's two tracks: each an S to its own x, then straight to the buffers.
  const z4 = worksCurve[worksCurve.length - 1];
  const hall = T.hallTrackX.map((hx) => {
    const dx = hx - z4.x;
    const { arc, along } = sCurve(dx, T.hallSplitR);
    const turn = dx < 0 ? 1 : -1; // heading north, a shift to the west is a left turn
    const s = walk(z4.x, z4.z, Math.PI / 2, [[arc, turn / T.hallSplitR], [arc, -turn / T.hallSplitR]]);
    const end = s[s.length - 1];
    const tail = walk(hx, end.z, Math.PI / 2, [[T.hallTrackEndZ - end.z, 0]]).slice(1);
    return { x: hx, parallelFromZ: z4.z + along, points: [...s, ...tail] };
  });
  const graveyard = T.graveyard.map((g) => straight(g.fromX, g.z, east));

  const tracks = [
    { id: 'main', points: main },
    { id: 'loop', points: loop },
    { id: 'goodsLink', points: goodsLink },
    { id: 'goods', points: goods },
    { id: 'works', points: worksCurve },
    { id: 'hall1', points: hall[0].points, bufferStop: true },
    { id: 'hall2', points: hall[1].points, bufferStop: true },
    ...graveyard.map((points, i) => ({ id: `old${i + 1}`, points, bufferStop: 'west' })),
  ];
  // Turnouts: where a track leaves another (toe), its heading there, and which tracks.
  const turnouts = [
    { id: 'Z1', x: T.z1X, z: T.mainZ, head: 0, from: 'main', to: 'loop' },
    { id: 'Z2', x: T.z2X, z: T.mainZ, head: Math.PI, from: 'main', to: 'loop' },
    { id: 'Z3', x: T.z3X, z: T.loopZ, head: 0, from: 'loop', to: 'goodsLink' },
    { id: 'Z3b', x: T.z3X + goodsS, z: T.goodsZ, head: Math.PI, from: 'goods', to: 'goodsLink' },
    { id: 'Z4', x: z4.x, z: z4.z, head: Math.PI / 2, from: 'works', to: 'hall1+hall2', ratio: 6 },
  ];
  return { tracks, turnouts, hallParallelFromZ: Math.max(...hall.map((h) => h.parallelFromZ)) };
}

/** Shortest distance from (x, z) to any track centre line (for checking clearances). */
export function distanceToTracks(layout, x, z) {
  let best = Infinity;
  for (const t of layout.tracks) {
    const p = t.points;
    for (let i = 1; i < p.length; i++) {
      const ax = p[i - 1].x, az = p[i - 1].z, bx = p[i].x - ax, bz = p[i].z - az;
      const u = Math.max(0, Math.min(1, ((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz || 1)));
      best = Math.min(best, Math.hypot(x - ax - bx * u, z - az - bz * u));
    }
  }
  return best;
}
