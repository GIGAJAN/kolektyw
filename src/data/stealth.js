// Tunable numbers for sneaking (src/raid/stealth.js): how loud you are, how
// visible you are, and how quickly guards and soldiers notice you.

// Noise: 0 = silent, 1 = as loud as running. Guards hear you within
// GUARD_TUNING.hearRunning × noise metres (so walking ≈ half that).
export const NOISE = {
  still: 0,
  crouch: 0.12,
  walk: 0.5,
  run: 1,
  land: 0.9,          // landing from a jump...
  landFor: 0.4,       // ...is that loud for this many seconds
  panting: 0.45,      // breathing hard after a sprint is as loud as this, even standing still
  load: 0.3,          // a full bag makes every step this much louder (× the fill)
};

// Visibility (the light gem): 0 = invisible in the dark, 1 = lit up.
export const LIGHT = {
  base: 0.08,         // even in the dark there's a little
  perLamp: 0.12,      // a lamp's light at your spot (intensity / (1 + d²)) × this
  moon: 0.18,         // outdoors under a moon (a directional light) × its intensity
  flashlight: 0.35,   // your own flashlight on gives you away
  crouch: 0.6,        // crouching multiplies visibility by this
  still: 0.8,         // standing still too
  updateEvery: 0.15,  // seconds between light checks
};

// How guards and soldiers notice you.
export const SPOT = {
  rate: 2.2,          // awareness per second when fully lit in plain view (1 = noticed)
  forget: 0.35,       // awareness lost per second when they lose you
  minRange: 0.35,     // in total darkness they still see you within this share of their view distance
  markFrom: 0.08,     // the "?" over their head appears from this awareness
};
