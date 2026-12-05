// How the railway worker SEES (src/raid/workerSight.js). He is an ordinary sober man at night with no torch,
// not a guard hunting you: he looks where he walks, so he sees less far, with a narrower attention cone,
// and he needs to watch a while before he is sure what he saw. The maths is the guards' (src/raid/detection.js).
export const WORKER_SIGHT = {
  viewDistance: 12,    // m. A guard has 20 (torch + hunting); a man in the dark yard without a lamp picks out a person at about this far.
                       // With the guards' formula (visibility needed = 3.3 per metre) a person standing in a lamp's light is seen from ~10 m, an unlit one only from ~2 m.
  coneAngle: 50,       // degrees, total. A guard has 70 ("wide, he is not aiming"); the worker is busy with his wheels and hardly looks around, so his good view is narrower.
  eyeHeight: 1.65,     // m above his feet: his eyes (he is 1.70-1.82 m tall).
  sureFor: 1.2,        // s of clear, well-lit view needed to be SURE it is a person taking something (guards: ~0.45 s + reactionDelay). He is not suspicious, so he doubts himself.
  forget: 0.5,         // awareness lost per second when he loses sight of you (guards 0.35): he shrugs it off sooner, "must have been nothing".
  sureAt: 0.6,         // awareness (0..1) from which he counts as having really seen you. A theft inside this needs about 0.7 s of watching in the open.
  grace: 1.5,          // s after he loses sight in which a pickup still counts as seen (you grab it and duck behind a crate: he saw you reach).
  hearScale: 0.8,      // a sober man hears 'raid:noise' events at this share of the radius the drunk guards do (see GUARD_TUNING.noiseRadius).
  noiseRadius: { gate: 24, grinder: 30, cut: 8, breaker: 40, door: 12, hide: 5 }, // m, copy of the guards' table: how far each kind of noise carries
  lookFor: 3,          // s he keeps his head turned toward a noise before going back to what he was doing. Hearing alone NEVER makes him report.
  turnSpeed: 2.0,      // radians/s for B to turn his body toward a noise (a man stops and looks round, not whips).
};
