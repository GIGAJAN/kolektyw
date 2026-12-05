// Tunable numbers for your flashlight gear (src/raid/flashlight.js, src/raid/lightGear.js).
// Bought in the cellar shop; owning one puts its id in state.tools.

// The lamp itself. 'hand' is what you start with.
export const LAMPS = {
  // The cheap 90s torch: old-bulb yellow, an uneven beam (cookie 'retro'), a soft edge. The brighter bulb makes up for the dim cookie.
  hand: { name: 'Latarka ręczna', intensity: 1.3, distance: 26, angleDeg: 28, penumbra: 0.85, color: 0xffd98a, cookie: 'retro', drain: 1 },
  headlamp: {
    name: 'Czołówka', price: 900,
    desc: 'Upgrade: świeci dokładnie tam, gdzie patrzysz, szerzej i dalej, a bateria starcza na dłużej. Obie ręce wolne.',
    intensity: 1.15, distance: 32, angleDeg: 36, penumbra: 0.45, color: 0xfff2d6, cookie: 'clean', drain: 0.75, // drain: battery used per second, relative to the hand lamp
  },
};

// Raid scenes use ACES tone mapping so close walls roll off to soft highlights instead of clipping to white.
export const TORCH_TONE = { exposure: 1 };
// Light falloff of the beam (lower = reaches far without burning close walls).
export const TORCH_DECAY = 1.1;
// A faint, wide, shadowless glow that follows the beam a little ahead of you: it fakes light bouncing off the walls,
// so the edge of the view isn't pitch black. share = × the beam's brightness. Stealth ignores it (stealth.js).
export const TORCH_FILL = { share: 0.07, distance: 8, decay: 1.5, ahead: 1.5 };

// Your own light (src/raid/flashlight.js): the hand torch's beam crosses the middle of your view this many metres ahead
// (it points a little inwards, so it stays useful), and it has one small shadow map.
export const TORCH_CONVERGE = 7;
export const TORCH_SHADOW_MAP = 512;
// The torch can't start inside or behind a wall: it is pulled back to this far (m) before the wall, and the
// shadow camera's near plane is closer than that so the wall is still drawn into the shadow map.
export const TORCH_WALL_MARGIN = 0.06;
export const TORCH_SHADOW_NEAR = 0.03;
// Meshes whose longest side is at least this (m) block light (src/raid/shadowCasters.js).
export const SHADOW_CASTER_MIN_SIZE = 0.6;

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
