// What lies around in each kind of place. Weights are relative (bigger = more
// common); counts are how many pieces a room holds before the room's multiplier.
// Item ids come from items.js; ids that don't exist (yet) are skipped, so a
// table can already list items another person is still adding.
export const LOOT = {
  // Per location type: cable table, pieces per room, and a chance of a small valuable per room.
  types: {
    kolkhoz: {
      tier: 1,
      perRoom: [0, 2],
      valuableChance: 0.12,
      cables: [
        ['extension_cord', 5], ['motor_winding', 3], ['power_cable_aluminium', 3], ['telephone_cable', 2],
        ['coax_cable', 1.5], ['power_cable_copper', 1], ['lead_sheathed_cable', 0.4],
      ],
    },
    // Panel block: wiring torn out of walls, extension cords, old appliances' cables.
    panelBlock: {
      tier: 1,
      perRoom: [0, 2],
      valuableChance: 0.15,       // a flat is where the watches and spoons are
      cables: [
        ['extension_cord', 5], ['telephone_cable', 3], ['power_cable_aluminium', 3], ['coax_cable', 3],
        ['power_cable_copper', 1.2], ['motor_winding', 1.5], ['lead_sheathed_cable', 0.2],
        // Old appliances (electronics, see src/raid/electronicsModels.js).
        ['old_tv', 2], ['old_radio', 2], ['old_fridge', 1], ['circuit_board', 1],
      ],
    },
    // Telephone exchange: masses of thin cable, plus relays with silver contacts and spare boards.
    phoneExchange: {
      tier: 2,
      perRoom: [1, 2],
      valuableChance: 0.1,
      cables: [
        ['telephone_cable', 8], ['coax_cable', 2], ['power_cable_copper', 1.5], ['extension_cord', 1],
        ['lead_sheathed_cable', 1.2], ['relay_silver', 1.2], ['circuit_board', 0.8],
      ],
    },
    // Used by the story places (test building) and for later, richer generated types.
    // Radar base: the richest place. Soviet electronics with gold and palladium (the space
    // elevator's late stages need them: see docs/BALANCE.md), plus thick cable for the grinder.
    radarBase: {
      tier: 4,
      perRoom: [1, 3],
      valuableChance: 0.1,
      cables: [
        ['military_board', 3.5], ['circuit_board', 3], ['relay_silver', 3], ['power_cable_copper', 2.5],
        ['coax_cable', 2], ['lead_sheathed_cable', 1.5], ['catenary_wire', 1],
      ],
    },
    tier2: {
      tier: 2,
      perRoom: [1, 3],
      valuableChance: 0.18,
      cables: [
        ['telephone_cable', 4], ['power_cable_copper', 3], ['coax_cable', 2], ['motor_winding', 2],
        ['extension_cord', 2], ['power_cable_aluminium', 1.5], ['lead_sheathed_cable', 1],
      ],
    },
    tier3: {
      tier: 3,
      perRoom: [1, 3],
      valuableChance: 0.22,
      cables: [
        ['catenary_wire', 3], ['power_cable_copper', 4], ['lead_sheathed_cable', 2.5], ['motor_winding', 3],
        ['telephone_cable', 2], ['coax_cable', 1],
      ],
    },
  },

  // Per kind of cable spot (src/data/cableSpots.js, src/raid/cableSpots.js): what hangs there. The place's own
  // table above still counts: a piece's chance = its weight here x its weight in the place's table (x0.3 if the
  // place doesn't list it), so a telephone exchange still gives telephone cable on walls and a radar base the thick stuff.
  // `loose` has no table of its own: it uses the place's table as it is.
  kinds: {
    wall: [['extension_cord', 4], ['power_cable_aluminium', 3], ['telephone_cable', 3], ['power_cable_copper', 1.5], ['coax_cable', 1.5]],
    inWall: [['power_cable_aluminium', 4], ['power_cable_copper', 2], ['telephone_cable', 2]],
    rubble: [['power_cable_aluminium', 2], ['telephone_cable', 2], ['extension_cord', 1], ['lead_sheathed_cable', 0.6]],
    facade: [['coax_cable', 4], ['telephone_cable', 4], ['power_cable_aluminium', 1]],
    overhead: [['power_cable_aluminium', 4], ['catenary_wire', 1.5], ['power_cable_copper', 1]],
    trench: [['lead_sheathed_cable', 4], ['telephone_cable', 2], ['power_cable_copper', 2], ['catenary_wire', 1]],
    machine: [['motor_winding', 5], ['power_cable_copper', 2], ['extension_cord', 1.5]],
  },
  placeFallback: 0.3,   // see above
  // Generated buildings: where a piece of cable goes. Weights; machine only if the room has one, facade only if
  // it has an outside wall.
  spotKinds: { wall: 5, inWall: 2.5, machine: 3, facade: 1.5, rubble: 0.8, loose: 0.4 },

  // Places with a fixed list of possible spots (src/raid/spotLoot.js): every raid a random
  // number of the spots get a piece rolled from the table. Valuable cable is rarer than cheap.
  depot: {
    count: [5, 8],                  // of ~18 spots on the yard
    walls: [5, 6],                  // of 16 spots on the buildings' walls (WALL_LOOT in depot.js): with the yard's own wall spots about 20-30 kg a raid
    cables: [
      ['extension_cord', 4], ['telephone_cable', 4], ['power_cable_aluminium', 3], ['motor_winding', 1.5],
      ['coax_cable', 1.5], ['power_cable_copper', 2], ['catenary_wire', 1.4], ['lead_sheathed_cable', 0.8],
    ],
    ledge: [['power_cable_copper', 3], ['catenary_wire', 3], ['lead_sheathed_cable', 2], ['coax_cable', 1]], // hard to reach: a good roll
    hutChance: 0.75,                // the guards' confiscated coil, by the TV
    hut: [['telephone_cable', 4], ['extension_cord', 3], ['power_cable_aluminium', 1.5], ['power_cable_copper', 1]],
  },
  testBuilding: {
    count: [4, 6],                  // of 8 spots in the boiler house and the side rooms
    cables: [
      ['extension_cord', 5], ['telephone_cable', 4], ['power_cable_aluminium', 3], ['coax_cable', 2.5],
      ['motor_winding', 2], ['power_cable_copper', 1.5], ['lead_sheathed_cable', 0.7],
    ],
  },

  // Small valuables for the pawnshop, rare. [item id, weight]
  valuables: [['wristwatch', 3], ['medal', 3], ['old_coins', 2], ['silver_spoons', 1.5]],

  // How rich each room template is, times the number of pieces.
  roomMultiplier: {
    hall: 0.6, corridor: 0.5, office: 1, storage: 1.8, basement: 1.4, toilet: 0.4,
    // panel block
    stairwell: 0.3, landing: 0.4, kitchen: 0.9, flat: 1.3, bathroom: 0.5,
    // telephone exchange
    lobby: 0.4, relayHall: 1, cableway: 2, vault: 1.6,
    // radar base
    bunkerHall: 0.4, bunkerCorridor: 0.4, controlRoom: 1.2, rackRoom: 1.8, hotRoom: 2.8,
  },
};
