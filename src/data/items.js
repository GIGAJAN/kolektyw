// Every kind of thing you can pick up on a raid and carry home.
//
// Each item has:
//   name      what the player sees
//   kind      'cable', 'electronics' (has yields instead of contains), 'valuable' or
//             'scrap' (raw steel scrap, #337: contains steel + rust; extraction tools in scrap.js)
//   weightKg  how heavy ONE piece is (this is what fills your bag)
//   contains  what's inside one piece, in kg, once you take it apart
//
// The keys inside `contains` are metal ids from metals.js, with two special cases:
//   copper   becomes 'copper_burnt' (stove) or 'copper_bright' (stripping bench),
//            depending on how you process it in the cellar
//   plastic  is insulation: it burns away or gets thrown out, worth nothing
//   rust     the same for scrap: dirt and rust, worth nothing
//
// The numbers inside `contains` add up to weightKg.
//   needsTool (scrap, optional): true = bare hands can't move it (see EXTRACT_SECONDS in scrap.js)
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
    heavy: true, // only a car or a van can haul it (VEHICLES.carriesHeavy, #304)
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
    weightKg: 15,
    heavy: true,
    contains: { copper: 15 },
  },
  // The jackpot of the new depot (#314): lies on the marked bench in the works' electrical shop, one per raid.
  // 26 kg: car only (like heavy cable); in the Lada's 40 kg bag it leaves 14 kg, so no second catenary wire fits but cables do.
  // 22.5 kg of copper windings: ~950 roubles bright, about four good power cables (the best single item in the depot).
  traction_motor: {
    name: 'Silnik trakcyjny',
    kind: 'cable',
    weightKg: 26,
    heavy: true,
    contains: { copper: 22.5, steel: 3.5 },
  },

  // ---- Raw steel scrap (#337): heaps in the depot, sold raw or melted into steel at the cellar ----
  // Price and yield: SCRAP in src/data/scrap.js. Times and noise per tool: EXTRACT_* there too.
  scrap_rod: {
    name: 'Pręt / rura',
    kind: 'scrap',
    weightKg: 4,
    contains: { steel: 3.5, rust: 0.5 },
  },
  scrap_radiator: {
    name: 'Kaloryfer żeliwny',
    kind: 'scrap',
    weightKg: 12,
    contains: { steel: 10, rust: 2 },
  },
  scrap_rim: {
    name: 'Felga',
    kind: 'scrap',
    weightKg: 7,
    contains: { steel: 6, rust: 1 },
  },
  scrap_beam: {
    name: 'Kawałek szyny',
    kind: 'scrap',
    weightKg: 18,
    needsTool: true, // too heavy and jammed to move bare-handed
    contains: { steel: 16, rust: 2 },
  },

  // ---- Valuables (not cables): sold at the pawnshop, see src/data/buyers.js ----
  // valuable: true + pawnValue (roubles, before condition and the daily wobble).
  // No `contains`: you can't burn or strip them.
  medal: {
    name: 'Medal za pracę',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.05,
    pawnValue: 90,
  },
  wristwatch: {
    name: 'Zegarek na rękę',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.1,
    pawnValue: 225,
  },
  old_coins: {
    name: 'Stare monety',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.3,
    pawnValue: 130,
  },
  silver_spoons: {
    name: 'Srebrne łyżeczki (komplet)',
    kind: 'valuable',
    valuable: true,
    weightKg: 0.4,
    pawnValue: 350,
  },

  // ---- Electronics (#34): taken apart at the electronics workbench (src/cellar/electronicsBench.js) ----
  // The stove and the stripping bench ignore them (they only take kind 'cable').
  // yields = what a PERFECT dismantle gives (src/minigames/dismantling.js):
  //   grams: precious metals, in grams   kg: common metals, in kg (copper comes out as burnt copper)
  old_tv: {
    name: 'Stary telewizor',
    kind: 'electronics',
    weightKg: 14,
    yields: { grams: { gold: 0, palladium: 0, silver: 4 }, kg: { copper: 1.2, steel: 4, aluminium: 0.8 } },
  },
  old_radio: {
    name: 'Stary radiodbiornik',
    kind: 'electronics',
    weightKg: 3.5,
    yields: { grams: { gold: 0.1, palladium: 0.1, silver: 6 }, kg: { copper: 0.3, steel: 0.6, aluminium: 0.25 } },
  },
  circuit_board: {
    name: 'Płyta z układami',
    kind: 'electronics',
    weightKg: 0.8,
    yields: { grams: { gold: 0.3, palladium: 0.2, silver: 6 }, kg: { copper: 0.05, steel: 0.05, aluminium: 0.1 } },
  },
  military_board: {
    name: 'Wojskowa płyta (radar)',
    kind: 'electronics',
    weightKg: 1.5,
    yields: { grams: { gold: 1.5, palladium: 1, silver: 20 }, kg: { copper: 0.12, steel: 0.1, aluminium: 0.2 } },
  },
  old_fridge: {
    name: 'Stara lodówka (sprężarka)',
    kind: 'electronics',
    weightKg: 12,
    yields: { grams: { gold: 0, palladium: 0, silver: 0 }, kg: { copper: 1.5, steel: 8, aluminium: 0.3 } },
  },
  relay_silver: {
    name: 'Przekaźnik ze stykami srebrnymi',
    kind: 'electronics',
    weightKg: 0.3,
    yields: { grams: { gold: 0, palladium: 0, silver: 15 }, kg: { copper: 0.04, steel: 0.05, brass: 0.03 } },
  },
};
