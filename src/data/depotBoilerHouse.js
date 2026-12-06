// The depot's dead boiler house (kotłownia, КОТЕЛЬНАЯ) in the yard's south-west corner, with its
// tall chimney and a coal lean-to (#300). All in world metres (north = +z). Used by
// src/raid/depotBoilerHouse.js and depotBoilerHouseInside.js.
export const BOILER_HOUSE = {
  // the house: outside box, walls and heights
  x0: 14.5, x1: 23.5, z0: -56.8, z1: -49.8,
  wall: 0.4, eaves: 4.5, ridge: 6.5, overhang: 0.4, plinth: 0.4, floorTop: 0.03,
  // green steel door in the north wall (faces the coal heap); starts ajar (radians, swings into the room)
  door: { x: 19.0, w: 1.2, h: 2.2, ajar: 1.2 },
  // arched windows: rectangular part from sill to sill + rect, plus a half-round top (radius w / 2)
  window: { w: 1.2, sill: 1.0, rect: 1.2 },
  windowsNorth: [{ x: 16.2, boarded: false }, { x: 21.8, boarded: true }],
  windowsEast: [{ z: -53.1 }],
  // the chimney stands free, west of the house, between the storage track's buffer stop and the south fence
  chimney: { x: 11.6, z: -55.4, plinth: 2.0, plinthH: 1.5, rBottom: 0.9, rTop: 0.55, height: 18, hoops: [4.5, 9.5, 14.5], rungsFrom: 2.5, rungStep: 0.4, sides: 12 },
  duct: { w: 0.9, h: 0.9 },                       // low brick flue from the house's west wall to the chimney plinth
  // the coal lean-to on the east side: open to the north, mono-pitch roof
  leanTo: { x0: 23.5, x1: 26.0, z0: -55.5, z1: -50.5, hHigh: 3.0, hLow: 2.2 },
  // two old boilers against the south wall (drum centres; the west one is the hiding place)
  boilers: [{ x: 16.9, z: -54.7 }, { x: 20.9, z: -54.7 }],
  // loot spots inside [x, y, z, turn]
  loot: [[16.4, 0.03, -55.85, 0.4], [21.0, 0.03, -52.0, 1.2], [22.5, 0.03, -55.6, 2.0]],
  // a guard walks round it, never in: padding of the nav boxes (m)
  navPad: 0.3,
};
