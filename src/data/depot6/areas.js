// Depot plan 6, ground: fences, roads, paths, areas, vehicles, trees, notes, pipes (metres).
// tools/depot-plan.html draws this; the game's depot6 generator will read it.
import { PLACES as P, MAP } from '../depot2.js';
import { RAIL, SIDING_INFO } from './tracks.js';
export { MAP };

// ---- Fences and gates ----
// A gate is an opening of width w centred on `at`; kind 'hole' is a hole in the fence (a back way in).
export const FENCES = [
  { id: 'works', pts: [[-98, 12.8], [27, 12.8], [27, 155], [-98, 155], [-98, 12.8]], gates: [
    { at: [-60, 155], w: 8, label: 'brama' },
    { at: [27, 33], w: 7.5, label: 'brama' },
    // The rail gate's south post is the fence corner; the gate slides north along the fence.
    { span: [[27, 12.8], [27, SIDING_INFO.fenceZ + 4]], rail: true, label: 'brama przesuwna', labelAt: [26, 19.4], align: 'right' },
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

NOTES.push({ at: [35.2, 6.8], text: 'kładka +7,2', small: true, align: 'left' });
NOTES.push(
  { at: [-74, 56.25], text: 'korytarz', small: true },
  { at: [-50, 56.25], text: 'antresola: kantor mistrza', small: true },
);
PIPES.push({ color: '#d9c27a', pts: [[84, -24], [84, -17.3]] });
