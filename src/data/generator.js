// Tunable numbers for the random building generator (src/raid/generator/).
// Metres unless said otherwise. Change these to make buildings bigger, emptier, messier.
export const GENERATOR = {
  cell: 4,              // the building is laid out on a grid of 4 x 4 m cells
  grid: { cols: 6, rows: 5 }, // biggest possible footprint, in cells
  wallHeight: 3,
  wallThickness: 0.2,
  doorWidth: 1.5,
  doorHeight: 2.2,
  doorClear: 1.6,       // props and loot keep this far away from every doorway
  yardMargin: 6,        // free ground around the building, inside the fence
  yardDepth: 14,        // how far the yard reaches out in front of the entrance
  lights: 5,            // dim ceiling lamps (always the same number, so the shaders stay the same)
  lightIntensity: 4.5,

  // The room pieces. sizes are [cells wide, cells deep]; rotate = may be turned 90 degrees.
  // props: [prop id, weight]; propsPerCell: how messy it is; hub: other rooms like to attach to it.
  templates: {
    hall: {
      sizes: [[2, 2], [3, 2], [2, 1]], rotate: true, hub: true, propsPerCell: 0.5, max: 2,
      floor: 0x5f5d56, wall: 0x8f8d84, lit: 0.8,
      props: [['crate', 3], ['barrel', 2], ['rubble', 3], ['bench', 1], ['hay', 2]],
    },
    corridor: {
      sizes: [[1, 3], [1, 4], [1, 2]], rotate: true, hub: true, propsPerCell: 0.35, max: 3,
      floor: 0x5f5d56, wall: 0x8a9174, lit: 0.6,
      props: [['rubble', 4], ['barrel', 1], ['pipes', 3], ['crate', 1]],
    },
    office: {
      sizes: [[1, 1], [2, 1]], rotate: true, propsPerCell: 1.2, max: 3,
      floor: 0x5a4632, wall: 0x8a9174, lit: 0.9,
      props: [['desk', 3], ['cabinet', 2], ['shelf', 1], ['rubble', 1]],
    },
    storage: {
      sizes: [[1, 1], [2, 1], [2, 2]], rotate: true, propsPerCell: 1.6, max: 3,
      floor: 0x5f5d56, wall: 0x8a4a35, lit: 0.5,
      props: [['shelf', 4], ['crate', 4], ['barrel', 2], ['hay', 2]],
    },
    basement: {
      sizes: [[2, 1], [1, 2]], rotate: false, propsPerCell: 0.9, max: 1,
      floor: 0x2b2d27, wall: 0x8f8d84, lit: 0.4, requires: 'stairs',
      props: [['rubble', 4], ['barrel', 2], ['pipes', 2], ['crate', 1]],
    },
    toilet: {
      sizes: [[1, 1]], rotate: false, propsPerCell: 1, max: 1,
      floor: 0x5f5d56, wall: 0x8f8d84, lit: 0.5, requires: 'stalls',
      props: [['rubble', 2]],
    },
    // ---- Panel block (khrushchyovka): src/raid/panelBlockLocation.js ----
    stairwell: {
      sizes: [[1, 2], [1, 3]], rotate: true, hub: true, propsPerCell: 0.7, max: 1,
      floor: 0x5f5d56, wall: 0x8a9174, lit: 0.9, requires: 'stairs',
      props: [['residentDoor', 4], ['wiring', 2], ['pipes', 1], ['rubble', 1]],
    },
    landing: {
      sizes: [[1, 2], [1, 3]], rotate: true, hub: true, propsPerCell: 0.6, max: 2,
      floor: 0x5f5d56, wall: 0x8a9174, lit: 0.7,
      props: [['residentDoor', 4], ['wiring', 3], ['pipes', 1]],
    },
    kitchen: {
      sizes: [[1, 1]], rotate: false, propsPerCell: 1.6, max: 3,
      floor: 0x5a4632, wall: 0x7f8a82, lit: 0.8,
      props: [['fridge', 4], ['desk', 2], ['cabinet', 2], ['wiring', 3]],
    },
    flat: {
      sizes: [[1, 1], [2, 1]], rotate: true, propsPerCell: 1.5, max: 4,
      floor: 0x5a4632, wall: 0x8f8d84, lit: 0.8,
      props: [['tv', 4], ['radio', 3], ['wardrobe', 3], ['wiring', 3], ['crate', 1]],
    },
    bathroom: {
      sizes: [[1, 1]], rotate: false, propsPerCell: 1.2, max: 2,
      floor: 0x7f8a82, wall: 0x7f8a82, lit: 0.5,
      props: [['bathtub', 3], ['pipes', 3], ['wiring', 2]],
    },

    // ---- Telephone exchange: src/raid/phoneExchangeLocation.js ----
    // rot: how many rotten floor patches (a fall = failRaid('floor'), see hazards/rotFloor.js)
    lobby: {
      sizes: [[2, 2], [3, 2]], rotate: true, hub: true, propsPerCell: 0.4, max: 1,
      floor: 0x3a3d36, wall: 0x8f8d84, lit: 0.6,
      props: [['desk', 3], ['cabinet', 2], ['rubble', 2], ['bench', 1]],
    },
    relayHall: {
      sizes: [[3, 2], [4, 2], [3, 3]], rotate: true, hub: true, propsPerCell: 0.3, max: 2,
      floor: 0x3a3d36, wall: 0x8a9174, lit: 0.45, rackRows: true, rot: [0, 2],
      props: [['cabinet', 2], ['rubble', 3], ['drum', 2], ['cableTray', 2]],
    },
    cableway: {
      sizes: [[1, 3], [1, 4], [1, 2]], rotate: true, hub: true, propsPerCell: 0.9, max: 2,
      floor: 0x3a3d36, wall: 0x8f8d84, lit: 0.35, rot: [0, 1],
      props: [['cableTray', 5], ['drum', 3], ['pipes', 1], ['rubble', 1]],
    },
    vault: {
      sizes: [[2, 1], [1, 2], [2, 2]], rotate: false, propsPerCell: 0.8, max: 1,
      floor: 0x2b2d27, wall: 0x8f8d84, lit: 0.1, requires: 'stairs', rot: [2, 4],
      props: [['rubble', 4], ['drum', 3], ['cableTray', 2], ['barrel', 2]],
    },
  },

  // One entry per generated location type (see src/raid/*Location.js).
  types: {
    kolkhoz: {
      type: 'kolkhoz',     // key into FACADE in src/data/decor.js
      fogColor: 0x2f322d, sky: 0x3a3f43, fog: [6, 32], // lighter night sky, fog that lets depth show
      rooms: [6, 9],       // how many rooms, min and max
      entrance: 'hall',
      weights: { corridor: 3, hall: 1.2, office: 1.2, storage: 3, basement: 1, toilet: 0.8 },
      propDensity: 1,
      loopChance: 0.35,    // extra doors between neighbouring rooms, so it's not a pure tree
      maxLoops: 2,
      loot: 'kolkhoz',     // which table in src/data/loot.js
      propColour: { straw: 0x7a6c44 },
    },
    panelBlock: {
      type: 'panelBlock',  // key into FACADE in src/data/decor.js
      fogColor: 0x2f322d, sky: 0x3a3f43, fog: [6, 32],
      rooms: [8, 11],
      entrance: 'stairwell',
      weights: { landing: 2, kitchen: 3, flat: 4, bathroom: 2, basement: 0.7 },
      propDensity: 1,
      loopChance: 0.2,
      maxLoops: 1,
      loot: 'panelBlock',
      propColour: {},
      hazards: { residents: true },
    },
    phoneExchange: {
      type: 'phoneExchange', // key into FACADE in src/data/decor.js
      rooms: [8, 11],
      entrance: 'lobby',
      weights: { relayHall: 3, cableway: 3, office: 1.5, vault: 1.2 },
      propDensity: 1,
      loopChance: 0.3,
      maxLoops: 2,
      loot: 'phoneExchange',
      propColour: {},
      lightScale: 0.5,                 // lamps are dimmer than elsewhere: darkness is the danger
      ambient: 0.18,                   // hemisphere light (the building's own "daylight")
      fog: [4, 20],                    // fog starts closer and eats the far end
      hazards: { rotFloor: true },
    },
  },
};
