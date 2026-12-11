// Depot plan no. 6 (#367): the works rebuilt around a transfer table, as plain data in metres.
// Same axes as the game (src/data/depot2.js): x grows east, z grows north, main line at z 0.
// The station tracks come from the game's own layout, so the plan and the game agree.
// tools/depot-plan.html draws this and runs the checks in checks.js on it.
import { buildTrackLayout } from '../../src/raid/depot2/trackLayout.js';
import { PLACES as P, MAP } from '../../src/data/depot2.js';

export { MAP };
import { walk, line } from './geometry.js';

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
const TABLE = { x0: -32, x1: -6, z0: 14.3, z1: 71.5, stopZ: 17 };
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

// ---- Fences and gates ----
// A gate is an opening of width w centred on `at`; kind 'hole' is a hole in the fence (a back way in).
export const FENCES = [
  { id: 'works', pts: [[-98, 12.8], [27, 12.8], [27, 155], [-98, 155], [-98, 12.8]], gates: [
    { at: [-60, 155], w: 8, label: 'brama' },
    { at: [27, 33], w: 7.5, label: 'brama' },
    // The rail gate's south post is the fence corner; the gate slides north along the fence.
    { span: [[27, 12.8], [27, sidingAtFence.z + 4]], rail: true, label: 'brama przesuwna', labelAt: [26, 19.4], align: 'right' },
    { at: [-98, 60], w: 1.5, kind: 'hole', label: 'dziura', labelAt: [-97.2, 62.3], align: 'left' },
    { at: [27, 104], w: 1.5, kind: 'hole', label: 'dziura' },
  ] },
  { id: 'yard', pts: [[56, 22], [98, 22], [98, 55], [56, 55], [56, 22]], gates: [
    { at: [56, 48.5], w: 7, label: 'brama', labelAt: [55.3, 53.6], align: 'right' },
    { at: [98, 26], w: 7, rail: true, label: 'brama', labelAt: [96.8, 30.6], align: 'right' },
    { at: [98, 40], w: 1.5, kind: 'hole', label: 'dziura', labelAt: [96.8, 44.2], align: 'right' },
  ] },
];

// ---- Roads (w = width) and dirt paths ----
export const ROADS = [
  { id: 'ring', w: 6, pts: [[-92.5, 18], [-92.5, 105], [13, 105], [13, 33], [50, 33], [50, 48.5], [56, 48.5]] },
  { id: 'north', w: 6, pts: [[-60, 156], [-60, 105]] },
  { id: 'oil', w: 6, pts: [[13, 105], [13, 133]] },
  // A tanker turns here instead of reversing 28 m; the foundry road joins it, so lorries can go round.
  { id: 'oilTurn', rect: { x0: -6, x1: 10, z0: 127, z1: 133 } },
  { id: 'foundry', w: 5, pts: [[-60, 143.5], [-12, 143.5], [-12, 130], [-6, 130]] },
  { id: 'office', w: 5, pts: [[1.5, 102], [1.5, 98.5]] },
  { id: 'coal', w: 4, pts: [[10, 71], [7, 71]] },
  { id: 'forge', w: 5, pts: [[-27.5, 102], [-27.5, 91.2]] },
  // 27.5 m long: a lorry with a semi-trailer or a fire engine can turn.
  { id: 'turnSW', rect: { x0: -95.5, x1: -68, z0: 14.5, z1: 21.5 }, label: 'plac manewrowy' },
  { id: 'outer', w: 5, pts: [[31.5, 156], [31.5, 33]] },
  { id: 'alley', rect: { x0: 34, x1: 72, z0: 63.5, z1: 71 }, label: 'alejka 7,5 m' },
  { id: 'turnGar', rect: { x0: 72, x1: 86, z0: 59.7, z1: 74.7 }, label: 'zawracanie' },
  { id: 'yardRoad', w: 5, pts: [[56, 48.5], [82, 48.5]] },
  { id: 'yardTurn', rect: { x0: 82, x1: 96, z0: 43, z1: 54 }, label: 'plac' },
  { id: 'station', w: 5, pts: [[-22.5, -41], [-22.5, -24.5], [22.5, -24.5], [22.5, -41]] },
  { id: 'shedRoad', w: 5, pts: [[22.5, -34.5], [86, -34.5]] },
  { id: 'turnShed', rect: { x0: 86, x1: 97, z0: -38.5, z1: -30.5 } },
  { id: 'shedStub1', w: 4, pts: [[63, -32], [63, -28]] },
  { id: 'shedStub2', w: 4, pts: [[84, -32], [84, -30]] },
];
export const PATHS = [
  { w: 1.2, pts: [[-100, 60], [-95.5, 60]] },
  { w: 1.2, pts: [[29, 104], [16, 104]] },
  { w: 1.2, pts: [[98, 40], [100, 40]] },
  { w: 1.5, pts: [[34, 89.2], [100, 89.2]] },
];

