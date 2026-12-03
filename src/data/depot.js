// Tunable numbers for the railway depot's scenery (src/raid/depot*.js).

// The sodium lamp on the goods shed's gable (src/raid/depotLamp.js).
export const LAMP_TUNING = {
  intensity: 50,            // weak: a small orange pool, not floodlighting
  range: 15,                // m the light reaches
  angle: 0.85,              // radians, half the cone
  stutterEvery: [6, 16],    // s of steady (humming) light between hiccups
  stutterFor: [0.4, 1.4],   // s of snapping on and off
  dropOutShare: 0.25,       // share of hiccups where it goes out completely instead
  offFor: [2.5, 6],         // s dark
  warmupFor: 7,             // s from a dull pink glow back to full orange
};

// Shadow costs (src/raid/depotShadows.js, src/raid/mergeStatic.js). Every light with a shadow
// draws the scene again from its own point of view; these keep that cheap.
export const SHADOW_TUNING = {
  moonMap: 2048,            // px: the moon's one-off shadow map (it covers the whole yard)
  chunk: 12,                // m: static scenery is merged per square this size, so lights skip what they can't reach
  noCastBelow: 0.45,        // m: details smaller than this (bolts, chain links, lumps) don't cast shadows
  torchMap: 512,            // px: a guard's torch
  torchEvery: 2,            // a guard's torch shadow is redrawn every N frames
  torchRange: 45,           // m: further from you than this, a torch's shadow isn't redrawn at all
  hutFireEvery: 0.3,        // s between redraws of the hut fire's shadow (6 passes each)
  hutFireRange: 24,         // m: further from the hut than this, nobody sees the fire's shadows
};
