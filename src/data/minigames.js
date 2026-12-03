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

// Electronics dismantling (src/minigames/dismantling.js): screws, then desoldering chips, then sorting parts.
//   screws      how many screws hold the board (click them in the numbered order)
//   chips       how many chips to desolder (each hides some of the parts)
//   heatSeconds hold time for the heat bar to go from cold to burning (more = easier)
//   parts       how many pieces each metal is split into for the sorting phase (plastic 'trash' is worth nothing)
//   par         seconds for a "fast" dismantle; faster gives a small bonus, slower a small loss
export const DISMANTLING = {
  screwLoss: 0.06,        // every stripped screw (wrong order) costs this share of the whole yield
  minScrewMult: 0.5,      // ...but never below this
  heatZone: [0.58, 0.8],  // the green band of the heat bar (0 = cold, 1 = burning)
  speedBonus: 0.1,        // finishing at par gives 1.0; very fast up to +10%, very slow down to -10%
  mixedKgPerPart: 0.005,  // a part in the wrong bin becomes "mixed scrap" (paid as this much steel)
  mixedShare: 0.3,        // ...or this share of its own weight, if that is more
  baseYieldMult: 0.85,    // level 1 tool (a plain screwdriver) loses some metal; better tools: see data/upgrades.js
  default: { screws: 5, chips: 4, heatSeconds: 2.2, par: 45, parts: { gold: 2, palladium: 2, silver: 2, aluminium: 2, trash: 3 } },
  byItem: {
    old_tv:         { screws: 6, chips: 3, heatSeconds: 2.6, par: 50, parts: { gold: 0, palladium: 0, silver: 3, aluminium: 3, trash: 4 } },
    old_radio:      { screws: 4, chips: 4, heatSeconds: 2.4, par: 40, parts: { gold: 1, palladium: 1, silver: 3, aluminium: 2, trash: 3 } },
    circuit_board:  { screws: 4, chips: 4, heatSeconds: 2.1, par: 40, parts: { gold: 2, palladium: 2, silver: 3, aluminium: 1, trash: 3 } },
    old_fridge:     { screws: 5, chips: 2, heatSeconds: 2.8, par: 40, parts: { gold: 0, palladium: 0, silver: 0, aluminium: 1, trash: 3 } },
    relay_silver:   { screws: 3, chips: 2, heatSeconds: 2.2, par: 30, parts: { gold: 0, palladium: 0, silver: 4, aluminium: 0, trash: 2 } },
    military_board: { screws: 6, chips: 5, heatSeconds: 1.8, par: 55, parts: { gold: 3, palladium: 3, silver: 4, aluminium: 2, trash: 3 } },
  },
};

// Chemical lab (src/minigames/chemLab.js, #35): dissolve a board's precious metals one at a time.
// You pick the metal to recover, a bath, a temperature and a time. Every metal has a secret recipe
// (a bath plus a temperature and a time, each with a tolerance); the lab's notebook fills in as you find them.
//   bath / temp (deg C) / time (minutes)   the centre of the recipe
//   tempTol, timeTol                       how far off you may be and still count (the lab level widens it)
// Both right = a full yield, one right = a weak yield, none right = the metal is lost and fumes escape (Heat).
export const CHEM_LAB = {
  baths: [
    { id: 'A', name: 'Kąpiel A', color: '#8a9174' }, // moss
    { id: 'B', name: 'Kąpiel B', color: '#e0b25a' }, // brass
    { id: 'C', name: 'Kąpiel C', color: '#8a4a35' }, // rust
  ],
  temp: { min: 20, max: 100, step: 1 },
  time: { min: 1, max: 10, step: 0.5 },
  recipes: {
    silver:    { bath: 'A', temp: 50, time: 3, tempTol: 8, timeTol: 0.8 },
    palladium: { bath: 'B', temp: 70, time: 5, tempTol: 6, timeTol: 1 },
    gold:      { bath: 'C', temp: 88, time: 8, tempTol: 4, timeTol: 1.2 },
  },
  weakShare: 0.4,       // one of temperature / time right: this share of the metal comes out
  fumeHeat: 12,         // Heat added by a ruined bath before the lab's fumeMult (state.heat, if it exists)
  runSeconds: 3,        // how long the bath bubbles on screen
};