// Level crossings: places where a track may cross a road.
export const CROSSINGS = [{ track: 'wheelset', road: 'ring' }];

// ---- Ground areas (drawn first, no collisions) ----
export const AREAS = [
  { kind: 'works', rect: { x0: -98, x1: 27, z0: 12.8, z1: 155 } },
  { kind: 'yardGround', rect: { x0: 56, x1: 98, z0: 22, z1: 55 } },
  { kind: 'thicket', rect: { x0: 34, x1: 100, z0: 130.5, z1: 156 }, label: 'zarośla, stare tory, dzikie wysypisko' },
  { kind: 'thicket', rect: { x0: 34, x1: 100, z0: 12.5, z1: 21.5 }, label: 'chaszcze', labelAt: [88, 19.5] },
  { kind: 'cemetery', rect: { x0: 38, x1: 100, z0: 92, z1: 130 }, label: 'cmentarzysko wagonów (bez zmian)', labelAt: [70, 114.5] },
  ...[[38, 46], [46, 55], [55, 63], [63, 72], [72, 80], [80, 89], [89, 100]].map(([x0, x1]) =>
    ({ kind: 'allotment', rect: { x0, x1, z0: 79, z1: 87.5 } })),
  ...P.ditch.xs.map(([x0, x1]) => ({ kind: 'ditch', rect: { x0, x1, z0: P.ditch.z - P.ditch.half, z1: P.ditch.z + P.ditch.half } })),
];

// ---- Buildings and objects ----
// kind: old = existing building, oldObj = existing object, new = new building, hall = new part of the
// hall complex, lot = low yard or stack, table = transfer table pit, dock = loading dock, platform.
// in: drawn inside another item (may overlap it). tracks listed in `through` may enter it.
const R = (id, kind, x0, x1, z0, z1, label, extra = {}) => ({ id, kind, rect: { x0, x1, z0, z1 }, label, ...extra });
// A building made of touching rectangles [x0, x1, z0, z1, label?]; the first one is the main block.
const B = (id, kind, parts, label, extra = {}) => {
  const ps = parts.map(([x0, x1, z0, z1, l, no, noAt]) => ({ x0, x1, z0, z1, label: l, ...(no ? { no } : {}), ...(noAt ? { noAt } : {}) }));
  const rect = { x0: Math.min(...ps.map((p) => p.x0)), x1: Math.max(...ps.map((p) => p.x1)), z0: Math.min(...ps.map((p) => p.z0)), z1: Math.max(...ps.map((p) => p.z1)) };
  return { id, kind, rect, parts: ps, label, ...extra };
};
// The back rooms between the wagon hall and the locomotive hall: a row of rooms on the wagon side, a
// corridor on the locomotive side. Rooms: [x0, x1, number]; no number = a passage between the halls.
// Doors: [x0, x1, z] on a wall line. The legend for the numbers is ROOMS below.
const BACK = {
  z0: 52.3, row: 55.3, z1: 57.2,
  // Room 7's number sits by its door, clear of the two stairs.
  rooms: [[-88, -81, '1'], [-81, -76, '2'], [-76, -74], [-74, -65, '3'], [-65, -58, '4'], [-58, -56], [-56, -49, '5'], [-49, -44, '6'], [-44, -34, '7', [-36.2, 53.8]]],
};
BACK.doors = [
  ...[-75, -57, -35.9].flatMap((x) => [[x - 0.6, BACK.z0, x + 0.6, BACK.z0], [x - 0.6, BACK.z1, x + 0.6, BACK.z1]]),
  ...BACK.rooms.filter((r) => r[2] && r[2] !== '7').map(([x0, x1]) => [(x0 + x1) / 2 - 0.5, BACK.row, (x0 + x1) / 2 + 0.5, BACK.row]),
  [-36.5, BACK.row, -35.3, BACK.row],
  [-34, 53.2, -34, 54.4],  // the stairwell, from the walkway by the transfer table
];
// A 4.5 m roller gate in the east wall (x -34) on each hall track.
const hallGates = (zs) => zs.map((z) => [-34, z - 2.25, -34, z + 2.25, 'gate']);
export const ROOMS = ['rozdzielnia elektryczna', 'akumulatorownia', 'narzędziownia', 'magazynek części', 'wentylatornia i sprężarki', 'umywalnia, WC', 'klatka schodowa: w górę na antresolę, w dół do tunelu'];

