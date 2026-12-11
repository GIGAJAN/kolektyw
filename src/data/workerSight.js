// How the railway worker SEES (src/raid/workerSight.js). He is an ordinary sober man at night with no torch,
// not a guard hunting you: he looks where he walks, so he sees less far, with a narrower attention cone,
// and he needs to watch a while before he is sure what he saw. The maths is the guards' (src/raid/detection.js).
export const WORKER_SIGHT = {
  viewDistance: 12,    // m. A guard has 20 (torch + hunting); a man in the dark yard without a lamp picks out a person at about this far.
                       // With the guards' formula (visibility needed = 3.3 per metre) a person standing in a lamp's light is seen from ~10 m, an unlit one only from ~2 m.
  coneAngle: 60,       // degrees, total (was 50: players found him too blind). A guard has 70 ("wide, he is not aiming"); the worker is busy with his wheels, so his good view is still narrower.
  eyeHeight: 1.65,     // m above his feet: his eyes (he is 1.70-1.82 m tall).
  sureFor: 1.0,        // s of clear, well-lit view needed to be SURE it is a person taking something (guards: ~0.45 s + reactionDelay). He is not suspicious, so he doubts himself.
  forget: 0.5,         // awareness lost per second when he loses sight of you (guards 0.35): he shrugs it off sooner, "must have been nothing".
  sureAt: 0.6,         // awareness (0..1) from which he counts as having really seen you. A theft inside this needs about 0.7 s of watching in the open.
  grace: 1.5,          // s after he loses sight in which a pickup still counts as seen (you grab it and duck behind a crate: he saw you reach).
  hearScale: 0.8,      // a sober man hears 'raid:noise' events at this share of the radius the drunk guards do (see GUARD_TUNING.noiseRadius).
  noiseRadius: { gate: 24, grinder: 50 /* an angle grinder on steel screams: ~50 m (#339) */, cut: 8, tear: 26, breaker: 40, door: 12, hide: 5, pickup: 12 }, // m, copy of the guards' table: how far each kind of noise carries
  lookFor: 3,          // s he keeps his head turned toward a noise before going back to what he was doing. Hearing alone NEVER makes him report.
  // Close range: a normal person notices someone 2-3 m away even in the dark and at the edge of his vision.
  closeRange: 4,       // m: inside this the wide "peripheral" cone below counts
  closeCone: 190,      // degrees, total (about 95 each side): you can feel/see a person standing next to you without looking at him; right behind his back still nothing
  closeBoost: 3,       // x: the visibility he needs is this many times lower in that close cone (an unlit person crouching at his elbow is noticed, from 3 m)
  // Hearing a pickup (raid:noise kind 'pickup', radius = noiseRadius.pickup x hearScale x the piece's weight share:
  // ~4.5 m for a light piece, ~9.6 m for a heavy clank): he turns round to look, and if he then becomes sure of you, it counts as seeing it.
  tookWindow: 4,       // s after the sound in which becoming sure of you still counts as having seen the theft (you must still be there)
  turnSpeed: 2.0,      // radians/s for B to turn his body toward a noise (a man stops and looks round, not whips).
};

// How the worker looks AROUND (src/raid/workerAI.js). Real people do not stare at one spot: they glance sideways now and then.
export const WORKER_LOOK = {
  glanceEvery: [3, 6],      // s between head glances (while at a wagon and while walking)
  glanceAngle: [60, 85],    // degrees the head turns to the side (a human neck turns ~80 each way)
  glanceHold: [1, 2],       // s he keeps his head turned
  headSpeed: 3.5,           // radians/s the head turns at (~200 deg/s: a quick look, not a snap)
  aroundEvery: [15, 25],    // s between full look-arounds: he straightens up from the wagon and checks the yard
  aroundAngle: [100, 180],  // degrees his body turns (to the side or behind)
  aroundHold: [2, 3],       // s he stands looking once he has turned
  aroundBodySpeed: 3,       // radians/s the body turns at
  aroundMax: 6,             // s: give up and go back to work if the turn takes this long
  headScan: 0.5,            // radians: how far his head sweeps either way while he looks around
};
