// The new depot (#311, docs/DEPOT_REBUILD.md, blueprint v9): the numbers of the layout, in metres.
// x grows east, z grows north; the main line runs east-west along z = 0.
// Track centre lines are worked out from these in src/raid/depot2/trackLayout.js.

export const MAP = { minX: -100, maxX: 100, minZ: -40, maxZ: 156, trackOverrun: 12 }; // tracks run 12 m past the edge, into the fog

export const TRACKS = {
  gauge: 1.52,
  mainZ: 0,
  loopZ: 4.8,          // 4.8 m between station tracks
  goodsZ: 9.6,
  // Station S-curves (loop and goods connections). The blueprint's turnouts fit in ~36 m,
  // which means curves of about R 70: a game compromise like the works curve.
  stationR: 70,
  z1X: -80,            // Z1: main line -> loop (toe)
  z2X: 70,             // Z2: loop -> main line (toe, facing west)
  z3X: -40,            // Z3: loop -> goods track (toe on the loop); it joins the goods track 36 m east
  goodsWestX: -27,     // the goods track's west end: the works curve starts here
  worksR: 60,          // works curve, heading west then north (real sidings: 100 m or more)
  worksX: -87,         // the works line's straight, after the curve
  // Z4 splits the works line into the hall's two tracks. Moved from the blueprint's z 76 to the
  // curve's end (z 69.6): with R 40 branches the tracks are 7 m apart by z 93, ~11 m before the gate.
  z4Z: 69.6,
  hallSplitR: 40,
  hallTrackX: [-90.5, -83.5],  // 7 m apart (work platforms between)
  hallTrackEndZ: 152,          // buffer stops inside the hall, near its back wall
  // Rolling-stock graveyard: old dead-end tracks, not joined to anything, running off the east edge.
  graveyard: [{ z: 98, fromX: 38 }, { z: 108, fromX: 45 }, { z: 122, fromX: 50 }],
};
// The rolling-stock graveyard's layout (#313). Wagons: kind (oldBox, oldBoxRed, open, flat, tank, bare), centre x and track z;
// ry turns a wagon (a derailed one lies across the aisle), roll tilts it sideways, y sinks it, ground: a collider from the floor up (no crawling under).
export const GRAVEYARD = {
  wagons: [
    // old1 (z 98): gaps of 1 to 7 m between wagons
    { kind: 'oldBox', x: 44, z: 98 }, { kind: 'open', x: 55.5, z: 98 }, { kind: 'flat', x: 67, z: 98, ry: Math.PI },
    { kind: 'tank', x: 82, z: 98 }, { kind: 'bare', x: 93.5, z: 98, y: -0.55, ground: true },
    // old2 (z 108)
    { kind: 'oldBoxRed', x: 52, z: 108, roll: 0.035 }, { kind: 'oldBox', x: 63.4, z: 108, ry: Math.PI },
    { kind: 'tank', x: 79, z: 108, ry: Math.PI }, { kind: 'open', x: 90.5, z: 108, ry: Math.PI },
    // a derailed wagon lying across the aisle between old1 and old2
    { kind: 'oldBoxRed', x: 73, z: 103, ry: 0.35, roll: 0.09, y: -0.2, ground: true },
    // old3 (z 122): the locomotive stands at x 62..80 (locoSkeleton.js)
    { kind: 'oldBox', x: 55, z: 122 }, { kind: 'open', x: 89, z: 122, ry: Math.PI },
  ],
  loco: { x0: 62, x1: 80, z: 122 },
  wheelStacks: [[50, 103.5, 0], [59, 113.5, 1], [86, 114, 0], [96.5, 102.8, 1], [70, 128, 0], [84.5, 127.5, 1], [47, 128.5, 0]],  // x, z, turned 90 degrees
  sleeperStacks: [[46, 114, 0], [76.5, 114.5, 1], [94, 112.5, 0], [60, 117.5, 1], [95, 128, 1], [56, 92, 0], [72, 92.5, 0]],
  bushes: 46, weeds: 200,
};


// What stands on the tracks. Wagons are 10 m long (depotWagons.js); 11 m between centres with buffers.
// The goods train stands on the loop's straight, clear of the Z3 curve (fouling point ~x -16) and of Z2's curve (x 33.7).
export const STANDING = {
  goodsTrain: { track: 'loop', centresX: [-6, 5, 16, 27] },
  coalWagons: { track: 'goods', centresX: [84, 95] },
};

// Clearances (section 2 of the plan).
export const CLEAR = { trackToWall: 3.1, trackToDock: 1.9, straightBeforeHall: 10 };