export const ITEMS = [
  // The hall complex: every track is served by the transfer table.
  // Doors and gates: [x0, z0, x1, z1] on a wall, 'gate' for a wide gate (on a track: a roller gate, the
  // transfer table pit is 2 m away, so no swinging leaves).
  R('przybudowka', 'old', -88, -42, 95.2, 100.2, 'przybudówka (obecna)', { doors: [[-78.75, 100.2, -75.25, 100.2, 'gate']] }),
  R('warsztaty', 'old', -88, -42, 73.2, 95.2, 'warsztaty, dach „piła” (obecne)\nobróbka, zestawy kołowe, wózki', { roof: 'saw',
    doors: [[-88, 80, -88, 81.2], [-88, 89, -88, 90.2], [-42, 80, -42, 81.2]] }),  // the last one into the forge
  // An L: the east wing steps back so 2.5 m stays free beside the transfer table pit.
  B('kuznia', 'hall', [[-34, -24, 75.2, 91.2], [-42, -34, 73.2, 91.2, '']], 'kuźnia,\nspawalnia', { labelAt: [-33, 83.2],
    doors: [[-29.25, 91.2, -25.75, 91.2, 'gate']] }),
  R('socjal', 'hall', -42, -31, 91.2, 97.2, 'pom. socjalne', { doors: [[-37, 97.2, -35.8, 97.2]] }),
  // 16 m wide, like the hall standing in the game today (its nave, src/data/depot2.js hall.nave).
  R('halaLok', 'old', -88, -34, BACK.z1, 73.2, 'HALA LOKOMOTYW (obecna, obrócona), dach szedowy', { roof: 'saw', labelAt: [-60, 58.9],
    doors: [[-88, 63.4, -88, 64.6], ...hallGates([60.5, 67.5])] }),
  // Technical back rooms between the two halls, 3.3–3.4 m clear of tracks 4 and 5 (BACK, above).
  B('zaplecze', 'hall', [[-88, -34, BACK.row, BACK.z1], ...BACK.rooms.map(([x0, x1, no, noAt]) => [x0, x1, BACK.z0, BACK.row, '', no, noAt])], '',
    { doors: BACK.doors }),
  R('halaWag', 'hall', -88, -34, 31.5, BACK.z0, 'HALA WAGONOWA, dach szedowy', { roof: 'saw', labelAt: [-58, 50.5],
    doors: [[-88, 37.9, -88, 39.1], [-88, 44.9, -88, 46.1], ...hallGates([35, 42, 49])] }),
  R('lakiernia', 'hall', -88, -34, 23, 31.5, 'LAKIERNIA (ściana ogniowa, osobny wyciąg)', { labelAt: [-58, 27.05],
    doors: [[-88, 24, -88, 25.2], ...hallGates([28])] }),
  // The deck parks at the siding; the pit's south end is a dead end 1.5 m from the fence (nobody walks round it).
  R('table', 'table', TABLE.x0, TABLE.x1, TABLE.z0, TABLE.z1, 'PRZESUWNICA 26 m',
    { deck: { z0: TABLE.stopZ - 2.4, z1: TABLE.stopZ + 2.4 }, deadEnd: 'z0' }),
  // Paints and thinners: 9 m from the transformer, 2 m from the paint shop's fire wall (FIRE_WALLS).
  R('magFarb', 'new', -66, -59, 14.5, 21, 'magazyn\nfarb', { flammable: true }),
  R('trafo', 'oldObj', -50, -44, 14.5, 20, 'stacja\ntrafo', { onFoot: true }),
  // East of the transfer table.
  R('sklSzyn', 'lot', -4, 24, 20.5, 24.5, 'skład szyn (stojaki 28 m, rozładunek z toru)'),
  R('placWoz', 'lot', -4, 7, 45.5, 58, 'plac wózków\nwagonowych'),
  R('wegiel', 'oldObj', -3, 7, 66, 76, 'skład węgla'),
  R('kotlownia', 'oldObj', -3, 6, 78, 85, 'kotłownia\n(obecna)', { labelAt: [0.9, 81.2] }),
  B('kantor', 'oldObj', [[-5, 8, 88.5, 96], [-1, 4, 96, 98.5]], 'biuro kierownika\nwydziału (kantor)'),
  R('portiernia', 'new', 19, 23, 38, 42, 'portiernia'),
  R('parkUAZ', 'lot', 18, 25, 46, 54, 'parking UAZ\n(obecny)'),
  B('stolowka', 'new', [[18, 25, 64, 73], [19.5, 25, 58, 64, 'łaźnia']], 'stołówka'),
  B('magMat', 'new', [[18, 25, 79, 94], [19.5, 25, 94, 98]], 'magazyn\nmateriałów', { labelAt: [22.2, 91.6] }),
  // North of the ring road.
  R('placKol', 'lot', -88, -66, 112, 136.5, 'plac zestawów kołowych', { labelAt: [-77, 133.5] }),
  R('wiata', 'oldObj', -86, -70, 115, 131, 'wiata kół\n(obecna)', { in: 'placKol', labelAt: [-81.8, 123] }),
  R('sprez', 'new', -54, -48, 112, 118, 'sprężarkownia'),
  // The foundry was doubled (#368 review): melting, moulding and fettling bays under one roof.
  B('odlewnia', 'new', [[-46, -31, 112, 139], [-31, -23, 112, 130, 'oczyszczalnia\nodlewów'], [-31, -25, 130, 137, 'topialnia']],
    'ODLEWNIA\nformiernia', { roof: 'ridge' }),
  // Foundry stores along the fence, served by the foundry road: moulding sand, sheet and sections.
  R('piasek', 'lot', -50, -41, 147, 153, 'zasieki piasku\nformierskiego'),
  R('sklBlach', 'lot', -39, -28, 147, 153, 'skład blach'),
  // The works office by the north gate: ground floor + 2 storeys, entrance from the road, escape stair west.
  // The front wing is the gatehouse, with a window onto the north gate.
  B('biuro', 'new', [[-93, -67, 140.5, 152.5], [-67, -63.5, 143.5, 152, 'portiernia'], [-95.5, -93, 144, 149, '']],
    'BIURO ZAKŁADU\nparter + 2 piętra: dyrekcja,\nkadry, księgowość, archiwum', { labelAt: [-80, 146.5],
      doors: [[-63.5, 148, -63.5, 149.2], [-66.4, 143.5, -65.2, 143.5], [-95.5, 146, -95.5, 147.2]] }),
  R('parkOs', 'lot', -56.5, -51, 147, 153.5, 'parking\nsłużbowy'),
  B('garaz', 'new', [[-20, -6, 112, 122], [-20, -14, 122, 125.5, 'biuro']], 'garaż zakładowy'),
  R('placZlomu', 'lot', -3, 8, 112, 125, 'plac złomu', { labelAt: [2.5, 121.5] }),
  R('kontenery', 'oldObj', -1, 6, 114, 117, 'kontenery (obecne)', { in: 'placZlomu' }),
  R('parkCiez', 'lot', 17, 25, 110, 126, 'parking\nciężarówek', { labelAt: [21, 123.5] }),
  R('pompownia', 'new', 17, 22, 128, 132.5, 'pompownia'),
  R('dystr', 'oldObj', 2, 3.4, 125.6, 126.8, '', { label2: 'dystrybutor', onFoot: true }),
  R('bund', 'bund', -8, 24, 134, 152, 'zbiorniki oleju napędowego (obwałowanie)', { labelAt: [8, 150.3] }),
  R('tankH', 'tank', -5, 9, 135.5, 138.5, '', { in: 'bund' }),
  // Warehouse yard.
  B('magazyn', 'oldObj', [[67, 95, 32, 42], [67, 73, 42, 44.5]], 'magazyn (obecny, przesunięty)'),
  R('rampa', 'dock', 67, 95, 27.9, 32, 'rampa', { dockFor: 'whSiding' }),
  R('budkaWag', 'new', 58.5, 63.5, 40, 44.5, 'budka\nwagowego'),
  R('waga', 'scale', 59, 77, 46.2, 50.8, 'waga samochodowa 18 m', { onRoad: true }),
  // Garages.
  ...Array.from({ length: 6 }, (_, i) => R(`g2_${i}`, 'new', 40 + i * 3, 43 + i * 3, 71.3, 76.7, '')),
  ...Array.from({ length: 3 }, (_, i) => R(`g2b_${i}`, 'new', 61 + i * 3, 64 + i * 3, 71.3, 76.7, '')),
  ...Array.from({ length: 10 }, (_, i) => R(`g1_${i}`, 'new', 40 + i * 3, 43 + i * 3, 57.7, 63.2, '')),
  R('garMur', 'oldObj', 86, 92, 59.7, 74.7, 'garaże\nmurowane\n(obecne)'),
  // Station side (from the game's numbers), the platform lengthened by 16 m to the footbridge.
  // Lengthened 16 m east to the footbridge, and 5.5 m wide there so the stairs leave a free walkway.
  B('peron', 'platform', [[P.platform.x0, 17.5, P.platform.z0, -RAIL.platform], [17.5, P.platform.x1 + 16, -7.15, -RAIL.platform, '']],
    'peron (+16 m na wschód)', { edgeFor: 'main', labelAt: [-8, -3.3] }),
  R('dworzec', 'oldObj', P.station.x0, P.station.x1, P.station.z0, P.station.z1, 'dworzec', { onFoot: true }),
  R('skrzydlo', 'oldObj', P.wing.x0, P.wing.x1, P.wing.z0, P.wing.z1, 'skrzydło dworca'),
  R('nastawnia', 'oldObj', P.signalBox.x0, P.signalBox.x1, P.signalBox.z0, P.signalBox.z1, 'nastawnia', { onFoot: true }),
  R('wieza', 'oldObj', P.waterTower.x - 2.5, P.waterTower.x + 2.5, P.waterTower.z - 2.5, P.waterTower.z + 2.5, 'wieża ciśnień', { round: true, labelOut: [0, -4.5], onFoot: true }),
  R('budka', 'oldObj', P.guardHut.x - 2.5, P.guardHut.x + 2.5, P.guardHut.z - 2, P.guardHut.z + 2, 'budka\nstrażników', { labelOut: [0, -4.2], onFoot: true }),
  B('lokomotywownia', 'new', [[56, 96, -22.5, -9.5], [58, 68, -28, -22.5, 'warsztat'], [70, 77, -25, -22.5]], 'LOKOMOTYWOWNIA', { through: ['shed1', 'shed2'], labelAt: [76, -11.2] }),
  R('piaskownica', 'new', 80, 88, -30, -24, 'piaskownica'),
];

