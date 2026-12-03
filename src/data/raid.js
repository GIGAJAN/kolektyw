// Tunable numbers for how long a raid can last.
export const RAID = {
  seconds: 240,          // real seconds from arriving until night falls and you have to go
  clockStart: 20 * 60,   // the watch shows 20:00 when you arrive (minutes after midnight)
  clockEnd: 23 * 60,     // ...and 23:00 when time's up
  flashlight: 45,        // brightness of a full flashlight
  dimsBelow: 0.35,       // battery share where the flashlight starts to fade
  flickersBelow: 0.12,   // ...and where it starts to flicker
  // L switches the flashlight off: the battery stops draining, but you see less.
  // In the dark you are harder to spot: guards and soldiers see you only this share as far.
  darkSightScale: 0.6,
  failDropShare: 0.5,    // share of the bag's items lost when a raid fails (caught / night falls), rounded
  noteSeconds: 3.5,      // how long the "what happened" note stays up after you get home

  // Live wires (src/raid/hazards/live.js): some cable pickups still carry current.
  live: {
    chanceByTier: { 1: 0.08, 2: 0.16, 3: 0.3, 4: 0.3 }, // chance that a cable is live, per location tier
    buzzVolume: 0.35,        // the faint hum at a live cable
    buzzRefDistance: 1.2,    // metres at which the hum is at full volume (so you must be close to hear it)
    buzzMaxDistance: 9,
    sparkEvery: [2, 6],      // seconds between sparks at one live cable
    sparkSeconds: 0.14,      // how long a spark flickers
    sparkVolume: 0.45,
    zapVolume: 0.9,
    fuseRange: 2.4,          // how close you must be to use the fuse box
    breakerVolume: 0.9,      // the loud clunk of the main breaker
    breakerNoise: 1,         // size of the 'raid:noise' event (1 = as loud as it gets), for anyone who listens
  },
};
