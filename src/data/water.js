// Tunable numbers for wading (src/raid/water.js, playerControls.js, placeSounds.js).
// Depths are metres of water at the feet. The depot ditch is at most ~0.4 m deep, so mostly it is ankles and knees.

// Slow-down by depth: [depth, share of normal speed]. In between it is smoothed linearly.
export const WATER = {
  slow: [[0, 1], [0.05, 0.9], [0.12, 0.8], [0.3, 0.6], [0.6, 0.45]],  // ankle-deep 0.8, knee 0.6, deeper 0.45
  runExtra: 0.75,        // running through water is much harder: on top of the above
  runStamina: 1.5,       // sprinting in water drains stamina this much faster (x depth share, 1 = knee deep)
  jump: [[0, 1], [0.12, 0.7], [0.3, 0.4], [0.6, 0.15]],               // share of a normal jump by depth: nearly none when deep
  easeIn: 7,             // how quickly the felt depth follows the real one (per second), so slowdown never jerks
  minDepth: 0.04,        // shallower than this counts as dry (no splash sound, no 'water' floor)
  bobAmount: 0.025,      // extra up-and-down sway of the eyes while wading (m, at knee depth)
  bobSlow: 0.55,         // ...at this share of the walking bob speed (a slow, heavy sway)
  noise: 1.5,            // (reference) loudness of a wading step: data/stealth.js SURFACES.water
  // Sounds
  stepVolume: [0.55, 1], // wading step volume: ankle-deep (at minDepth) ... knee-deep and more
  stepFullDepth: 0.3,    // depth where steps are at full volume
  splashIn: 0.32,        // volume of the splash when you step into water
  splashOut: 0.16,       // ...and when you step out (quieter)
  splashHysteresis: 0.02,// leaving counts only below minDepth minus this, so a shore line doesn't stutter
  // Screen tint when your eyes are under the surface (0 = none)
  tintMax: 0.7,
  tintFade: 0.25,        // metres under the surface until the tint is full
};
