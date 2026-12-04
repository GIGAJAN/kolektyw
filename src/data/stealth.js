// Tunable numbers for sneaking (src/raid/stealth.js): how loud you are, how
// visible you are, and how quickly guards and soldiers notice you.

// Noise: 0 = silent, 1 = as loud as running. The player's noise LEVEL is this x 100 (1..100).
// How far it carries is in HEARING below and in each guard's hearRunning (src/data/guards.js).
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

// Visibility: 0 = invisible in the dark, 1 = lit up (the WIDOCZNOŚĆ bar shows it x 100).
export const LIGHT = {
  base: 0.08,         // even in the dark there's a little
  beam: 0.95,         // a guard's torch beam right on you: you are lit up almost fully
  beamFar: 0.3,       // a torch beam is this much weaker at the far end of its reach than right at the lens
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

// How guards and soldiers notice you (the maths is in src/raid/detection.js).
export const SPOT = {
  rate: 2.2,          // awareness per second when you are far above the notice threshold, in plain view (1 = noticed)
  forget: 0.35,       // awareness lost per second when they lose you
  hiddenCut: 0.75,    // lying under a wagon cuts your visibility by up to this share (stealth.js currentHidden)
  markFrom: 0.08,     // the "?" over their head appears from this awareness
  fastMargin: 3,      // being this many times above the notice threshold fills awareness at full speed
  slowFill: 0.15,     // just above the threshold it fills this share as fast: a faint shape takes a while to make out
};

// Hearing: your noise LEVEL (1..100) falls with distance like real sound (about -6 dB per doubling = loudness / distance).
// A guard hears you when level x muffle / distance beats his threshold, which comes from his hearRunning
// (threshold = 100 / hearRunning, so running (100) is heard exactly that far, walking (50) half of it).
// Real life on a quiet night: a step ~15 m, running ~30 m, a slow crouch ~4 m, a held breath ~nothing.
export const HEARING = {
  wall: 0.35,         // a brick wall or a shut door between you cuts loudness to this share (about -9 dB)
  bigThing: 0.6,      // a wagon, a shed side or a thick clump in the line: it dulls sound a little
  minDistance: 1,     // inside this many metres loudness stops growing (you are at his ear)
  range: 40,          // the HUD only watches guards closer than this (m)
};

// Eyes: how well a person sees a shape in the dark.
// Visibility NEEDED to notice you = distance x perMetre x (his sharpness) / eye sensitivity at that angle.
export const EYE = {
  perMetre: 2.0,      // a guard with a 20 m view needs this much visibility (1..100) per metre: an unlit person (8) is seen from 4 m
  refView: 20,        // that "20 m view" (a guard's viewDistance in guards.js; a sharper-eyed one needs less)
  refCone: 70,        // a guard's coneAngle of this many degrees = a normal human eye; wider/narrower scales the angles below
  fovea: 15,          // degrees either side of where he looks: full sensitivity (the sharp middle of the view)
  mid: 60,            // degrees: still decent...
  midSens: 0.3,       // ...down to this share of full sensitivity
  edge: 100,          // degrees: only movement and shapes out here...
  edgeSens: 0.08,     // ...at this share
  behind: 115,        // degrees: nothing at all beyond this (behind his head)
  moveBoost: [0, 0.6, 1.2], // movement in the corner of his eye is noticed: standing still / walking / running add this x periphery share
  // (the periphery share is 0 inside the fovea and 1 from `mid` outward)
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
  water: { noise: 1.5, sound: 'stepWater' },     // wading (src/raid/water.js): sloshing is loud
  wood: { noise: 1.15, sound: 'stepWood' },      // old floorboards creak
  dirt: { noise: 0.8, sound: 'stepDirt' },
  sand: { noise: 0.6, sound: 'stepSand' },       // the quietest (the red sand at ZNTK)
};

// Slow walk (#144): hold Alt.
export const SLOW_WALK = { speed: 1.8, noise: 0.25 };

// Falls (#146): from this high you hurt your leg; each hurt leg makes you this much slower;
// this many in one raid and you're sent home.
export const FALL = { hurtFrom: 2.5, slowPerInjury: 0.18, sendHomeAt: 3, loudFrom: 0.8 };
