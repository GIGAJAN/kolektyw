// Depot plan 6, tracks: rails, the computed siding, turnouts, crossings, standing wagons (metres).
// tools/depot-plan.html draws this; the game's depot6 generator will read it. Same axes as src/data/depot2.js.
import { buildTrackLayout } from '../../raid/depot2/trackLayout.js';
import { PLACES as P, MAP } from '../depot2.js';
import { walk, line } from './path.js';

export const RAIL = {
  clear: 3.1,        // track centre to a wall, fence, post, stack or tree
  dock: 1.9,         // track centre to a loading dock edge
  platform: 1.65,    // track centre to a platform edge
  platformFree: 3,   // platform edge to anything standing on it: 1 m safety strip + 2 m walkway
  minR: 150,         // works siding curves (real industrial sidings: about 150-180 m)
  turnoutR: 190,     // a 1:9 turnout's curve (Rz 190-1:9)
  between: 10,       // straight between two opposite curves (one wagon: no buffer locking)
  beforeTable: 10,   // straight track before the transfer table (at least)
};
// The siding runs 18 m straight from the table, so that it is still 3.4 m clear of the works'
// south-east fence corner where it leaves through the east fence (10 m would give only 2.4 m).
const STRAIGHT_FROM_TABLE = 18;

// ---- The works siding: from the transfer table east, down to the goods track ----
// Pieces walked from the table eastwards: straight, right curve R, straight, left curve R,
// then the 1:9 turnout's own curve, ending parallel on the goods track (the turnout toe).
// 26 m long: a 24.5 m passenger coach fits; the halls end 2 m west of the pit.
export const TABLE = { x0: -32, x1: -6, z0: 14.3, z1: 71.5, stopZ: 17 };
const GOODS_Z = 9.6;
function sidingPieces(th) {
  const a = Math.atan(1 / 9), R = RAIL.minR;
  return [[STRAIGHT_FROM_TABLE, 0], [R * th, -1 / R], [RAIL.between, 0], [R * (th - a), 1 / R], [RAIL.turnoutR * a, 1 / RAIL.turnoutR]];
}
function solveSiding() {
  let lo = Math.atan(1 / 9) + 1e-4, hi = 0.6;
  for (let i = 0; i < 60; i++) {
    const mid = (lo + hi) / 2, pts = walk(TABLE.x1, TABLE.stopZ, 0, sidingPieces(mid));
    if (pts[pts.length - 1].z > GOODS_Z) lo = mid; else hi = mid;
  }
  return walk(TABLE.x1, TABLE.stopZ, 0, sidingPieces(lo));
}
const siding = solveSiding();
const toe = siding[siding.length - 1];
// The derailer sits where the siding is 4 m clear of the goods track (past the fouling point).
const derailer = [...siding].reverse().find((p) => p.z - GOODS_Z >= 4);
const at = (pts, x) => pts.reduce((b, p) => (Math.abs(p.x - x) < Math.abs(b.x - x) ? p : b));
const sidingAtFence = at(siding, 27);

// ---- Tracks ----
const game = buildTrackLayout();
const gt = (id) => game.tracks.find((t) => t.id === id).points;
const z3b = game.turnouts.find((t) => t.id === 'Z3b');
const east = MAP.maxX + MAP.trackOverrun;
const tableTrack = (z, x0, x1) => line(x0, z, x1, z, 0.5);
// Inspection pits between the rails of the hall tracks (not in the paint shop): x range, half width.
const PIT = { x0: -80, x1: -40, half: 0.7 };

export const TRACKS = [
  { id: 'main', old: true, pts: gt('main') },
  { id: 'loop', old: true, pts: gt('loop') },
  { id: 'goodsLink', old: true, pts: gt('goodsLink') },
  { id: 'goods', old: true, pts: gt('goods').filter((p) => p.x >= z3b.x - 0.01) },
  ...['old1', 'old2', 'old3'].map((id) => ({ id, old: true, pts: gt(id), stop: 'start' })),
  { id: 'siding', pts: siding, label: 'tor dojazdowy do zakładu' },
  // Hall tracks: from the transfer table west to buffer stops 3 m before the west wall.
  ...[[28, 'lakiernia'], [35, 'halaWag'], [42, 'halaWag'], [49, 'halaWag'], [60.5, 'halaLok'], [67.5, 'halaLok']]
    .map(([z, host], i) => ({ id: `t${i + 1}`, pts: tableTrack(z, TABLE.x0, -85), stop: 'end', host, ...(host !== 'lakiernia' ? { pit: PIT } : {}) })),
  // Short stubs east of the table for bogies and wheelsets (a wagon does not fit: 11 m).
  ...[28, 35, 42].map((z, i) => ({ id: `s${i + 1}`, pts: tableTrack(z, TABLE.x1, 5), stop: 'end' })),
  // The warehouse siding leaves the goods track beyond the east edge, in the fog.
  { id: 'whSiding', pts: line(east, 26, 61, 26), stop: 'end' },
  // The locomotive shed's two through tracks, from the fog in the east.
  { id: 'shed1', pts: line(east, -13, 46, -13), stop: 'end' },
  { id: 'shed2', pts: line(east, -19, 46, -19), stop: 'end' },
  // Wheelsets roll on this short track from the workshop to the wheelset shelter (crosses the road flush).
  { id: 'wheelset', narrow: true, pts: line(-77, 95.2, -77, 128), clear: 1.2, host: ['warsztaty', 'przybudowka', 'placKol', 'wiata'] },
];

export const TURNOUTS = [
  ...game.turnouts.filter((t) => t.id !== 'Z4').map((t) => ({ id: t.id.replace('b', "'"), x: t.x, z: t.z })),
  { id: 'Z5', x: toe.x, z: toe.z, label: 'Z5 1:9' },
];
export const DERAILER = { x: derailer.x, z: derailer.z, head: derailer.head };
export const SIDING_INFO = { toeX: toe.x, fenceZ: sidingAtFence.z };

// Level crossings: places where a track may cross a road.
export const CROSSINGS = [{ track: 'wheelset', road: 'ring' }];
// Wagons standing on a track (x0..x1 along it): two loaded coal wagons at the warehouse dock.
export const WAGONS = [
  { track: 'whSiding', x0: 64.5, x1: 78.5, kind: 'coal' },
  { track: 'whSiding', x0: 80, x1: 94, kind: 'coal' },
];
