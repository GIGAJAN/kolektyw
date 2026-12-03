// Tunable numbers for sneaking (src/raid/stealth.js): how loud you are, how
// visible you are, and how quickly guards and soldiers notice you.

// Noise: 0 = silent, 1 = as loud as running. Guards hear you within
// GUARD_TUNING.hearRunning × noise metres (so walking ≈ half that).
export const NOISE = {
  still: 0,
  crouch: 0.12,
  prone: 0.05,        // crawling (V)
  ladder: 0.3,        // steel rungs clank a little
  vault: 0.55,        // climbing through a window / over a fence: scraping and a thump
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
  prone: 0.35,        // lying down (V)
  covered: 0.5,       // under something (a wagon, a table): in its shadow
  hiding: 0.05,       // inside a wardrobe, a locker or a wagon (#152)
  skyline: 1.6,       // up on a roof outdoors your outline shows against the sky
  still: 0.8,         // standing still too
  updateEvery: 0.15,  // seconds between light checks
};

// How guards and soldiers notice you.
export const SPOT = {
  rate: 2.2,          // awareness per second when fully lit in plain view (1 = noticed)
  forget: 0.35,       // awareness lost per second when they lose you
  minRange: 0.35,     // in total darkness they still see you within this share of their view distance
  hiddenCut: 0.75,    // lying under a wagon cuts that close-up range by up to this share (stealth.js currentHidden)
  markFrom: 0.08,     // the "?" over their head appears from this awareness
};

// Doors (#151): how fast they swing (radians per second). Crouching you open them slowly and quietly.
export const DOORS = {
  speed: 3,
  slowSpeed: 0.9,
  closedChance: 0.6,  // share of doorways in a generated building that start with the door shut
  noticeRange: 14,    // a soldier notices a door changed (shut -> open) from this far, if he can see it
};

// Floors (#145): how loud a step is on each (× the step's noise) and its footstep sound.
// Places and generator rooms say which floor they have; patches of glass and puddles override it.
export const SURFACES = {
  concrete: { noise: 1, sound: 'stepConcrete' },
  gravel: { noise: 1.25, sound: 'stepGravel' },
  metal: { noise: 1.4, sound: 'stepMetal' },     // grates and cable trays: they clank
  glass: { noise: 1.7, sound: 'stepGlass' },     // broken glass: the loudest
  puddle: { noise: 1.3, sound: 'stepPuddle' },
  wood: { noise: 1.15, sound: 'stepWood' },      // old floorboards creak
  dirt: { noise: 0.8, sound: 'stepDirt' },
  sand: { noise: 0.6, sound: 'stepSand' },       // the quietest (the red sand at ZNTK)
};

// Slow walk (#144): hold Alt.
export const SLOW_WALK = { speed: 1.8, noise: 0.25 };

// Falls (#146): from this high you hurt your leg; each hurt leg makes you this much slower;
// this many in one raid and you're sent home.
export const FALL = { hurtFrom: 2.5, slowPerInjury: 0.18, sendHomeAt: 3, loudFrom: 0.8 };
