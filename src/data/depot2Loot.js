// Loot of the new depot (#314, docs/DEPOT_REBUILD.md section 1, "Loot grows with risk"): the spots and how many of
// them get a piece on every raid (src/raid/depot2/loot.js, rolled again on each enter like the old depot's).
//   cheap near the car and the ditch -> medium in the warehouse, boiler house and station -> rich in the signal box,
//   the works office, the graveyard and the workshops -> the traction motor, one, on its marked bench.
// (Wagon bodies start 0.85 m up, so wagon spots say y: 0.85.)
// A spot is { kind, x, z, y?, turn?, snap? } (src/raid/cableSpots.js): `snap` slides it onto the nearest wall, wagon or
// machine face (a loose coil if none is near); y is the floor under it (default: the ground there, the ditch floor in the ditch).
// Rough x, z are fine. `count`: a number or [min, max] pieces per raid out of the zone's spots; `table`: [item id, weight].
// Rule of #304: a bike must not take everything (bag 20 kg); rule of #320: playtesters found too few cables, so counts are about +50%.

const CHEAP = [['extension_cord', 4], ['telephone_cable', 4], ['power_cable_aluminium', 2.5], ['coax_cable', 1.5]];
const MEDIUM = [
  ['extension_cord', 2], ['telephone_cable', 3], ['power_cable_aluminium', 3], ['coax_cable', 1.5],
  ['power_cable_copper', 2.5], ['motor_winding', 1.5], ['lead_sheathed_cable', 0.5],
];
const RICH = [
  ['power_cable_copper', 3.5], ['motor_winding', 3], ['lead_sheathed_cable', 2], ['catenary_wire', 2],
  ['coax_cable', 1.5], ['telephone_cable', 1.5], ['power_cable_aluminium', 1],
];

