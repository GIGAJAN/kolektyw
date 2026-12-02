// Numbers for the minigames, so they can be balanced without touching the code.

// Cable stripping (src/minigames/stripping.js).
//   seconds     fastest possible time to drag the knife along the whole cable
//   sweetWidth  how wide the "good depth" band is (0..1 of the full depth range); thin = harder
//   wobble      how far the band drifts up and down along the cable (0..1); more = harder
//   thickness   how fat the cable is drawn (pixels), only for looks
export const STRIPPING = {
  segments: 30,          // the cable is judged in this many slices
  nickLimit: 0.12,       // more than this share of too-deep slices = copper is "nicked"
  shallowLoss: 0.8,      // slices left too shallow lose this much of their copper (insulation stuck on)
  waves: 1.5,            // how many up-and-down swings the band makes along the cable
  default: { seconds: 8, sweetWidth: 0.26, wobble: 0.12, thickness: 30 },
  byItem: {
    extension_cord:        { seconds: 6,  sweetWidth: 0.30, wobble: 0.08, thickness: 22 },
    telephone_cable:       { seconds: 7,  sweetWidth: 0.16, wobble: 0.14, thickness: 16 }, // thin: narrow band
    coax_cable:            { seconds: 7,  sweetWidth: 0.20, wobble: 0.12, thickness: 24 },
    motor_winding:         { seconds: 9,  sweetWidth: 0.20, wobble: 0.14, thickness: 28 },
    power_cable_copper:    { seconds: 12, sweetWidth: 0.30, wobble: 0.10, thickness: 44 }, // thick: slow
    power_cable_aluminium: { seconds: 12, sweetWidth: 0.30, wobble: 0.10, thickness: 44 },
    lead_sheathed_cable:   { seconds: 14, sweetWidth: 0.24, wobble: 0.12, thickness: 44 },
    catenary_wire:         { seconds: 10, sweetWidth: 0.22, wobble: 0.10, thickness: 26 },
  },
};
