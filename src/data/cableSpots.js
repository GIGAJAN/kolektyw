// Where cables hang and how long they take to tear off (src/raid/cableSpots.js, cableRuns.js, pickup.js).
// A cable no longer lies as a coil in the middle of the floor: it runs along a wall, down a facade, out of a
// groove in the plaster, over rubble, through a trench or out of a machine ("spot kinds"). Pulling one off
// takes a moment (hold F) and is LOUD: the noise numbers are TEAR_NOISE in src/data/stealth.js.
// The loot tables per kind are LOOT.kinds in src/data/loot.js.
export const CABLE_SPOTS = {
  // Seconds you hold F to tear a cable off. `loose` (a coil lying about) is picked up at once, as before.
  tearSeconds: { wall: 1.6, inWall: 2.2, rubble: 1.2, facade: 2.0, overhead: 2.4, trench: 2.5, machine: 1.8 },
  // Heavier cable takes longer: seconds added per kg of the piece (a 2 kg telephone bundle +0.2 s, a 15 kg lead cable +1.5 s).
  perKg: 0.1,
  // Length of the run on the surface (m) when a spot doesn't say; the piece in the bag weighs the same whatever it is.
  runLength: { extension_cord: 1.7, telephone_cable: 2.0, power_cable_copper: 1.7, power_cable_aluminium: 1.7, coax_cable: 1.9, lead_sheathed_cable: 1.5, catenary_wire: 2.2 },
  clipEvery: 0.55,       // m between the little brackets that hold a run on a wall
  heights: {             // height of a run above the floor under it (m): random in the range
    wall: [0.8, 1.9], inWall: [0.35, 1.1], machine: [0.55, 1.0],
    facade: [0.9, 2.7],  // bottom of the vertical run on an outside wall
    overhead: [0.9, 2.4],
  },
  wallGap: 0.02,         // a run sits this far off the surface (plus its own thickness)
  // Generated buildings: how far from a doorway / a window / furniture a wall run starts, and tries per piece.
  doorMargin: 0.5, tries: 40,
  // Hand-placed places (depot, test building): how far a spot may be snapped to the nearest wall (m).
  snapRadius: 3,
};