// Round tanks inside the bund (x, z, radius) and the boiler chimney.
export const TANKS = [[-1, 144, 5], [11, 144, 5], [20, 145, 2.5]];
export const CHIMNEYS = [[5, 84, 0.7], [-28, 135, 1.1]];  // boiler house, foundry cupola

// The footbridge: deck over the tracks, stairs at both ends (the south stairs run along the platform).
export const BRIDGE = {
  deck: { x0: 30.6, x1: 32.4, z0: -7.0, z1: 21 },
  stairs: [
    { id: 'stairsN', rect: { x0: 30.6, x1: 32.4, z0: 21, z1: 30 } },
    // Along the platform's back edge: 3.55 m stays free between the stairs and the platform edge.
    { id: 'stairsS', rect: { x0: 22.6, x1: 30.6, z0: -7.0, z1: -5.2 }, onPlatform: true },
  ],
};

// Vehicles: lorries (x0, x1, z0, z1, cab end) and the trees (x, z, crown radius).
export const VEHICLES = [
  { id: 'lorryWorks', rect: { x0: 20, x1: 22.5, z0: 112, z1: 120.5 }, cab: 'z0', in: 'parkCiez', color: '#967846' },
  { id: 'lorryOut1', rect: { x0: 34.7, x1: 37.2, z0: 110, z1: 118.5 }, cab: 'z0', color: '#967846' },
  { id: 'lorryOut2', rect: { x0: 34.7, x1: 37.2, z0: 120.5, z1: 129 }, cab: 'z1', color: '#6e785a' },
];
export const TREES = [
  [-90, 138.5], [-80, 138.5], [-70, 138.5], [-20, 150], [-17, 129], [-21, 99.5], [-12, 99.5],
  [-93.5, 129], [36.2, 94.5], [40, 26], [64, 18], [90, 17.5], [94.5, 62], [95, 70],
  [-60, -30], [-40, -33], [40, -27], [-75, -25], [-95, -30],
];