// ---- Stage 1a: where everything stands (metres) and the performance knobs ----
// Boxes are { x0, x1, z0, z1 }; heights are in the files that build them.
export const FOG = { color: 0x191c18, sky: 0x232a2c, near: 6, far: 50, camFar: 70 }; // as in the old depot, a touch farther
export const PERF = {
  chunk: 12,           // mergeStatic cell (m)
  noCastBelow: 0.45,   // small details cast no shadow
  zoneRange: 75,       // a zone further than this from you (to its nearest edge) is switched off
  moonSquare: 30,      // half-size of the moon shadow square round you (60 x 60 m)
  moonRecentre: 8,     // m you walk before the shadow square follows
  moonMap: 2048,
  instanceCell: 40,    // sleepers / rails / ballast are cut into squares this big
};
export const PLACES = {
  platform: { x0: -35, x1: 17.5, z0: -5, z1: -1.65, h: 0.76 },
  station: { x0: -12.25, x1: 12.25, z0: -13, z1: -5, h: 4.2 },
  wing: { x0: -4.5, x1: 4.5, z0: -18, z1: -13, h: 3.4 },
  stationRoad: { x0: -25, x1: 25, z0: -40, z1: -18, w: 5, gap: 4, pavement: 12 },   // asphalt horseshoe: bend gap m south of the wing (z1) with a pavement between, legs off the south edge
  bicycle: { x: -13, z: -19 },
  bridge: { x: -27, width: 1.8, deck: 7.2, zFrom: -4.4, zTo: 30, rise: 0.32, run: 0.28 },
  signalBox: { x0: -90, x1: -84, z0: -14, z1: -8, h: 3.2 },
  // Stage 2a (#306): numbers of the station zone's models. Floors sit 0.38 m up: a step from the ground and from the platform (0.76) are both under the 0.4 step height.
  stationFit: { insideRange: 25, floor: 0.38, wall: 0.3, part: 0.25, ceil: 3.6, door: 2.4, ridge: 1.4, canopyH: 3.3 },
  signalFit: { insideRange: 25, wall: 0.4, ceil: 3.0, slab: 0.2, roof: 5.6, stairSteps: 11, stairRun: 0.342, stairGap: 0.3 },
  ditch: { z: -6, half: 1.2, depth: 0.6, xs: [[-100, -45], [45, 100]] },
  culvert: { x: -66, half: 0.8, z0: -4.4, z1: 8, pitZ: 11, depth: 0.6 },
  waterTower: { x: -50, z: -17 },
  guardHut: { x: 36, z: -10 },
  // works
  worksFence: { x0: -98, x1: -38, z0: 20, z1: 154 },
  hall: { nave: { x0: -95, x1: -79, z0: 104, z1: 154, h: 9, ridge: 12 }, saw: { x0: -79, x1: -57, z0: 106, z1: 152, h: 6.5 },
          annex: { x0: -57, x1: -52, z0: 106, z1: 152, h: 4 },
          // Stage 2b: inspection pits between the rails of both hall tracks (a hole in the ground, a ramp at the south end),
          // z of the wing's and the annex's room walls, the foreman's mezzanine, and how near you must be (m, to the hall)
          // for the interior to be drawn at all.
          pit: { half: 0.66, depth: 1.5, z0: 113, z1: 143, ramp: 3.5 }, interiorRange: 25, interiorChunk: 24,
          wingWallsZ: [116, 128, 141], annexWallsZ: [118, 130],
          mezz: { x0: -82.4, x1: -79.4, z0: 106.5, z1: 118, y: 3.0 } },
  office: { x: -70, z: 82, w: 14, d: 10, h: 6.5 },
  parking: { x: -48, z: 85 },
  shelter: { x: -75, z: 60, w: 10, d: 12 },
  storageYard: { x: -55, z: 45 },
  containers: [[-50, 24], [-46, 24], [-42, 24]],
  substation: { x: -55, z: 63 },
  oilShed: { x: -95.5, z: 80 },
  // warehouse yard
  yardFence: { x0: 22, x1: 80, z0: 15, z1: 80 },
  warehouse: { x0: 23, x1: 59, z0: 14.5, z1: 24.5, h: 6.5 },
  boiler: { x: 55, z: 70, w: 9, d: 7, h: 5 },
  coalHeap: { x: 40, z: 70 },
  // graveyard + roads
  garages: { x0: 5, x1: 11, z0: 95, z1: 110, h: 2.8 },
  carSpot: { x: 12, z: 135 },
  carRoad: [[0, 32], [0, 85], [-5, 100], [-5, 115], [0, 130], [0, 160]],
  roads: [ // flat slab roads, width in m
    { pts: [[-40, 32], [22, 32]], w: 5 },
    { pts: [[-45, 32], [-45, 100]], w: 5 },
  ],
};
export const BUILD_COLORS = {
  grass: 0x3d4232, dirt: 0x5b5443, gravel: 0x5f5d56, ballast: 0x3a3d36, concrete: 0x8f8d84, fence: 0x7a7870,
  brick: 0x94543c, hutGrey: 0x85837b, rust: 0x5a3a26, wagon: 0x6e3b2c, steel: 0x2b2d27, tar: 0x2a2926,
  wood: 0x4a3f2e, sleeper: 0x332c24, water: 0x262b22, mud: 0x2b2520, coal: 0x14160f, rail: 0x6a675e,
  trunk: 0x332c24, leaf: 0x3d4232, leaf2: 0x4a4f3f, plinth: 0x6a675e, darkConcrete: 0x5f5d56, asphalt: 0x3e3e3a,
  // Stage 2b (the repair works): darker brick, dirty window glass, the shunter's faded green, copper windings, faded yellow plates, forge embers, paper.
  brickDark: 0x743c2b, glass: 0x3a4448, green: 0x3f5a4a, copper: 0xc87533, yellow: 0xb39a4a, ember: 0xff8a3c, paper: 0xe8dfc8,
};
