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
