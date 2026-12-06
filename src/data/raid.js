// Tunable numbers for how long a raid can last. Time itself is the world clock (src/world/clock.js).
export const RAID = {
  seconds: 240,          // real seconds a flashlight battery lasts while it is on
  maxHours: 3,           // game hours a raid may last from arrival, then you are too tired (failRaid 'late')
  warnMinutes: 30,       // game minutes before the limit (or before dawn) that the watch warns you
  nightEdge: 0.7,        // how dark the edges of the view get at full night (0 by day, from daylight())
  // Places you can only raid at night: you must leave before sunrise minus leaveBeforeSunrise.
  nightOnly: {
    depot: { from: 21 * 60, to: 4 * 60, leaveBeforeSunrise: 20 }, // window 21:00-04:00 (minutes after midnight)
  },
  // Fixed raid length in REAL minutes of play, counted from arrival. Replaces the dawn deadline
  // and maxHours for these places: you still arrive at night, but may stay on into the morning.
  realMinutes: { depot: 15 },
  flashlight: 24,        // brightness of a full flashlight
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

// Travel: how far each location is (km) and how long loading the car takes.
// Time = km / vehicle speed (src/data/vehicles.js speedKmh) + loadingMinutes, each way.
export const TRAVEL = {
  loadingMinutes: 10,
  defaultKm: 10,
  km: { building: 3, kolkhoz: 8, panelBlock: 5, phoneExchange: 14, depot: 22, radarBase: 40 },
};
