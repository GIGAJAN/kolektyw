// Tunable numbers and texts for the courtyard, the elevator build site and the ending (#88).
// (Stage needs and Heat live in data/elevator.js; the Trader tunes those.)

// Where the build site stands in the courtyard (metres; the cellar door is at z = +12).
export const SITE = { x: 0, z: -3, slab: 6, towerHeight: 22, tetherHeight: 140 };

// Donate buttons on the panel: a fixed step (kg for metal, roubles for money) plus "all you can".
export const DONATE_STEP = { metal: 10, money: 1000 };

// How long a freshly finished part takes to grow out of the ground (seconds).
export const GROW_SECONDS = 2.2;

// The ending: seconds from "yes, I'm leaving" until the credits start.
export const ENDING = {
  rideSeconds: 26,      // the ride up the tether
  riseHeight: 260,      // metres the capsule climbs
  fadeStart: 20,        // the screen starts fading to the night sky
  creditsSeconds: 40,   // how long the credits scroll
};

// The credits text lives in data/credits.js (shared with the title screen); re-exported for the ending.
export { CREDITS } from './credits.js';
