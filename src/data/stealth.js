// Tunable numbers for sneaking (src/raid/stealth.js): how loud you are, how
// visible you are, and how quickly guards and soldiers notice you.

// Noise: 0 = silent, 1 = as loud as running. The player's noise LEVEL is this x 100 (1..100).
// How far it carries is in HEARING below and in each guard's hearRunning (src/data/guards.js).
export const NOISE = {
  still: 0,
  crouch: 0.12,
  prone: 0.05,        // crawling (V)
  slide: 0.7,         // sliding on concrete (C while sprinting): a long scrape, between walking and running
  ladder: 0.3,        // steel rungs clank a little
  vault: 0.55,        // climbing through a window / over a fence: scraping and a thump
  ledge: 0.25,        // pulling yourself up onto a ledge: a quiet scrape of boots on the side (#260)
  ledgeFast: 0.5,     // ...louder if you ran into it
  walk: 0.5,
  run: 1,
  land: 0.9,          // landing from a jump...
  landFor: 0.4,       // ...is that loud for this many seconds
  panting: 0.45,      // breathing hard after a sprint is as loud as this, even standing still
  load: 0.3,          // a full bag makes every step this much louder (× the fill)
};

// Picking up scrap is a sound too: a light piece rustles, a heavy one clanks. It rings out for a moment on the HAŁAS bar,
// and anyone listening hears it like any other noise: a sober guard (hearRunning ~34 m) hears level x 34 m in the open,
// so 0.15 = ~5 m (a quiet rustle) and 0.35 = ~12 m (a steel clank on concrete). Always less than a footstep run.
export const PICKUP_NOISE = {
  lightKg: 1,         // a piece this light or lighter makes the quiet noise (a bit of wire, a small cable)
  heavyKg: 10,        // a piece this heavy or heavier makes the loud one (a heavy coil, a lump of steel)
  lightLevel: 0.15,   // noise (0..1, x100 on the bar) of the lightest piece
  heavyLevel: 0.35,   // noise of the heaviest piece
  maxLevel: 0.35,     // = heavyLevel: the loudest pickup; the 'raid:noise' radius tables (guards.js / workerSight.js) are for this one
  for: 0.5,           // s the noise lasts (the clank itself is short; a listener needs a moment to catch it)
};
/** Noise level (0..1) of picking up a piece of this weight: between light and heavy, in a straight line. */
export function pickupNoiseLevel(weightKg) {
  const P = PICKUP_NOISE;
  const k = Math.max(0, Math.min(1, (weightKg - P.lightKg) / (P.heavyKg - P.lightKg)));
  return P.lightLevel + (P.heavyLevel - P.lightLevel) * k;
}

// Tearing a cable off a wall or a machine (hold F, src/raid/pickup.js) is loud: wire ripping out of plaster, a snap, a clank.
// Heard like the gate and the grinder: radius in guards.js / workerSight.js noiseRadius.tear, a bump on the HAŁAS bar here.
export const TEAR_NOISE = {
  level: 0.85,        // noise (0..1, x100 on the bar) at the moment it comes off: louder than any pickup (0.35), less than a sprint
  for: 1.2,           // s the bar stays up
};

// Visibility: 0 = invisible in the dark, 1 = lit up (the WIDOCZNOŚĆ bar shows it x 100).
export const LIGHT = {
  base: 0.08,         // even in the dark there's a little
  beam: 0.95,         // a guard's torch beam right on you: you are lit up almost fully
  beamFar: 0.3,       // a torch beam is this much weaker at the far end of its reach than right at the lens
  perLamp: 0.12,      // a lamp's light at your spot (intensity / (1 + d²)) × this
  moon: 0.18,         // outdoors under a moon (a directional light) × its intensity
  crouch: 0.6,        // crouching multiplies visibility by this
  prone: 0.35,        // lying down (V)
  covered: 0.5,       // under something (a wagon, a table): in its shadow
  hiding: 0.05,       // inside a wardrobe, a locker or a wagon (#152)
  skyline: 1.6,       // up on a roof outdoors your outline shows against the sky
  still: 0.8,         // standing still too
  updateEvery: 0.15,  // seconds between light checks
};

