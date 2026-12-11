// Tunable numbers for the row of tin garages (blaszaki), see src/raid/garages.js (#364).
// All colours come from the moodboard palette.
export const GARAGES = {
  count: 9,
  width: 3, wideWidth: 3.6, depth: 5.5,        // metres
  heightMin: 2.2, heightMax: 2.4,              // each one a bit different: built one by one over years
  setback: 0.5,                                // one garage stands this far back from the line
  leanDeg: 2,                                  // one leans slightly (visual only)
  roofDrop: 0.12,                              // the roof slopes to the back by this much
  wall: 0.05,
  floorY: 0.1,                                 // base sits slightly above the ground
  // chances of the door states, rolled per garage from the seed
  doorChances: { locked: 0.64, ajar: 0.2, torn: 0.16 },
  tarChance: 0.35,                             // roof patched with tar paper
  tyreRoofs: 2,                                // roofs held down by old tyres
  slabChance: 0.5, sleeperChance: 0.3,         // base under a garage (else bare earth lip)
  doorNumbers: ['17', '23a', '4', '9', '31', '12b', '66', '5a', '28', '40', '8', '15'],
  colors: {
    green: '#3f5a4a', teal: '#5e7470', grey: '#85837b',   // faded paints
    rust: '#5a3a26', steel: '#2b2d27', paper: '#e8dfc8', tar: '#2a2926', tyre: '#171514',
    slab: '#8f8d84', sleeper: '#332c24', puddle: '#262b22', mud: '#2b2520',
    roof: '#5f5d56', wood: '#5a4632', weed: '#3d4232', weed2: '#4a4f3f', dark: '#14160f',
    bulb: 0xffb86a,
  },
  // door colour is the wall colour, except one "painted with leftovers"
  leftoverDoor: '#5e7470',
  lamp: { height: 4.2, pool: 4.2, poolOpacity: 0.16, flicker: 0.12 },
};
