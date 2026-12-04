// The cuffing scene (src/raid/cuffScene.js): МУСОР handcuffs you after a beating. All times are
// seconds from the moment the last blow lands (you stay standing); the whole thing ends with the existing ZAKUTY screen.
export const CUFFING = {
  total: 3.5,           // s, then the ZAKUTY overlay and its countdown start as before
  // You stay on your feet (simpler than going down): the screen edges just darken over `dim` seconds.
  dim: 0.6,
  look: { from: 0.2, to: 1.0 },                          // the view turns to his face
  walk: { from: 0.4, arriveBy: 1.8, stopAt: 0.7, snapIfFartherThan: 3 },  // m: he stops 0.7 m away, face to face; farther than 3 m he is moved closer
  bend: { from: 1.4, to: 1.9, torsoDeg: 8, armReach: -1.1 },    // he leans in a little, arms reaching forward to your wrists
  hands: { from: 2.2, to: 3.0, snapAt: 2.8 },            // your hands rise; the cuffs close at snapAt
  fade: { from: 3.0 },                                   // to black at `total`
  vignette: 0.85,       // darkness at the screen edges
  clickVolume: 0.9,
};
