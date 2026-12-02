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
  },

  // One entry per generated location type (see src/raid/*Location.js).
  types: {
    kolkhoz: {
      rooms: [6, 9],       // how many rooms, min and max
      entrance: 'hall',
      weights: { corridor: 3, hall: 1.2, office: 1.2, storage: 3, basement: 1, toilet: 0.8 },
      propDensity: 1,
      loopChance: 0.35,    // extra doors between neighbouring rooms, so it's not a pure tree
      maxLoops: 2,
      // Cable on the floor, [item id, weight]. Loot tables per tier come in a later change.
      cables: [
        ['extension_cord', 5], ['motor_winding', 3], ['power_cable_aluminium', 3], ['telephone_cable', 2],
        ['coax_cable', 1.5], ['power_cable_copper', 1], ['lead_sheathed_cable', 0.4],
      ],
      cablesPerRoom: [0, 2],
      propColour: { straw: 0x7a6c44 },
    },
  },
};
