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

// What stands on the tracks. Wagons are 10 m long (depotWagons.js); 11 m between centres with buffers.
// The goods train stands on the loop's straight, clear of the Z3 curve (fouling point ~x -16) and of Z2's curve (x 33.7).
export const STANDING = {
  goodsTrain: { track: 'loop', centresX: [-6, 5, 16, 27] },
  coalWagons: { track: 'goods', centresX: [84, 95] },
};

// Clearances (section 2 of the plan).
export const CLEAR = { trackToWall: 3.1, trackToDock: 1.9, straightBeforeHall: 10 };