// Labels with no item of their own.
export const NOTES = [
  { at: [-92.5, 30], text: 'droga\npożarowa', rot: -Math.PI / 2 },
  { at: [31.5, 150], text: 'do auta ↑', rot: -Math.PI / 2 },
  { at: [-66, -6], text: 'przepust', small: true },
  { at: [-94, 3], text: '← Z1 w mgle', small: true },
  { at: [99.5, -26.5], text: 'tory z mgły →', small: true, alignRight: true },
  { at: [96, 28], text: '← z mgły', small: true, alignRight: true },
  { at: [-77, 103.2], text: 'tor do toczenia zestawów (przejazd w jezdni)', small: true },
  { at: [-49.6, 105], text: 'sprężone powietrze', small: true, color: '#9fc0c9', align: 'left' },
  { at: [-0.5, 39.7], text: 'tory wózków (11 m)', size: 9.5, color: '#ffe0c0' },
  { at: [58, 17.6], text: `tor dojazdowy: R${RAIL.minR} · prosta ${RAIL.between} m · R${RAIL.minR} · rozjazd 1:9`, size: 10.5, color: '#ffcf9a' },
  { at: [78, 24.2], text: 'bocznica magazynu (rozjazd za krawędzią, w mgle)', size: 9.5, color: '#ffcf9a' },
  { at: [-35.6, 38.5], text: 'bramy rolowane', small: true, rot: -Math.PI / 2 },
];
// Pipes drawn as dotted lines: heat main, compressed air, oil.
export const PIPES = [
  { color: '#d9c27a', pts: [[-3, 81.5], [-24, 81.5]] },
  { color: '#d9c27a', pts: [[1.5, 85], [1.5, 88.5]] },
  { color: '#9fc0c9', pts: [[-51, 112], [-51, 99]] },
  { color: '#ffb86a', pts: [[19.5, 132.5], [19.5, 134]] },
  { color: '#ffb86a', pts: [[16, 130], [17, 130]] },
];

// Garage row names (drawn as notes over the rows).
NOTES.push(
  { at: [49, 69.7], text: 'blaszaki, rząd 2 (6 szt.) ↑', small: true },
  { at: [65.5, 69.7], text: 'rząd 2b (3) ↑', small: true },
  { at: [55, 65], text: 'blaszaki, rząd 1 (10 szt.) ↓', small: true },
  { at: [36, 24.6], text: 'kładka' },
);

