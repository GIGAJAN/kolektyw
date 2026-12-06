// Tunable numbers for the raid sounds (recipes are in src/raid/sounds/).
// Volumes are 0..1 before the master volume; distances are metres; times are seconds.
// Quiet on purpose: the moodboard wants hush, and the guard must be heard before seen.

export const RAID_SOUNDS = {
  player: {
    walkStride: 1.5,        // metres walked between two footsteps
    runStride: 1.95,        // running strides are longer, so steps come faster
    runSpeed: 4.2,          // m/s: faster than this counts as running (walk 3.0, run 5.5)
    walkVolume: 0.2,
    runVolume: 0.5,         // running is loud: it is also the noise mechanic
    crouchVolume: 0.35,     // crouched steps (C) are this share of a normal step
    landVolume: 0.7,        // the thump of landing a jump
    pitchJitter: 0.1,       // random +-10% so steps never sound identical
    maxJump: 1.5,           // a bigger jump in one frame is a teleport (arriving), not walking
  },

  // Where each raid place sounds like it is: footstep surface, a very quiet room-tone bed,
  // sparse far-off events (src/raid/sounds/ambience.js) and, in the depot, passing trains
  // (trains.js). Late-1990s post-Soviet night. Rule: steps, guards, dogs and doors must always
  // be easy to hear over all of this, so the bed is tiny and events are rare.
  //
  // bed:    { sound, volume }  flat looped room tone, dark and low, never a wind swell.
  //                            Flat sounds feed no echo (wet: 0).
  // gusts:  { sound, every, first, volume }  now and then a gust of wind (a few seconds, flat, dry)
  // events: random one-shots from a real 3D spot, so echo and wall muffling work on them.
  //   sound         name of a recipe (ambience.js, trains.js, or raidSounds.js for old ones)
  //   every         [min, max] seconds between plays;  first: [min, max] wait before the first
  //   at            fixed spot [x, y, z] ...
  //   around        ...or [minM, maxM]: a random direction round you each time (generated buildings
  //                 have a new layout every raid, so there is no fixed spot to use)
  //   height        y for `around` (default 1.5)
  //   slide         m/s: the spot moves sideways while it plays (a car going past)
  //   rate          [min, max] pitch range;  chance: 0..1 (default 1)
  //   volume, refDistance, maxDistance as for any 3D sound
  // loops:  quiet 3D loops that are really there all the time (a wire's hum, a generator);
  //         `at` or `around` as above (around = picked once when you enter)
  places: {
    building: {   // test building: boiler room
      surface: 'concrete',   // concrete dust and rubble
      bed: { sound: 'toneIndoor', volume: 0.07 },
      events: [
        { sound: 'drip', every: [4, 9], at: [3.4, 2.4, 0.6], volume: 0.35, refDistance: 3 },   // one slow drip
        { sound: 'gustWhistle', every: [35, 80], first: [20, 40], around: [5, 11], height: 2.5, volume: 0.22, refDistance: 5 }, // a broken pane, only in a gust
        { sound: 'creak', every: [45, 110], at: [-6, 2, -5], rate: [0.55, 0.75], volume: 0.3, refDistance: 6 }, // a distant metal groan
      ],
    },
    depot: {      // railway yard at night
      surface: 'gravel',     // railway ballast
      bed: { sound: 'toneOutdoor', volume: 0.05 },
      loops: [
        // the overhead (catenary) wire over the main line: loudest right under it
        { sound: 'wireHum', at: [0, 6.5, 0], volume: 0.16, refDistance: 5, maxDistance: 70 },
      ],
      events: [
        { sound: 'horn', every: [70, 150], first: [40, 80], at: [0, 3, -150], volume: 0.4, refDistance: 30, maxDistance: 250 },
        // wagons shunted somewhere on the far yard: a bang that runs down the couplings
        { sound: 'couplingBang', every: [40, 110], first: [20, 50], at: [75, 1, -125], volume: 0.5, refDistance: 25, maxDistance: 250 },
        { sound: 'couplingBang', every: [60, 140], first: [50, 90], at: [-50, 1, 140], volume: 0.4, refDistance: 25, maxDistance: 250 },
        { sound: 'farDog', every: [45, 110], first: [25, 60], at: [-70, 1, 80], volume: 0.3, refDistance: 25, maxDistance: 250 },
      ],
      // Freight trains on the far lines, rolling past: a rumble plus rhythmic wheel clacks over
      // the rail joints. One at a time. The sound sources MOVE along the line.
      trains: {
        first: [10, 25],               // seconds before the first train
        every: [60, 140],              // quiet gap between trains
        lines: [                       // far lines parallel to the main one: x, and the z it runs between
          { x: -100, z0: -130, z1: 130 },
          { x: 135, z0: -130, z1: 130 },
        ],
        duration: [24, 38],            // seconds to roll along a line (260 m: 7 to 11 m/s = 25 to 40 km/h, a heavy freight)
        fastChance: 0.2,
        fastDuration: [15, 19],        // the odd one that is in a hurry (14 to 17 m/s, about 1.6x the slow rhythm)
        fastSpeed: 12.5,               // m/s: above this the quicker clack loop is used
        wagonLag: 55,                  // metres: the wagons' clacking is centred this far behind the loco
        fadeEnds: 0.14,                // share of the run spent fading in and out (it comes from nowhere)
        rumbleVolume: 0.5,
        clackVolume: 0.5,
        hornChance: 0.35,              // a toot from the loco part-way along
        hornVolume: 0.35,
        refDistance: 45,
        maxDistance: 400,
      },
    },
    panelBlock: { // flats: everything is heard through walls
      bed: { sound: 'toneIndoor', volume: 0.06 },
      events: [
        { sound: 'tvMurmur', every: [14, 32], first: [6, 14], around: [5, 12], volume: 0.3, refDistance: 3 },
        { sound: 'pipeKnock', every: [25, 60], first: [12, 30], around: [4, 10], height: 1.2, volume: 0.35, refDistance: 3 },
        { sound: 'liftMotor', every: [45, 100], first: [20, 45], around: [8, 16], volume: 0.3, refDistance: 4 },
        { sound: 'stairSteps', every: [35, 80], first: [25, 50], around: [6, 14], height: 3.5, volume: 0.35, refDistance: 3 },
        { sound: 'carPass', every: [50, 120], first: [30, 70], around: [28, 45], slide: 9, volume: 0.35, refDistance: 12, maxDistance: 120 },
      ],
    },
    phoneExchange: { // telephone exchange: concrete halls, racks of relays
      bed: { sound: 'toneHall', volume: 0.06 },
      events: [
        { sound: 'relayBurst', every: [9, 24], first: [4, 10], around: [5, 14], volume: 0.35, refDistance: 3 },
        { sound: 'tubeBuzz', every: [30, 70], first: [10, 25], around: [3, 9], height: 2.6, volume: 0.25, refDistance: 3 },
        { sound: 'drip', every: [7, 16], first: [5, 12], around: [3, 12], height: 1.8, volume: 0.3, refDistance: 3 },
        { sound: 'ratScuttle', every: [50, 120], first: [30, 70], around: [4, 10], height: 0.2, volume: 0.35, refDistance: 3 },
      ],
    },
    kolkhoz: {    // barn
      bed: { sound: 'toneIndoor', volume: 0.05 },
      gusts: { sound: 'gustPlanks', every: [20, 50], first: [8, 20], volume: 0.1 }, // wind through the gaps in the planks
      events: [
        { sound: 'beamCreak', every: [14, 35], first: [6, 16], around: [4, 12], height: 3.5, volume: 0.3, refDistance: 4 },
        { sound: 'crow', every: [40, 100], first: [20, 50], around: [20, 40], height: 6, volume: 0.28, refDistance: 12, maxDistance: 120 },
        { sound: 'farDog', every: [45, 110], first: [30, 70], around: [60, 90], volume: 0.25, refDistance: 25, maxDistance: 200 },
      ],
    },
    radarBase: {  // open field with a bunker and soldiers
      bed: { sound: 'toneOutdoor', volume: 0.045 },
      gusts: { sound: 'gustField', every: [14, 38], first: [6, 16], volume: 0.11 },
      loops: [
        // a diesel generator somewhere on the base, slow and far: a thump you feel more than hear
        { sound: 'dieselThump', around: [55, 80], volume: 0.3, refDistance: 15, maxDistance: 200 },
      ],
      events: [
        { sound: 'radioCrackle', every: [25, 60], first: [10, 25], around: [8, 20], height: 1.4, volume: 0.3, refDistance: 3 },
        { sound: 'cablePing', every: [18, 45], first: [8, 20], around: [10, 30], height: 9, volume: 0.28, refDistance: 6, maxDistance: 100 },
      ],
    },
    // A generated place whose type has no entry above borrows one of these.
    defaultIndoor: 'building',
    defaultOutdoor: 'radarBase',
  },

  // Generated buildings all say soundsLike: 'building', so we tell them apart by how the
  // place was tagged for the acoustics (scene.userData.acoustics, #184). First match wins.
  placeByAcoustics: [
    { place: 'kolkhoz', default: 'brick' },
    { place: 'panelBlock', default: 'plaster' },
    { place: 'radarBase', outdoor: true },
    { place: 'phoneExchange', default: 'concrete', ground: 'concrete', outdoor: false },
  ],

  guard: {
    refDistance: 4,         // metres at which his sounds are at full volume
    stepLong: 0.86,         // limp: a long gap, then a short one (bad knee)
    stepShort: 0.5,
    stepVolume: 0.55,
    dragVolume: 0.5,        // the dragged foot
    keysVolume: 0.5,
    keysChaseBoost: 1.5,
    murmurVolume: 0.5,
    quietMurmurVolume: 0.25,// self-talk with no subtitle
    quietMurmurEvery: [5, 10],
    shoutVolume: 0.95,
    drinkVolume: 0.5,
    wheezeVolume: 0.6,
    wheezeEveryChase: 0.95,
    wheezeEveryGiveUp: 1.6,
    snoreVolume: 0.55,
    secondsPerLetter: 0.075,// how long a murmur lasts for a line of this many letters
  },

  dog: {
    refDistance: 3,
    pantVolume: 0.3,
    pantLooseVolume: 0.5,
    whineVolume: 0.45,
    whineEvery: [4, 7],
    barkVolume: 0.9,
    barkEvery: 0.8,         // while it runs at you
    alertBarkChance: 0.6,   // chance of one bark when the guard starts to suspect something
    crunchVolume: 0.6,
    crunchCount: 4,
    crunchEvery: 0.55,
  },

  // The guards' hut (src/raid/sounds/hutSounds.js). Small and muffled: heard from a few
  // metres outside, so you know someone is in there before you look.
  hut: {
    refDistance: 2.5,
    radioVolume: 0.35,      // a far station: a wobbly accordion tune under static
    stoveVolume: 0.3,       // the koza crackling
    tvVolume: 0.25,         // the TV's muffled talk, only while they're drinking
    clinkVolume: 0.4,       // glasses at a toast
    clinkEvery: [9, 16],
  },

  ui: {
    pickupVolume: 0.65,     // a light piece: a rustle and a small tink (was 0.5: players found it too quiet)
    pickupVolumeHeavy: 0.95, // a heavy piece (10 kg and up): the same sound, louder, a proper clank
    snipVolume: 0.5,
    grindVolume: 0.55,
    tearVolume: 0.8,       // a cable torn off a wall (hold F): loud, like the grinder
    pullVolume: 0.3,       // the quiet creak of the wire while you are still pulling
    bagFullVolume: 0.6,
    clickVolume: 0.35,     // the flashlight switch (L)
    driveHomeVolume: 0.7,
  },
};
