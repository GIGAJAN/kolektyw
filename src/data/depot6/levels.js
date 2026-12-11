// Depot 6 heights and depths: mezzanines, catwalks, stairs, ladders, the tunnel, fire walls, wagons.
import { walk } from './geometry.js';
import { BACK } from './buildings.js';
import { NOTES, PIPES } from './areas.js';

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