// Your own torch (src/raid/lightEscape.js, stealth.js): switched on where the light gets out, you are
// lit up 100% whatever your posture (a torch beam is seen from as far as the eyes reach). Shut in a
// closed room / wardrobe / cellar the light can't get out and you are only as visible as normal.
// A red filter caps the give-away at its own `seen` factor (data/flashlight.js: 0.4 = 40 on the bar).
export const TORCH_LEAK = {
  leak: 0.15,         // light that creeps out through cracks of a closed space: this share of the full give-away
  far: 8,             // a ray counts as "escaped" if it flies this many metres without a wall (or leaves through a hole)
  fullAt: 0.4,        // this share of rays getting out is already "fully open" (an ordinary room with an open door)
  ring: 10,           // rays around you at head height...
  ringTilt: -0.1,     // ...tilted a little down (radians)
  up: 4,              // plus a few rays up (a roof or ceiling shuts the light in)
  upTilt: 0.6,        // ...tilted this far up (radians)
  fan: [-0.2, -0.1, 0, 0.1, 0.2], // extra rays in front of the torch, this many radians left/right of where it points (the beam itself)
  fanWeight: 3,       // each of those counts this much (the beam matters most)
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

// How much of you a guard sees (detection.js coverOfHits). Checked at head, chest and knees.
// Real life: a head alone is roughly 1/8..1/6 of a standing person's visible area, so a guard who
// can see only your head (you lean out round a corner, or peek over a crate) has far less to spot.
export const FIGURE = {
  headOnly: 0.15,     // only the head is in his line of sight (body hidden): this share of your normal visibility
};

// Hearing: your noise LEVEL (1..100) falls with distance like real sound (about -6 dB per doubling = loudness / distance).
// A guard hears you when level x muffle / distance beats his threshold, which comes from his hearRunning
// (threshold = 100 / hearRunning, so running (100) is heard exactly that far, walking (50) half of it).
// Real life on a quiet night: a step ~15 m, running ~30 m, a slow crouch ~4 m, a held breath ~nothing.
export const HEARING = {
  wall: 0.35,         // a brick wall or a shut door between you cuts loudness to this share (about -9 dB)
  bigThing: 0.6,      // a wagon, a shed side or a thick clump in the line: it dulls sound a little
  building: 0.35,     // a closed brick building (depot office, substation) around you: only its open door lets sound out
  minDistance: 1,     // inside this many metres loudness stops growing (you are at his ear)
  range: 40,          // the HUD only watches guards closer than this (m)
};

// Window glass (the depot office, src/raid/glass.js): a pane is see-through, a missing pane is just a hole, boards and walls are solid.
export const GLASS = {
  light: 0.8,         // a lamp, the moon or a torch beam shining through a pane keeps this share of its light (dirty glass)
  sound: 0.7,         // noise through a pane keeps this share of its loudness (between a brick wall, HEARING.wall, and open air, 1)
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
  peekHold: 0.35,     // seconds you hold F, crouched at a shut door, before you look through the keyhole (a shorter tap just opens it)
  peekDepth: 0.25,    // the keyhole eye sits this far past the door's middle, on the far side (m): clear of the wall's thickness
  peekLook: 25,       // degrees you can turn your head left/right/up/down while peeking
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

// The scrap cart (#360): pushed, it rattles. Same 0..1 scale as NOISE; only while you push AND move (standing still = silent).
// Your noise is the louder of your step and this; the floor multiplies it (gravel and glass rattle more, sand less).
// On concrete a sober guard (hearRunning ~34 m) hears an empty cart from ~20 m (a bit more than walking, 17 m)
// and a full one from ~29 m (almost a run). Pushing slowly with Alt muffles it.
export const CART_NOISE = {
  emptyLevel: 0.6,   // empty cart: loose sheet metal and wheel bearings, a bit louder than walking (0.5)
  fullLevel: 0.85,   // cart loaded to capacity: everything clanks against everything, nearly a run (1)
  slowMul: 0.55,     // pushing with Alt held: you steady the cart with your hands
};

// Falls (#146): from this high you hurt your leg; each hurt leg makes you this much slower;
// this many in one raid and you're sent home.
export const FALL = { hurtFrom: 2.5, slowPerInjury: 0.18, sendHomeAt: 3, loudFrom: 0.8 };

// The drunk's eye under the crosshair (#322, src/raid/stealthEye.js, docs/EYE_HUD.md): one eye instead of two bars.
// How open it is = your visibility against what the nearest guard needs; veins throb with your noise.
export const EYE_HUD = {
  redrawEvery: 0.1,     // s between redraws when nothing moves (a person's eye needs no more); blinks redraw at 30 fps
  size: [96, 48],       // CSS px on screen; the picture itself is 128 x 64 and is blown up with hard pixels
  below: 14,            // px under the crosshair (the crosshair is 4 px; the eye must not hide what you aim at)
  opacityCalm: 0.6,     // see-through while nobody is near: it never hides the view
  opacitySeen: 1,       // full strength once a guard would notice you
  calmOpen: 0.45,       // no guard near: a half-shut, bored eye (0 shut .. 1 wide)
  calmOpenLight: 0.2,   // ...opening up to this much more as you stand in the light
  slitOpen: 0.12,       // visibility 0: a slit, lid almost shut
  openSmooth: 6,        // 1/s: how fast the lid follows the numbers (a tired lid is slow)
  openCurve: 2,         // >1: the eye stays narrow until you get close to his threshold, then opens fast (hidden = a real slit)
  belowTickOpen: 0.8,   // below the threshold the eye opens to this share at most; at or above it: wide open
  pupil: 6, pupilBright: 3.4, // px (of 128): a torch beam on you shrinks the pupil like a real one
  veinsMin: 6, veinsMax: 40,  // how many of the veins show: the calm eye has few, a seen one many
  veinsNoise: 0.3,      // how much your noise level adds to the redness and the throb
  throbSpeed: 8,        // rad/s: how fast the veins throb at full noise (about 1.3 beats a second)
  blinkEvery: [4, 7],   // s: a slow blink by itself, like someone who has had a few
  blinkDouble: 0.25,    // share of blinks that are doubled
  blinkClose: 0.38,     // s to shut (slow: heavy lids)...
  blinkOpen: 0.18,      // ...and to open again (faster)
  blinkHold: 0.06,      // s fully shut
  blinkDepth: 0.95,     // how shut the lid gets (1 = all the way)
  swayPx: 1,            // the whole eye drifts +-1 px, slowly, like a swaying head
  swaySpeed: 0.9,       // rad/s
  twitchJump: 18,       // noise level rising this much between two redraws = a loud step: the eye twitches 1 px
  twitchTime: 0.12,     // s
  rimFlash: 0.4,        // s the red lid rims flash after your noise passes the hearing threshold
  jitterEvery: 0.4,     // s: a 1 px picture wobble now and then, like unstable PS1 vertices
  jitterOneIn: 9,       // ...once in this many of those slots
};
