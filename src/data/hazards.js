// Tunable numbers for the dangers of generated buildings (src/raid/hazards/).
// Metres and seconds unless said otherwise.
export const HAZARDS = {
  // Panel block: neighbours behind their doors hear you. Noise is a meter from 0 to 1.
  residents: {
    hearRadius: 9,        // you are only heard this close to a resident door (louder the closer)
    runSpeed: 4.2,        // m/s: faster than this counts as running (walk 3.0, run 5.5)
    runGain: 0.3,         // meter per second while running at a door (scaled by distance)
    doorGain: 0.12,       // a creaking door (#151) next to a neighbour's door (scaled by distance)
    cutGain: 0.18,        // one cut of a cable end (R) next to a door (scaled by distance)
    grinderGain: 0.45,    // the angle grinder (src/raid/pickup.js): loud, near a door (scaled by distance)
    tearGain: 0.4,        // tearing a cable off a wall (hold F): loud, near a door (scaled by distance)
    gateGain: 0.25,       // snapping a padlock with bolt cutters (src/raid/gates.js)
    breakerGain: 0.5,     // cutting the power at the fuse box: loud everywhere, a solid bump (not an instant fail)
    decay: 0.1,           // meter per second falling back when you are quiet
    warnAt: 0.6,          // the first shout from behind a door
    alarmAt: 1,           // "calling the militia": the countdown starts
    countdown: 5,         // seconds you get to calm down (meter below calmBelow) before you are caught
    calmBelow: 0.55,
    maxJump: 1.5,         // a bigger step in one frame is a teleport (arriving), not running
  },

  // Radar base: mines half-buried in the field. Stepping on one = a bang and you are sent home.
  mines: {
    triggerRadius: 0.5,   // you must be this close to the middle of a disc
    discRadius: 0.2,
    spacing: 2.2,         // minimum distance between two mines
    routeClear: 2.4,      // no mines this close to the soldiers' route (they know the safe way)
    doorClear: 2.5,       // ...nor right at the bunker door or the gate
    boomVolume: 1,
  },

  // Radar base: a hot room. Time spent inside fills the dose; at 1 you are sent home.
  radiation: {
    doseSeconds: 14,      // seconds inside to reach a full dose
    decaySeconds: 40,     // seconds outside to clear a full dose
    warnAt: 0.55,
    nearRange: 6,         // the dosimeter starts ticking this far outside the room
    tickVolume: 0.3,
    ticksInside: [5, 16], // clicks per second inside, from empty dose to full dose
    ticksNear: 2,         // clicks per second right at the doorway
  },

  // Telephone exchange: rotten floor patches. Stepping on one = a fall, you are sent home.
  rotFloor: {
    size: 1.6,            // side of a patch, metres
    creakDistance: 2.2,   // a creak is heard this close to a patch
    creakEvery: 2.5,      // seconds between creaks
    creakVolume: 0.5,
    edgeInset: 0.1,       // you must be this far inside the patch to fall (fair at the edge)
    colour: 0x241d15,     // dark rotten boards (moodboard palette)
  },
};
