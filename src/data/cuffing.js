// The cuffing scene (src/raid/cuffScene.js): МУСОР handcuffs you after a beating. All times are
// seconds from the moment you go down; the whole thing ends with the existing ZAKUTY screen.
export const CUFFING = {
  total: 3.5,           // s, then the ZAKUTY overlay and its countdown start as before
  fall: { end: 0.6, eyeHeight: 0.35, rollDeg: 12 },      // the view drops to 35 cm above the ground and tips
  look: { from: 0.4, to: 1.4 },                          // the view turns to his head
  walk: { from: 0.4, arriveBy: 1.8, stopAt: 0.9, snapIfFartherThan: 3 },  // m: he stops 0.9 m away; farther than 3 m he is moved closer
  bend: { from: 1.4, to: 1.9, torsoDeg: 35, armReach: -0.75 },   // he bends over you, arms reaching down and forward
  hands: { from: 2.2, to: 3.0, snapAt: 2.8 },            // your hands rise; the cuffs close at snapAt
  fade: { from: 3.0 },                                   // to black at `total`
  vignette: 0.85,       // darkness at the screen edges once you are down
  clickVolume: 0.9,
};
