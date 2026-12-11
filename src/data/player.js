// Tunable numbers for how the player moves. Change these to balance the feel.
export const PLAYER = {
  walkSpeed: 3.0,          // metres per second
  runSpeed: 5.5,           // while holding Shift
  eyeHeight: 1.7,          // camera height above the floor, in metres
  radius: 0.35,            // how close you can get to a wall
  mouseSensitivity: 1.0,   // 1 = default; higher turns faster
  bobAmount: 0.04,         // how much the view bounces while walking
  pickupRange: 2.2,        // how far away (metres) you can grab something with E
  bagCapacityKg: 20,       // how much your bag holds on a raid (far less than all the cable lying around)
  // Stealth movement (src/raid/playerControls.js, src/raid/stealth.js)
  crouchEyeHeight: 1.05,   // C: eyes this high while crouching
  crouchSpeed: 2.2,        // m/s while crouching
  crouchEase: 9,           // how fast you go down / up (higher = snappier)
  // Slide (#262): C while sprinting. Momentum carries you low, fast at first, then it fades to a crouch crawl.
  slideTime: 1.0,          // seconds
  slideSpeed: 7.0,         // m/s at the start, easing down to crouchSpeed at the end
  slideEyeHeight: 0.5,     // eyes this high while sliding (fits under a freight wagon; prone is 0.35)
  slideStamina: 0.15,      // share of the stamina bar it costs (taken once); less than this left = plain crouch
  slideTilt: 0.08,         // radians the view rolls to the side during the slide
  jumpSpeed: 4.27,         // Space: upward speed at take-off (about 0.7 m high; plus mantle = 1.5 m reach)
  gravity: 13,             // m/s² pulling you back down
  stepHeight: 0.4,         // you walk up anything this low without jumping
  mantle: 0.8,             // mid-jump you pull yourself up onto anything this far above your feet
  // Feel (#138): seconds to reach full speed, and to stop. Small = snappy, big = heavy.
  speedUpTime: 0.10,
  slowDownTime: 0.07,
  airControl: 0.35,        // mid-air steering: share of the ground easing rate (0 = none, 1 = as on the ground)
  // Camera feel (#259): subtle, never nauseating
  sprintFovBoost: 6,       // degrees wider view while actually sprinting
  fovEase: 6,              // how fast the view widens / returns (higher = snappier)
  landDip: 0.08,           // m: deepest camera squat on landing (after a fall of 1.5 m or more)
  landDipMinFall: 0.3,     // m: a smaller drop gives no dip
  landDipRecover: 8,       // how fast the camera springs back up
  // Stamina (#139): a full bar lasts this many seconds of sprinting, and refills in this many.
  sprintSeconds: 6,
  refillWalking: 6,        // seconds to refill while walking
  refillStill: 3.5,        // ...while standing still or crouching
  sprintAgainAt: 0.3,      // after running dry, you can sprint again from this much
  pantBelow: 0.35,         // below this you breathe hard (and guards hear it)
  // Heavy bag (#140): at a full bag you're this much slower and jump this much lower.
  // Rule (#337): a full bag never slows you below 60% of normal speed (playerControls.js multiplies
  // by 1 - loadSlow * load, load 0..1). Keep loadSlow <= 0.4.
  loadSlow: 0.15,
  loadJump: 0.3,
  headroom: 0.12,          // your head stops this far under a ceiling when you jump
  // Lying down (#147): V. Very slow and very quiet; you fit under wagons and machines.
  proneEyeHeight: 0.35,
  proneSpeed: 0.7,         // m/s crawling
  coverAbove: 2.5,         // something solid less than this far over your head = you're in its shadow
  // Windows and low fences (#150): F, and you're over in this many seconds.
  vaultTime: 0.8,
  // Ledges (#260): hold Space in front of a crate, wagon or wall top and you pull yourself up.
  ledgeReach: 1.8,         // the highest edge you can grab, above where your feet left the ground
  ledgeReachLoad: 0.15,    // a full bag: reach this much less (1.8 m -> about 1.5 m)
  ledgeTime: 0.45,         // seconds for a small pull-up...
  ledgeTimePerM: 0.3,      // ...plus this much per metre of height
  ledgeTimeLoad: 0.6,      // a full bag: this much slower
  // Ladders (#148): F at a ladder, then W up / S down.
  climbSpeed: 1.3,         // m/s on a ladder
  skylineFrom: 2.2,        // feet higher than this outdoors: you stand out against the sky
  // Leaning (#143): hold Q / E.
  leanDistance: 0.7,       // how far your head moves sideways / forward
  leanRollDeg: 8,          // camera tilt towards a side lean
  leanUp: 0.45,            // crouched + leaning forward: head rises this much (over a crate)
  leanEase: 10,
};

// Your own body in first person (src/raid/playerBody.js). Metres.
export const BODY = {
  behindEyes: 0.18,         // the body stands this far behind your eyes (so you see your chest, not inside it)
  behindWhenCrouched: 0,    // ...this much more when crouched (0: your knees come into view)
  hipStanding: 0.9,         // hip height standing
  hipCrouched: 0.5,         // ...and crouched (the knees bend to match)
  proneLength: 1.8,         // lying down: your feet are this far behind your eyes
  proneLift: 0.16,          // ...and your body this high off the ground (half its thickness)
};

// Visible hands (#264, src/raid/playerBody.js): they grab the edge, rest on walls and reach for doors.
export const HANDS = {
  blendSeconds: 0.18,   // a hand eases in / out over this long, never pops
  leanThreshold: 0.5,   // lean past this share of the full lean before a hand goes to the wall
  wallReach: 0.6,       // metres: a wall nearer than this beside your head gets a hand
  wallArmForward: 1.9,  // radians: that arm swings forward and a little up, so the glove shows on the wall side of the view...
  wallArmOut: 0,        // ...plus this much out towards the wall (more = further to the edge of the screen)
  ledgeGripArm: 1.75,   // radians: while hauling up an edge the arms are at least this far up, so the gloves show at the bottom of the view
  doorReachSeconds: 0.35, // the left hand reaches for the handle this long
  doorArmForward: 1.6,    // radians: how far up the arm swings, so the glove shows at the bottom of the view
};

// Sneaking vignette (src/raid/sneakVignette.js): darker screen edges while crouched or lying.
export const SNEAK_VIGNETTE = {
  maxAlpha: 0.5,      // darkness at the very edge of the screen (0..1)
  clearPercent: 45,   // the centre stays fully clear up to this share of the radius
  fadeSeconds: 0.35,  // time to fade in or out
};