// How things move through the map (shown in the side panel).
export const LOGISTICS = [
  'Wagony: ze stacji na tor ładunkowy, za rozjazd Z5 i z powrotem (zmiana kierunku, jak na każdej bocznicy), przez bramę przesuwną na przesuwnicę, z niej na tory 1–6: lakiernia, hala wagonowa, hala lokomotyw.',
  'Lakiernia to część zespołu hal: własny tor z tej samej przesuwnicy, oddzielona ścianą ogniową; magazyn farb naprzeciw jej ściany ppoż.',
  'Wózki i zestawy kołowe: z hali krótkimi torami wózków za przesuwnicą i torem do toczenia zestawów do wiaty kół.',
  'Szyny: rozładunek z wagonu na torze dojazdowym prosto na stojaki obok.',
  'Ciężarówki: brama północna, droga wokół zakładu, do każdego budynku; brama wschodnia do magazynu, waga zaraz za bramą placu.',
  'Odlewnia: piasek, blachy i złom dowozi droga od bramy północnej wzdłuż płotu, dalej przez plac przy zbiornikach do drogi wokół zakładu.',
  'Węgiel obok kotłowni; olej: cysterna, pompownia, zbiorniki, dystrybutor, plac do zawracania.',
  'Ludzie: pociąg, peron, kładka, portiernia przy bramie wschodniej. Interesanci: brama północna, biuro zakładu tuż za nią, parking osobowy naprzeciw.',
  'Między halami: korytarz zaplecza, trzy przejścia i tunel pod torami (z kanałów rewizyjnych do warsztatów).',
];
export const GAME_NOTES = [
  'Dwie węglarki stoją dziś na torze ładunkowym przy x 84–95, tuż za Z5 (x ≈ 82): w planie stoją na bocznicy magazynu, przy rampie.',
  'Manewr za Z5 i wjazd na bocznicę magazynu dalej kończą się w mgle: na mapie 200 m nie zmieści się łuk R150 (poszerzenie mapy to osobna decyzja).',
  'Biuro zakładu stoi 3 m od bramy: przy cennym łupie strażnik w portierni (okno na bramę) albo zamknięte drzwi.',
  'Wejścia do hal: bramy rolowane od przesuwnicy, drzwi od drogi pożarowej, przejścia przez zaplecze i tunel: kilka dróg do każdej hali.',
  'Tunel pod halami to cicha droga między halami i do warsztatów: strażnicy na górze mogą go przeoczyć.',
  'Przesuwnica 26 m mieści wagon osobowy (24,5 m), towarowy i lokomotywę manewrową; dłuższe wagony (26,4 m) już nie.',
  'Hale skrócone do 54 m: na tor wchodzą 2 wagony osobowe albo 3 towarowe.',
];

// What changed against the hand-edited draft in PR #367 (shown in the side panel).
export const CHANGES = [
  'Malarnia w osobnym budynku bez toru zniknęła: lakiernia to południowa nawa hali (tor 1 z przesuwnicy).',
  'Tor dojazdowy liczony, nie rysowany: łuki R150 (było ok. R55 i R72, podpis R190), 10 m prostej między łukami, rozjazd Z5 1:9 i wykolejnica. Wjeżdża przez wschodni płot prawie prostopadle, więc ścięty narożnik i brama pod 45° nie są potrzebne.',
  'Brama torowa przesuwna: słupki 3,4 i 4 m od osi toru (było 2,3–2,5 m), skrzydło nie wjeżdża na tor.',
  'Przesuwnica 26 m na wagony osobowe (była 11,7 m), kosztem hal: są o 10 m krótsze. Krótkie tory za nią służą wózkom, nie wagonom.',
  'Kładka: schody północne 5 m od toru, kończą się przy drodze; południowe biegną wzdłuż peronu.',
  'Magazyn: rampa przy bocznicy (1,9 m od osi), waga zaraz za bramą placu, droga do wagi nie kończy się na ścianie.',
  'Alejka garaży łączy się z drogą zwykłym skrzyżowaniem, bez wystającego półkola.',
  'Pompownia poza obwałowaniem, przy końcu drogi; ciężarówka na parkingu, nie przodem do płotu.',
  'Plac zestawów kołowych przy warsztatach (z torem do toczenia), plac wózków przy przesuwnicy, złom przy odlewni, skład szyn przy torze dojazdowym.',
  'Nowe: dojazd do kuźni, portiernia przy bramie wschodniej, magazyn farb, garaż zakładowy przy drodze.',
  'Odlewnia dwa razy większa (hala formierni, niższa oczyszczalnia, topialnia z kominem żeliwiaka), skład blach węższy (22 × 10 m) przy płocie.',
  'Hala wagonowa i hala lokomotyw z dachem szedowym (jak warsztaty), świetliki od północy.',
  'Budynki nie są już same prostokąty: odlewnia, kantor (przedsionek od drogi), kuźnia (L), biuro zakładu, garaż z biurem, stołówka z łaźnią, magazyny z biurami, lokomotywownia z dobudowanym warsztatem.',
  'Po audycie: peron przy kładce 5,5 m (3,55 m przejścia przy schodach), magazyn farb 9 m od trafo i naprzeciw ściany ppoż., kuźnia 2,5 m od kanału przesuwnicy.',
  'Po audycie: węglarki na bocznicy magazynu, plac do zawracania cysterny, dłuższy plac manewrowy (27,5 m) i plac na końcu drogi do lokomotywowni.',
  'Po audycie: duże biuro zakładu (ok. 1000 m²) przy bramie północnej, stary kantor to biuro kierownika wydziału; zasieki piasku i droga odlewni.',
  'Po audycie: zaplecze techniczne między halami (7 pomieszczeń, korytarz, 3 przejścia), kantor mistrza na antresoli +4 m, tunel pod torami.',
  'Po audycie końcowym: hala lokomotyw znów 16 m jak w grze (warsztaty i kuźnia 1,2 m na północ); bramy rolowane na 6 torach, drzwi hal od drogi pożarowej; portiernia przy bramie północnej.',
];

