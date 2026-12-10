// Which key does what (the ones several files share). Change a key here and
// every prompt ("[F] Podnieś") follows. code: KeyboardEvent.code; label: what the player sees.
export const CONTROLS = {
  use: { code: 'KeyF', label: 'F' },      // pick up, open, talk, drive home, pay the guard
  inspect: { code: 'KeyR', label: 'R' },  // cut a cable end and look at the core
  markers: { code: 'KeyX', label: 'X' }, // hold: show where the exit is (label over your vehicle)
  sausage: { code: 'KeyG', label: 'G' },  // throw a sausage to the dog (depot)
};
