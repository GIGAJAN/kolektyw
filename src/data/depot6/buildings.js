// Depot 6 buildings and objects: halls, rooms, tanks, chimneys, the footbridge.
import { PLACES as P } from '../depot2.js';
import { walk } from './geometry.js';
import { RAIL, TABLE, siding, gt, east, game } from './tracks.js';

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
export const BACK = {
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