// ---- Height: mezzanines, work platforms and catwalks (h = floor height in metres) ----
// They stand above the ground plan, so they may pass over buildings. Each one is reached by stairs or a
// ladder that ends at its height, through a building (via), or from a touching catwalk at the same height.
// Beside a track a raised floor keeps 1.7 m from the axis (clear of a wagon's body); over a track it
// needs 5.5 m, over a road 4.7 m.
const E = (id, x0, x1, z0, z1, h, label, extra = {}) => ({ id, rect: { x0, x1, z0, z1 }, h, label, ...extra });
export const ELEVATED = [
  // Wagon hall: roof-access platforms between the tracks, the crane walkway along the north wall.
  E('pomWag1', -78, -40, 36.9, 40.1, 3.8, 'pomost'),
  E('pomWag2', -78, -40, 43.9, 47.1, 3.8, 'pomost'),
  E('suwWag', -88, -34, BACK.z0 - 0.8, BACK.z0, 8, '', { tagAt: [-38, 50.9] }),
  // Locomotive hall.
  E('pomLok', -78, -40, 62.4, 65.6, 3.2, 'pomost dachowy'),
  E('suwLok', -88, -34, 72.4, 73.2, 9, 'chodnik suwnicy'),
  // On the back rooms' roof: the foreman's office with windows onto both halls.
  E('antZap', -60, -34, BACK.z0, BACK.z1, 4, '', { tagAt: [-37, 56.3] }),
  // Paint shop: painting platforms on both sides of the wagon.
  E('pomLakS', -76, -40, 23.3, 26.1, 3, 'pomost lakierniczy'),
  E('pomLakN', -76, -40, 29.9, 31.2, 3, ''),
  // Workshop: tool and parts store on a mezzanine.
  E('antWar', -88, -70, 88.2, 94.7, 3.5, 'antresola: narzędziownia'),
  // Foundry: cupola charging platform outside, crane walkway in the moulding hall.
  E('zasyp', -31, -23, 137, 139, 6, 'pomost zasypowy'),
  E('suwOdl', -46, -45.2, 112, 139, 7, ''),
  // Pipe bridges with a walkway: heat main to the forge, compressed air over the ring road.
  E('estCiep', -24, -3, 80.9, 82.1, 5, 'estakada ciepłociągu'),
  E('estPow', -51.6, -50.4, 99, 112, 5.5, ''),
  // Coal conveyor gallery from the coal store into the boiler house (entered from inside it).
  E('galWeg', 1.2, 2.8, 74, 79.5, 7, '', { via: 'kotlownia' }),
  // Oil tanks: a walkway across both tank roofs; the tanker loading gantry by the pump house.
  E('dachZb', -6, 16, 143.4, 144.6, 10, 'kładka po dachach zbiorników'),
  E('nalewak', 16, 17, 127, 132.5, 3.4, ''),
  // Materials store: shelving mezzanine. Locomotive shed: sanding platform between the tracks.
  E('antMag', 18.5, 24.5, 80, 88, 3, ''),
  E('pomPiask', 64, 92, -17.3, -14.7, 3.5, 'pomost piaskowania'),
];
// Stairs up (rect, the height they reach, the building they stand in) and ladders (x0..z1, height).
export const STAIRS_UP = [
  { id: 'stWag1', rect: { x0: -84, x1: -78, z0: 37.6, z1: 39.4 }, to: 3.8, host: 'halaWag' },
  { id: 'stWag2', rect: { x0: -84, x1: -78, z0: 44.6, z1: 46.4 }, to: 3.8, host: 'halaWag' },
  { id: 'stLok', rect: { x0: -84, x1: -78, z0: 63.1, z1: 64.9 }, to: 3.2, host: 'halaLok' },
  { id: 'stLak', rect: { x0: -82, x1: -76, z0: 23.4, z1: 25.2 }, to: 3, host: 'lakiernia' },
  { id: 'stWar', rect: { x0: -70, x1: -64.5, z0: 92.7, z1: 94.5 }, to: 3.5, host: 'warsztaty' },
  { id: 'stZasyp', rect: { x0: -23, x1: -17, z0: 137.2, z1: 139 }, to: 6 },  // along the north wall, clear of the foundry road
  { id: 'stMag', rect: { x0: 18.5, x1: 20.3, z0: 88, z1: 91.5 }, to: 3, host: 'magMat' },
  { id: 'stZap', rect: { x0: -43.6, x1: -38.4, z0: 52.6, z1: 53.8 }, to: 4, host: 'zaplecze' },
];
export const LADDERS = [
  { id: 'drWag', rect: { x0: -87.8, x1: -87, z0: BACK.z0 - 1.6, z1: BACK.z0 - 0.8 }, to: 8, host: 'halaWag' },
  { id: 'drLok', rect: { x0: -87.8, x1: -87, z0: 71.6, z1: 72.4 }, to: 9, host: 'halaLok' },
  { id: 'drLak', rect: { x0: -76.8, x1: -76, z0: 30.5, z1: 31.3 }, to: 3, host: 'lakiernia' },
  { id: 'drOdl', rect: { x0: -45.2, x1: -44.4, z0: 112.2, z1: 113 }, to: 7, host: 'odlewnia' },
  { id: 'drCiep', rect: { x0: -4.4, x1: -3.6, z0: 80.1, z1: 80.9 }, to: 5 },
  { id: 'drPow', rect: { x0: -51.4, x1: -50.6, z0: 112, z1: 112.8 }, to: 5.5, host: 'sprez' },
  { id: 'drZb', rect: { x0: -6.8, x1: -6, z0: 143.6, z1: 144.4 }, to: 10, in: 'bund' },
  { id: 'drNal', rect: { x0: 16, x1: 17, z0: 126.2, z1: 127 }, to: 3.4 },
  { id: 'drPiask', rect: { x0: 92, x1: 92.8, z0: -16.4, z1: -15.6 }, to: 3.5, host: 'lokomotywownia' },
];
PIPES.push({ color: '#d9c27a', pts: [[84, -24], [84, -17.3]] });
NOTES.push({ at: [35.2, 6.8], text: 'kładka +7,2', small: true, align: 'left' });
// ---- Below ground ----
// The tunnel (2.5 m down) links the inspection pits of tracks 2–6; stairs down in the back rooms'
// stairwell and in the workshop. A tunnel end is open into a pit or has stairs down.
export const UNDER = {
  tunnels: [{ id: 'tunel', rect: { x0: -43.6, x1: -42, z0: 34, z1: 77.2 }, depth: 2.5, label: 'tunel −2,5 m', ends: ['pit', 'stairs'] }],
  stairs: [
    { id: 'zejZap', rect: { x0: -43.6, x1: -38.4, z0: 54, z1: 55.2 }, host: 'zaplecze', tunnel: 'tunel' },
    { id: 'zejWar', rect: { x0: -43.6, x1: -42, z0: 75.2, z1: 77.2 }, host: 'warsztaty', tunnel: 'tunel' },
  ],
};
// Fire walls (drawn red): the paint shop's wall facing the paint store.
export const FIRE_WALLS = [{ pts: [[-70, 23], [-51, 23]], label: 'ściana ppoż.' }];
// Wagons standing on a track (x0..x1 along it): two loaded coal wagons at the warehouse dock.
export const WAGONS = [
  { track: 'whSiding', x0: 64.5, x1: 78.5, kind: 'coal' },
  { track: 'whSiding', x0: 80, x1: 94, kind: 'coal' },
];
NOTES.push(
  { at: [-74, 56.25], text: 'korytarz', small: true },
  { at: [-50, 56.25], text: 'antresola: kantor mistrza', small: true },
);

export const VERTICAL = [
  'Hale: pomosty między torami (+3,2 i +3,8 m) z schodami od strony kozłów, chodniki suwnic pod dachem (+8 i +9 m) z drabiną w narożniku.',
  'Lakiernia: pomosty po obu stronach wagonu (+3 m). Warsztaty i magazyn materiałów: antresole (+3–3,5 m).',
  'Odlewnia: pomost zasypowy żeliwiaka (+6 m) ze schodami z zewnątrz, chodnik suwnicy (+7 m).',
  'Estakady: ciepłociąg z kotłowni do kuźni (+5 m), sprężone powietrze nad drogą (+5,5 m); galeria przenośnika węgla (+7 m).',
  'Zbiorniki: drabina i kładka po dachach (+10 m), nalewak cystern (+3,4 m). Lokomotywownia: pomost piaskowania (+3,5 m).',
  'Zaplecze między halami: parter z pomieszczeniami i korytarzem, antresola +4 m z kantorem mistrza (okna na obie hale), pod spodem tunel −2,5 m między kanałami rewizyjnymi do warsztatów.',
  'Biuro zakładu: parter i 2 piętra (ok. 11 m), dwie klatki schodowe: od drogi i ewakuacyjna od zachodu.',
];
