// Depot 6 grey-box shells (#376): wall heights, roofs, door sizes, zones and hall cells. All metres.
// Walls stand INSIDE the item's rectangle. Colours are palette hexes (docs/DEPOT6_BUILD.md section 6).

export const COLOR = {
  brick: 0x94543c, brickDark: 0x743c2b, silicate: 0x85837b, plaster: 0xb5b1a0, rust: 0x5a3a26,
  concrete: 0x8f8d84, darkConcrete: 0x5f5d56, tar: 0x2a2926, dirt: 0x5b5443, fence: 0x7a7870,
  glass: 0x3a4448, steel: 0x2b2d27, coal: 0x14160f,
};

export const WALL_T = 0.4;        // wall thickness
export const INNER_T = 0.2;       // zaplecze room partitions
export const INNER_H = 4;
export const BAKE_CELL = 24;      // merge cell (m) for the shell zones: bigger cells = fewer draws

// Wall top (eaves) per item id. 'g1_*' style keys match every item with that prefix.
export const HEIGHT = {
  halaWag: 10, halaLok: 10, lakiernia: 10, warsztaty: 10, przybudowka: 6, kuznia: 7, socjal: 4, zaplecze: 4,
  odlewnia: 9, biuro: 10, lokomotywownia: 8, magazyn: 7, kotlownia: 6, kantor: 7, garaz: 5.5,
  stolowka: 4.5, magMat: 4.5, 'g1_*': 2.6, 'g2_*': 2.6, 'g2b_*': 2.6, garMur: 3,
};
export const HEIGHT_DEFAULT = 3.2;   // every other small 'new' building
// Parts that differ from the main height: id -> { partIndex: height }
export const PART_HEIGHT = {
  biuro: { 1: 4 },                   // gatehouse
  stolowka: { 1: 4.5 },              // laznia
  magMat: { 1: 4.5 },
  garaz: { 1: 3.5 },                 // the little office
  lokomotywownia: { 1: 5, 2: 5 },    // workshop parts
};

// Wall colour per id (default brick). Garage keys are prefixes.
export const WALL_COLOR = {
  biuro: 'silicate', portiernia: 'silicate', kantor: 'silicate', budkaWag: 'silicate', sprez: 'silicate',
  pompownia: 'silicate', stolowka: 'silicate', magMat: 'silicate', socjal: 'silicate', zaplecze: 'silicate',
  'g1_*': 'rust', 'g2_*': 'rust', 'g2b_*': 'rust',
  garMur: 'plaster', magFarb: 'plaster', garaz: 'plaster', piaskownica: 'plaster',
};
export const ROOF_COLOR = { 'g1_*': 'rust', 'g2_*': 'rust', 'g2b_*': 'rust' };   // default tar paper

// Roof kinds: saw (teeth along x, glass face to +z), gable (ridge along the longer side), else flat.
export const ROOF = {
  halaWag: 'saw', halaLok: 'saw', warsztaty: 'saw',
  odlewnia: 'gable', magazyn: 'gable', lokomotywownia: 'gable',
};
export const ROOF_FLAT_T = 0.25;
export const SAW = { pitch: 6, rise: 2.5, glassT: 0.06 };
export const GABLE_RISE = 3;

// Brick buildings taller than this get darker pilasters on the outside.
export const PILASTER = { minH: 6, every: 6, along: 0.6, out: 0.25 };

// Openings. Plain door top 2.2; a 'gate' 5.0 m high (4.0 if the wall is under 6 m).
export const DOOR = { top: 2.2, gateTop: 5, gateTopLow: 4, lowWall: 6, autoWidth: 1.2 };
export const GARAGE_DOOR = { width: 2.4, top: 2.2, thick: 0.25, side: { 'g1_': 'N', 'g2_': 'S', 'g2b_': 'S' } };
// Extra openings [x0, z0, x1, z1, topMetres]: where the shed tracks cross the loco shed's end walls.
export const EXTRA_DOORS = {
  lokomotywownia: [-13, -19].flatMap((z) => [56, 96].map((x) => [x, z - 2.5, x, z + 2.5, 5])),
};
// Door picked by hand instead of the nearest-road rule: id -> [x0, z0, x1, z1].
export const DOOR_OVERRIDE = {};
// Items that are only a ground patch, and their colour.
export const PATCH_COLOR = { table: 'darkConcrete', waga: 'concrete', wegiel: 'coal', bund: 'dirt' };
export const PATCH_KINDS = ['lot', 'scale', 'table', 'bund'];
export const PATCH_H = 0.03;

export const DOCK_H = 1.2;
export const BUND = { h: 1.0, t: 0.3, gap: 1.5 };
export const TANK_V_H = 10;
export const TANK_H_R = 1.5;
export const CHIMNEY_H = [25, 18];  // boiler, cupola (same order as CHIMNEYS)
export const WIATA = { y: 4.5, t: 0.25, post: 0.3, rows: 3, inset: 1.5 };
export const CONTAINER_H = 2.6;
export const DYSTR_H = 1.8;
export const TRAFO = { box: 2.4, fenceH: 2, fenceT: 0.1, inset: 1.2, gate: 1.2 };

// Not built here (the station and bridge are reused from depot2 by the place).
export const SKIP = ['peron', 'dworzec', 'skrzydlo', 'nastawnia', 'wieza', 'budka'];
// Built as special props instead of boxes with walls.
export const PROPS = ['trafo', 'wegiel', 'wiata', 'kontenery', 'dystr', 'tankH', 'rampa', 'bund'];

// Zones (one createZone each). Members: item ids, 'g1_*' prefixes, 'TANKS', 'chimney:boiler', 'chimney:cupola'.
export const ZONES = {
  halls: ['przybudowka', 'warsztaty', 'kuznia', 'socjal', 'halaLok', 'zaplecze', 'halaWag', 'lakiernia', 'table', 'magFarb', 'trafo'],
  foundry: ['placKol', 'wiata', 'sprez', 'odlewnia', 'piasek', 'sklBlach', 'chimney:cupola'],
  tanks: ['bund', 'tankH', 'TANKS', 'pompownia', 'dystr', 'parkCiez', 'placZlomu', 'kontenery', 'garaz'],
  office: ['biuro', 'parkOs'],
  strip: ['portiernia', 'parkUAZ', 'stolowka', 'magMat', 'kantor', 'kotlownia', 'chimney:boiler', 'wegiel', 'sklSzyn', 'placWoz'],
  garages: ['g1_*', 'g2_*', 'g2b_*', 'garMur'],
  yard: ['magazyn', 'rampa', 'budkaWag', 'waga'],
  shed: ['lokomotywownia', 'piaskownica'],
};
export const ZONE_PAD = 2;

// Hall cells: interiors switch on inside the cell or within OPEN_RANGE of one of its openings.
export const CELLS = {
  lakiernia: ['lakiernia'], halaWag: ['halaWag'], zaplecze: ['zaplecze'], halaLok: ['halaLok'],
  warsztaty: ['warsztaty', 'przybudowka'], kuznia: ['kuznia', 'socjal'],
};
export const OPEN_RANGE = 12;
export const FLOOR_H = 0.03;
