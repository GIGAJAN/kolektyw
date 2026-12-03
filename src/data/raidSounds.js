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

  // Where each raid place sounds like it is: footstep surface, ambience, random events.
  places: {
    building: {
      surface: 'concrete',   // concrete dust and rubble
      windVolume: 0.22,
      windWhistle: true,     // wind through the broken windows
      events: [
        // buffer name, [min, max] seconds between plays, where it comes from, volume
        { sound: 'drip', every: [2.5, 7], at: [3.4, 2.4, 0.6], volume: 0.35, refDistance: 3 },
        { sound: 'creak', every: [18, 45], at: [-6, 2, -5], volume: 0.3, refDistance: 6 },
      ],
    },
    depot: {
      surface: 'gravel',     // railway ballast
      windVolume: 0.2,
      windWhistle: false,
      events: [
        { sound: 'horn', every: [40, 90], at: [0, 3, -150], volume: 0.5, refDistance: 30, maxDistance: 200 },
        { sound: 'railClank', every: [40, 90], at: [30, 1, -110], volume: 0.4, refDistance: 25, maxDistance: 200 },
        { sound: 'farDog', every: [25, 60], at: [-70, 1, 80], volume: 0.35, refDistance: 25, maxDistance: 200 },
      ],
    },
  },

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
    pickupVolume: 0.5,
    snipVolume: 0.5,
    grindVolume: 0.55,
    bagFullVolume: 0.6,
    clickVolume: 0.35,     // the flashlight switch (L)
    driveHomeVolume: 0.7,
  },
};
