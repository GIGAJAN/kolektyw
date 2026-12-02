// Every kind of thing you can pick up on a raid and carry home.
//
// Each item has:
//   name      what the player sees
//   kind      'cable' for now; later also 'electronics', 'valuable', ...
//   weightKg  how heavy ONE piece is (this is what fills your bag)
//   contains  what's inside one piece, in kg, once you take it apart
//
// The keys inside `contains` are metal ids from metals.js, with two special cases:
//   copper   becomes 'copper_burnt' (stove) or 'copper_bright' (stripping bench),
//            depending on how you process it in the cellar
//   plastic  is insulation: it burns away or gets thrown out, worth nothing
//
// The numbers inside `contains` add up to weightKg.
//
// looksLike (optional): what the player sees before inspecting it with F.
// Cables with the same looksLike can't be told apart until you cut the end.
export const ITEMS = {
  extension_cord: {
    name: 'Przedłużacz',
    kind: 'cable',
    weightKg: 1.5,
    contains: { copper: 0.4, plastic: 1.1 },
  },
  telephone_cable: {
    name: 'Kabel telefoniczny (wiązka)',
    kind: 'cable',
    weightKg: 3,
    contains: { copper: 1.5, plastic: 1.5 },
  },
  power_cable_copper: {
    name: 'Gruby kabel zasilający (miedź)',
    looksLike: 'Gruby kabel zasilający',
    kind: 'cable',
    weightKg: 8,
    contains: { copper: 5.5, plastic: 2.5 },
  },
  power_cable_aluminium: {
    name: 'Gruby kabel zasilający (aluminium)',
    looksLike: 'Gruby kabel zasilający',
    kind: 'cable',
    weightKg: 6,
    contains: { aluminium: 3.5, plastic: 2.5 },
  },
  coax_cable: {
    name: 'Kabel antenowy',
    kind: 'cable',
    weightKg: 2,
    contains: { copper: 0.6, aluminium: 0.5, plastic: 0.9 },
  },
  lead_sheathed_cable: {
    name: 'Kabel w ołowianym płaszczu',
    kind: 'cable',
    weightKg: 15,
    contains: { lead: 8, copper: 4, steel: 2, plastic: 1 },
  },
  motor_winding: {
    name: 'Uzwojenie silnika',
    kind: 'cable',
    weightKg: 5,
    contains: { copper: 3, steel: 2 },
  },
  catenary_wire: {
    name: 'Drut trakcyjny',
    kind: 'cable',
    weightKg: 10,
    contains: { copper: 10 },
  },

  // ---- Valuables (not cables): sold at the pawnshop, see src/data/buyers.js ----
  // valuable: true + pawnValue (roubles, before condition and the daily wobble).
  // No `contains`: you can't burn or strip them.
  medal: {
    name: 'Medal za pracę',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.05,
    pawnValue: 180,
  },
  wristwatch: {
    name: 'Zegarek na rękę',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.1,
    pawnValue: 450,
  },
  old_coins: {
    name: 'Stare monety',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.3,
    pawnValue: 260,
  },
  silver_spoons: {
    name: 'Srebrne łyżeczki (komplet)',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.4,
    pawnValue: 700,
  },
};
