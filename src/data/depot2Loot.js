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
      id: 'car', risk: 'low', count: [7, 8], table: CHEAP, spots: [   // by the car in the bushes and the garages' backs
        { kind: 'loose', x: 8.5, z: 131, turn: 0.4 }, { kind: 'loose', x: 16.5, z: 130, turn: 1.9 }, { kind: 'rubble', x: 4, z: 138, turn: 0.2 },
        { kind: 'loose', x: 15, z: 141, turn: 2.6 }, { kind: 'rubble', x: 9, z: 120, turn: 1.2 },
        { kind: 'wall', x: 11.4, z: 99, snap: true }, { kind: 'wall', x: 11.4, z: 106, snap: true }, { kind: 'facade', x: 8, z: 110.4, snap: true },
        { kind: 'wall', x: 4.7, z: 103, snap: true }, { kind: 'loose', x: 12, z: 125, turn: 0.9 }, { kind: 'rubble', x: 6, z: 113, turn: 2.1 },
      ],
    },
    {
      id: 'ditch', risk: 'low', count: [4, 6], table: CHEAP, spots: [   // the drainage ditch and the culvert's pit
        { kind: 'loose', x: -85, z: -6, turn: 0 }, { kind: 'loose', x: -58, z: -6.2, turn: 0.3 }, { kind: 'rubble', x: -50, z: -5.8, turn: 0 },
        { kind: 'loose', x: 58, z: -6, turn: 0 }, { kind: 'loose', x: 85, z: -6.1, turn: 0.2 }, { kind: 'rubble', x: -66, z: 10, turn: 0.5 },
        { kind: 'loose', x: -65.6, z: 11.6, turn: 1.2 }, { kind: 'loose', x: 48, z: -6, turn: 0.1 },
      ],
    },
    // ---- medium risk ----
    {
      id: 'warehouse', risk: 'medium', count: [9, 12], table: MEDIUM, spots: [   // inside (floor 1.1 m up) and on its outer walls
        { kind: 'wall', x: 31, y: 1.1, z: 24.2, snap: true }, { kind: 'wall', x: 34, y: 1.1, z: 24.2, snap: true },
        { kind: 'inWall', x: 44, y: 1.1, z: 24.2, snap: true }, { kind: 'wall', x: 53, y: 1.1, z: 24.2, snap: true },
        { kind: 'wall', x: 29, y: 1.1, z: 15.4, snap: true }, { kind: 'inWall', x: 45, y: 1.1, z: 15.4, snap: true },
        { kind: 'wall', x: 25.2, y: 1.1, z: 20, snap: true }, { kind: 'wall', x: 52, y: 1.1, z: 15.4, snap: true },
        { kind: 'facade', x: 40, z: 25.3, snap: true }, { kind: 'wall', x: 55, z: 25.3, snap: true },
        { kind: 'wall', x: 37, y: 1.1, z: 15.4, snap: true }, { kind: 'wall', x: 25.2, y: 1.1, z: 18, snap: true }, { kind: 'facade', x: 48, z: 25.3, snap: true },
      ],
    },
    {
      id: 'boiler', risk: 'medium', count: [3, 5], table: MEDIUM, spots: [   // outside the boiler house (a closed brick box)
        { kind: 'wall', x: 49.9, z: 70, snap: true }, { kind: 'facade', x: 55, z: 66.1, snap: true },
        { kind: 'wall', x: 57, z: 73.9, snap: true }, { kind: 'facade', x: 60.1, z: 69, snap: true },
        { kind: 'wall', x: 49.9, z: 67, snap: true }, { kind: 'wall', x: 57, z: 65.8, snap: true },
      ],
    },
    {
      id: 'station', risk: 'medium', count: [5, 6], table: MEDIUM, spots: [   // the station building (floor 0.38 m up) and its wing
        { kind: 'wall', x: -9, y: 0.38, z: -12.4, snap: true }, { kind: 'wall', x: 7, y: 0.38, z: -12.4, snap: true },
        { kind: 'inWall', x: -11.6, y: 0.38, z: -8, snap: true }, { kind: 'wall', x: 11.6, y: 0.38, z: -11, snap: true },
        { kind: 'inWall', x: -5, y: 0.38, z: -5.6, snap: true }, { kind: 'wall', x: -3, y: 0.38, z: -17.4, snap: true },
        { kind: 'facade', x: -3, z: -18.3, snap: true },
      ],
    },
    // ---- high risk: the good cable ----
    {
      id: 'signalBox', risk: 'high', count: [3, 5], table: RICH, spots: [   // relay room below (racks, walls)
        { kind: 'wall', x: -85.2, z: -11, snap: true }, { kind: 'wall', x: -87, z: -13, snap: true },
        { kind: 'inWall', x: -88.6, z: -8.5, snap: true }, { kind: 'wall', x: -85, z: -8.5, snap: true },
        { kind: 'wall', x: -86, z: -10, snap: true }, { kind: 'wall', x: -88, z: -12, snap: true },
      ],
    },
    { id: 'office', risk: 'high', count: [3, 5], table: RICH, spots: 'office' },   // desks and cabinets: office.lootSpots (the building's own)
    {
      id: 'graveyard', risk: 'high', count: [9, 12], table: RICH, spots: [   // wagon sides, the locomotive, heaps
        { kind: 'machine', x: 44, z: 99.6, y: 0.85, snap: true }, { kind: 'machine', x: 55.5, z: 99.6, y: 0.85, snap: true }, { kind: 'machine', x: 67, z: 96.4, y: 0.85, snap: true },
        { kind: 'machine', x: 82, z: 99.6, y: 0.85, snap: true }, { kind: 'machine', x: 52, z: 106.4, y: 0.85, snap: true }, { kind: 'machine', x: 63.4, z: 109.6, y: 0.85, snap: true },
        { kind: 'machine', x: 79, z: 106.4, y: 0.85, snap: true }, { kind: 'machine', x: 90.5, z: 109.6, y: 0.85, snap: true }, { kind: 'machine', x: 55, z: 120.4, y: 0.85, snap: true },
        { kind: 'machine', x: 89, z: 123.6, y: 0.85, snap: true }, { kind: 'machine', x: 70, z: 120.4, y: 0.85, snap: true }, { kind: 'machine', x: 76, z: 123.6, y: 0.85, snap: true },
        { kind: 'rubble', x: 51, z: 101.5, turn: 0.4 }, { kind: 'rubble', x: 85, z: 116, turn: 1.4 }, { kind: 'rubble', x: 60, z: 115.5, turn: 2.2 },
      ],
    },
    {
      id: 'workshops', risk: 'high', count: [6, 8], table: RICH, spots: [   // the works' sawtooth wing: rooms along x -79..-57, z 106..152
        { kind: 'wall', x: -66, z: 115.5, snap: true }, { kind: 'wall', x: -65, z: 116.5, snap: true }, { kind: 'wall', x: -62, z: 128.5, snap: true },
        { kind: 'wall', x: -72, z: 127.5, snap: true }, { kind: 'inWall', x: -68, z: 140.5, snap: true }, { kind: 'wall', x: -70, z: 141.5, snap: true },
        { kind: 'wall', x: -71, z: 151.2, snap: true }, { kind: 'machine', x: -74.5, z: 147, snap: true }, { kind: 'machine', x: -60.5, z: 148.2, snap: true },
        { kind: 'machine', x: -72.2, z: 143.6, snap: true },
      ],
    },
  ],
};
