// Tunable numbers for how long a raid can last.
export const RAID = {
  seconds: 240,          // real seconds from arriving until night falls and you have to go
  clockStart: 20 * 60,   // the watch shows 20:00 when you arrive (minutes after midnight)
  clockEnd: 23 * 60,     // ...and 23:00 when time's up
  flashlight: 45,        // brightness of a full flashlight
  dimsBelow: 0.35,       // battery share where the flashlight starts to fade
  flickersBelow: 0.12,   // ...and where it starts to flicker
  failDropShare: 0.5,    // share of the bag's items lost when a raid fails (caught / night falls), rounded
  noteSeconds: 3.5,      // how long the "what happened" note stays up after you get home
};
