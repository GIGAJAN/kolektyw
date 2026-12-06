// How hard a guard "thinks", by distance (src/raid/aiLevels.js). All the numbers live here so they can be tuned
// without touching logic. The rule that matters: a level may only be lazy where the guard CANNOT notice you anyway,
// so the lazy levels always start beyond every sight / hearing / shout range (aiLevels.js computes railsFrom from
// the real senses; the numbers below are only margins). When in doubt, he thinks MORE, never less.

export const AI_LEVELS = {
  fullWithin: 25,       // m: a guard this close to the NEAREST player (or one who is not calm, see below) thinks every frame, like always
  hysteresis: 3,        // m: going back to a lazier level needs this much extra distance, so nobody flickers between levels at the border
  railsMargin: 10,      // m added to the longest sense range (sight, hearing, noise, shouts, dog nose) to get where "on rails" starts
  railsMin: 55,         // m: "on rails" never starts closer than this (the depot fog ends at 50 m, so nobody sees a guard switch)
  asleepExtra: 30,      // m beyond railsFrom where a calm guard stops being updated and drawn at all
  savingEvery: 0.1,     // s between his looks and listens while he saves effort (10 a second); he still walks every frame
  staggerSlots: 6,      // guards spread their thinking over this many different frames, so the cost is even
  holdAfterNoise: 3,    // s a guard keeps thinking at full speed after a loud noise reached him
  catchUpStep: 0.05,    // s: the steps used to replay the time a sleeping guard missed (he walks his route, hidden)
  catchUpMaxSteps: 1200,// no more than this many steps per wake-up (longer sleeps use bigger steps)
  repathSlowdown: 4,    // on rails / asleep he re-plans his walk this many times less often (nobody is there to see it)
  pathsPerFrame: 1,     // at most this many path searches per frame for all guards together
  // States in which a guard is just doing his rounds. Anything else (he is suspicious, hunting, calling, searching...) means full thinking.
  calmStates: ['patrol', 'smoke', 'drink'],
  // A 'raid:noise' event is heard this far when its kind is not in the guard noise table (guards.js PATROL_TUNING.noiseRadius).
  unknownNoiseRadius: 40,
  // ?debug: the little marker over each guard (palette colours, moodboard "debug AI level marker").
  markerColors: { full: 0xd9583b, saving: 0xe0b25a, rails: 0x9fdc7a, asleep: 0x4a6a8a },
  gridCell: 10,         // m: the obstacle grid is cut into squares this big (src/raid/obstacleGrid.js)
};
