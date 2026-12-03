// Tunable numbers for your flashlight gear (src/raid/flashlight.js, src/raid/lightGear.js).
// Bought in the cellar shop; owning one puts its id in state.tools.

// The lamp itself. 'hand' is what you start with.
export const LAMPS = {
  hand: { name: 'Latarka ręczna', intensity: 1, distance: 26, angleDeg: 28, drain: 1 },
  headlamp: {
    name: 'Czołówka', price: 900,
    desc: 'Upgrade: świeci dokładnie tam, gdzie patrzysz, szerzej i dalej, a bateria starcza na dłużej. Obie ręce wolne.',
    intensity: 1.15, distance: 32, angleDeg: 36, drain: 0.75, // drain: battery used per second, relative to the hand lamp
  },
};

// Bulb / filter: a sidegrade, better at one thing and worse at another.
//   intensity, distance: × the lamp's     seen: × how much your own light gives you away (stealth.js)
export const FILTERS = {
  white: { name: 'Zwykła żarówka', color: 0xfff2d6, intensity: 1, distance: 1, seen: 1, desc: 'Ciepłe, zwykłe światło.' },
  red: {
    name: 'Czerwony filtr', price: 250, color: 0xd9583b, intensity: 0.6, distance: 0.75, seen: 0.4,
    desc: 'Sidegrade: słabiej i bliżej, ale strażnicy dużo trudniej cię zauważą.',
  },
  cold: {
    name: 'Zimna żarówka', price: 300, color: 0xc8d6e8, intensity: 1.3, distance: 1.25, seen: 1.6,
    desc: 'Sidegrade: jaśniej i dalej, ale widać cię z daleka.',
  },
};