export const DEPOT2_LOOT = {
  // The jackpot: a traction motor (items.js: 26 kg, car only, over half a Lada's bag) on the marked bench of the electrical shop
  // (worksRooms.js electricShop: bench centre -67, 146.5, top 0.95). Always there, one per raid.
  motor: { x: -67, y: 0.95, z: 146.5, ry: 0, scale: 1.1 },
  viewRange: 55,   // m: pieces further than this are switched off (checked 2x a second); the fog ends at 50

  zones: [
    // ---- low risk: cheap cable ----
    {
      id: 'car', risk: 'low', count: [2, 3], table: CHEAP, spots: [   // dumped finds in the bushes by the car (the garages' walls are their own zone)
        { kind: 'loose', x: 8.5, z: 131, turn: 0.4 }, { kind: 'loose', x: 16.5, z: 130, turn: 1.9 },
        { kind: 'rubble', x: 4, z: 138, turn: 0.2 }, { kind: 'rubble', x: 9, z: 120, turn: 1.2 },
      ],
    },
    {
      id: 'garages', risk: 'low', count: [4, 4], table: CHEAP, spots: [   // the four brick boxes (x 5..11, z 95..110, 2.8 m): east and west backs, the two ends
        { kind: 'wall', x: 11.4, z: 96.9, snap: true }, { kind: 'inWall', x: 11.4, z: 100.6, snap: true },
        { kind: 'wall', x: 11.4, z: 104.4, snap: true }, { kind: 'wall', x: 11.4, z: 108.1, snap: true },
        { kind: 'wall', x: 4.6, z: 96.9, snap: true }, { kind: 'wall', x: 4.6, z: 100.6, snap: true },
        { kind: 'inWall', x: 4.6, z: 104.4, snap: true }, { kind: 'wall', x: 4.6, z: 108.1, snap: true },
        { kind: 'facade', x: 8, z: 94.8, h: 0.4, length: 2, snap: true }, { kind: 'facade', x: 8, z: 110.2, h: 0.4, length: 2, snap: true },
      ],
    },
    {
      id: 'ditch', risk: 'low', count: [4, 5], table: CHEAP, spots: [   // cable in the dug-up furrow along the drainage ditch (z -6, floor 0.6 m down; not at the culvert x -66)
        { kind: 'trench', x: -96, z: -6 }, { kind: 'trench', x: -89, z: -6.1 }, { kind: 'trench', x: -82, z: -5.9 }, { kind: 'trench', x: -75, z: -6 },
        { kind: 'trench', x: -60, z: -6.1 }, { kind: 'trench', x: -53.5, z: -6 }, { kind: 'trench', x: -47.8, z: -6 },
        { kind: 'trench', x: 47.8, z: -6 }, { kind: 'trench', x: 54, z: -5.9 }, { kind: 'trench', x: 61, z: -6 }, { kind: 'trench', x: 68, z: -6.1 },
        { kind: 'trench', x: 75, z: -6 }, { kind: 'trench', x: 82, z: -6 }, { kind: 'trench', x: 89, z: -5.9 }, { kind: 'trench', x: 96, z: -6 },
        { kind: 'rubble', x: -50, z: -5.8, turn: 0 }, { kind: 'rubble', x: -66, z: 10, turn: 0.5 },   // dumped finds: beside the ditch, in the culvert's pit
      ],
    },
    {
      id: 'poles', risk: 'low', count: [1, 2], table: CHEAP, spots: [   // down a pole from the line above: the main line's masts (6.5 m, face to the station side) and the works yard's lamp posts (3.4 m)
        { kind: 'overhead', x: -90, z: -3.38, nx: 0, nz: -1 }, { kind: 'overhead', x: -45, z: -3.38, nx: 0, nz: -1 },
        { kind: 'overhead', x: 45, z: -3.38, nx: 0, nz: -1 }, { kind: 'overhead', x: 90, z: -3.38, nx: 0, nz: -1 },
        { kind: 'overhead', x: -69.85, z: 60, nx: 1, nz: 0, h: 0.5, length: 2.3 }, { kind: 'overhead', x: -80.15, z: 66, nx: -1, nz: 0, h: 0.5, length: 2.3 },
      ],
    },
    // ---- medium risk ----
    {
      id: 'warehouse', risk: 'medium', count: [8, 9], table: MEDIUM, spots: [   // inside (floor 1.1 m up) and on its outer walls
        { kind: 'wall', x: 31, y: 1.1, z: 24.2, snap: true }, { kind: 'wall', x: 34, y: 1.1, z: 24.2, snap: true },
        { kind: 'inWall', x: 44, y: 1.1, z: 24.2, snap: true }, { kind: 'wall', x: 53, y: 1.1, z: 24.2, snap: true },
        { kind: 'wall', x: 29, y: 1.1, z: 15.4, snap: true }, { kind: 'inWall', x: 45, y: 1.1, z: 15.4, snap: true },
        { kind: 'wall', x: 25.2, y: 1.1, z: 20, snap: true }, { kind: 'wall', x: 52, y: 1.1, z: 15.4, snap: true },
        { kind: 'facade', x: 40, z: 25.3, snap: true }, { kind: 'wall', x: 55, z: 25.3, snap: true },
        { kind: 'wall', x: 37, y: 1.1, z: 15.4, snap: true }, { kind: 'wall', x: 25.2, y: 1.1, z: 18, snap: true }, { kind: 'facade', x: 48, z: 25.3, snap: true },
      ],
    },
    {
      id: 'boiler', risk: 'medium', count: [3, 4], table: MEDIUM, spots: [   // outside the boiler house (a closed brick box)
        { kind: 'wall', x: 49.9, z: 70, snap: true }, { kind: 'facade', x: 55, z: 66.1, snap: true },
        { kind: 'wall', x: 57, z: 73.9, snap: true }, { kind: 'facade', x: 60.1, z: 69, snap: true },
        { kind: 'wall', x: 49.9, z: 67, snap: true }, { kind: 'wall', x: 57, z: 65.8, snap: true },
      ],
    },
    {
      id: 'station', risk: 'medium', count: [4, 5], table: MEDIUM, spots: [   // the station building (floor 0.38 m up) and its wing
        { kind: 'wall', x: -9, y: 0.38, z: -12.4, snap: true }, { kind: 'wall', x: 7, y: 0.38, z: -12.4, snap: true },
        { kind: 'inWall', x: -11.6, y: 0.38, z: -8, snap: true }, { kind: 'wall', x: 11.6, y: 0.38, z: -11, snap: true },
        { kind: 'inWall', x: -5, y: 0.38, z: -5.6, snap: true }, { kind: 'wall', x: -3, y: 0.38, z: -17.4, snap: true },
        { kind: 'facade', x: -3, z: -18.3, snap: true },
        { kind: 'overhead', x: -7, z: -13.3, h: 0.6, length: 2.6, snap: true }, { kind: 'overhead', x: 3.5, z: -18.4, h: 0.5, length: 2.4, snap: true },   // service drops from the line
      ],
    },
    {
      id: 'guardHut', risk: 'medium', count: [2, 3], table: MEDIUM, spots: [   // the guards' hut (x 33.5..38.5, z -13..-7, 2.4 m); they come back to it
        { kind: 'wall', x: 33.3, z: -10, snap: true }, { kind: 'wall', x: 36, z: -6.8, snap: true }, { kind: 'facade', x: 37.4, z: -6.8, h: 0.4, length: 1.8, snap: true },
        { kind: 'wall', x: 34.5, z: -13.2, snap: true }, { kind: 'inWall', x: 38.7, z: -9.5, snap: true }, { kind: 'wall', x: 34, z: -10, snap: true },
      ],
    },
    {
      id: 'oilShed', risk: 'medium', count: [2, 3], table: MEDIUM, spots: [   // the oil shed (x -97..-94, z 78..82, 2.6 m): outside and the bare inner west wall between the barrels
        { kind: 'wall', x: -95.5, z: 77.6, snap: true }, { kind: 'facade', x: -95.5, z: 82.4, h: 0.4, length: 1.9, snap: true },
        { kind: 'wall', x: -93.8, z: 78.6, snap: true }, { kind: 'wall', x: -96.6, z: 80, snap: true },
      ],
    },
    {
      id: 'waterTower', risk: 'medium', count: [1, 2], table: CHEAP, spots: [   // the water tower's straight panels (7 m tall); a feed line comes down it
        { kind: 'overhead', x: -50, z: -14, h: 0.9, length: 2.4, snap: true }, { kind: 'facade', x: -50, z: -20, h: 1.2, length: 2.5, snap: true },
        { kind: 'wall', x: -47.1, z: -17, snap: true },
      ],
    },
    // ---- high risk: the good cable ----
    {
      id: 'signalBox', risk: 'high', count: [4, 5], table: RICH, spots: [   // relay room below (racks, walls)
        { kind: 'wall', x: -85.2, z: -11, snap: true }, { kind: 'wall', x: -87, z: -13, snap: true },
        { kind: 'inWall', x: -88.6, z: -8.5, snap: true }, { kind: 'wall', x: -85, z: -8.5, snap: true },
        { kind: 'wall', x: -86, z: -10, snap: true }, { kind: 'wall', x: -88, z: -12, snap: true },
        // the upper floor (slab top 3.2 m): the north and east walls, clear of the desk on the south wall and the stairs on the west
        { kind: 'wall', x: -88, y: 3.2, z: -13.6, snap: true }, { kind: 'inWall', x: -85.6, y: 3.2, z: -13.6, snap: true }, { kind: 'wall', x: -84.4, y: 3.2, z: -11.5, snap: true },
      ],
    },
    {
      id: 'substation', risk: 'high', count: [3, 4], table: RICH, spots: [   // the transformer hut (x -56.6..-53.4, z 61.2..64.8, 3 m): kept clear of the alarm cabinet on the inner north wall (x -55.6..-54.7)
        { kind: 'wall', x: -55, z: 60.8, snap: true }, { kind: 'overhead', x: -53.2, z: 63.4, h: 0.6, length: 1.9, snap: true }, { kind: 'inWall', x: -53.2, z: 62, snap: true },
        { kind: 'wall', x: -55.8, z: 65.2, snap: true }, { kind: 'facade', x: -54, z: 65.2, h: 0.5, length: 2, snap: true }, { kind: 'wall', x: -56.8, z: 61.8, snap: true },
        { kind: 'wall', x: -55.8, z: 61.7, snap: true },   // inside, on the south wall, west of the transformer
      ],
    },
    {
      id: 'worksNave', risk: 'high', count: [4, 5], table: RICH, spots: [   // the high nave (x -95..-79, z 104..154): walls, the pit sides (floor -1.6) and the sides of the loco and the wagon on the jacks
        { kind: 'wall', x: -94.2, z: 119, snap: true }, { kind: 'inWall', x: -94.2, z: 127, snap: true }, { kind: 'wall', x: -79.8, z: 125, snap: true },
        { kind: 'inWall', x: -79.8, z: 138, snap: true }, { kind: 'wall', x: -87, z: 153.2, snap: true }, { kind: 'wall', x: -87, z: 104.8, snap: true },
        { kind: 'wall', x: -91.3, z: 134, y: -1.6, h: 0.7, snap: true }, { kind: 'wall', x: -89.7, z: 119, y: -1.6, h: 0.7, snap: true },
        { kind: 'wall', x: -84.3, z: 125, y: -1.6, h: 0.7, snap: true }, { kind: 'wall', x: -82.7, z: 120, y: -1.6, h: 0.7, snap: true },
        { kind: 'machine', x: -88.8, z: 126, y: 0.5, snap: true }, { kind: 'machine', x: -92.2, z: 125, y: 0.5, snap: true }, { kind: 'machine', x: -84.8, z: 134, y: 1.9, snap: true },
      ],
    },
    { id: 'office', risk: 'high', count: [3, 4], table: RICH, spots: 'office' },   // desks and cabinets: office.lootSpots (the building's own)
    {
      id: 'graveyard', risk: 'high', count: [8, 9], table: RICH, spots: [   // wagon sides, the locomotive, heaps
        { kind: 'machine', x: 44, z: 99.6, y: 0.85, snap: true }, { kind: 'machine', x: 55.5, z: 99.6, y: 0.85, snap: true }, { kind: 'machine', x: 67, z: 96.4, y: 0.85, snap: true },
        { kind: 'machine', x: 82, z: 99.6, y: 0.85, snap: true }, { kind: 'machine', x: 52, z: 106.4, y: 0.85, snap: true }, { kind: 'machine', x: 63.4, z: 109.6, y: 0.85, snap: true },
        { kind: 'machine', x: 79, z: 106.4, y: 0.85, snap: true }, { kind: 'machine', x: 90.5, z: 109.6, y: 0.85, snap: true }, { kind: 'machine', x: 55, z: 120.4, y: 0.85, snap: true },
        { kind: 'machine', x: 89, z: 123.6, y: 0.85, snap: true }, { kind: 'machine', x: 70, z: 120.4, y: 0.85, snap: true }, { kind: 'machine', x: 76, z: 123.6, y: 0.85, snap: true },
        { kind: 'rubble', x: 51, z: 101.5, turn: 0.4 }, { kind: 'rubble', x: 85, z: 116, turn: 1.4 }, { kind: 'rubble', x: 60, z: 115.5, turn: 2.2 },
      ],
    },
    {
      id: 'workshops', risk: 'high', count: [4, 5], table: RICH, spots: [   // the works' sawtooth wing: rooms along x -79..-57, z 106..152
        { kind: 'wall', x: -66, z: 115.5, snap: true }, { kind: 'wall', x: -65, z: 116.5, snap: true }, { kind: 'wall', x: -62, z: 128.5, snap: true },
        { kind: 'wall', x: -72, z: 127.5, snap: true }, { kind: 'inWall', x: -68, z: 140.5, snap: true }, { kind: 'wall', x: -70, z: 141.5, snap: true },
        { kind: 'wall', x: -71, z: 151.2, snap: true }, { kind: 'machine', x: -74.5, z: 147, snap: true }, { kind: 'machine', x: -60.5, z: 148.2, snap: true },
        { kind: 'machine', x: -72.2, z: 143.6, snap: true },
      ],
    },
  ],
};
