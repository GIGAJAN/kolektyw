// Tunable numbers and looks for the raid inventory screen (src/raid/inventory.js).
// The grid is only for show: the bag's WEIGHT is still the one limit (data/player.js, vehicles.js).

export const INVENTORY = {
  cols: 8,          // squares across
  minRows: 5,       // the grid grows taller if a big haul needs more room
  cellPx: 46,       // size of one square on screen
};

// How many squares (wide x tall) one piece takes. Anything not listed is sized by its weight.
export const ITEM_SIZE = {
  extension_cord: [1, 1],
  coax_cable: [1, 1],
  telephone_cable: [1, 2],
  motor_winding: [2, 1],
  power_cable_copper: [2, 2],
  power_cable_aluminium: [2, 2],
  lead_sheathed_cable: [2, 3],
  catenary_wire: [3, 2],
  traction_motor: [3, 3],
  old_tv: [3, 3],
  old_fridge: [2, 4],
  old_radio: [2, 1],
  circuit_board: [1, 1],
  military_board: [2, 1],
  relay_silver: [1, 1],
  // Raw scrap (#337): fewer squares than its weight implies, so tiredness limits you, not Tetris.
  scrap_rod: [1, 2],
  scrap_radiator: [2, 2],
  scrap_rim: [2, 1],
  scrap_beam: [3, 1],
};

export function sizeOf(itemId, weightKg) {
  if (ITEM_SIZE[itemId]) return ITEM_SIZE[itemId];
  if (weightKg <= 1) return [1, 1];
  if (weightKg <= 3) return [1, 2];
  if (weightKg <= 8) return [2, 2];
  return [2, 3];
}

// How each piece is drawn in its square(s). Colours are from the moodboard palette.
//   cable:  shape 'coil' or 'bundle', insulation colour and core colour
//   others: a named little picture (see drawIcon in src/raid/inventoryIcons.js)
export const ICONS = {
  extension_cord: { shape: 'coil', skin: '#d9792b', core: '#c87533' },
  telephone_cable: { shape: 'bundle', skin: '#7d8086', core: '#c87533' },
  power_cable_copper: { shape: 'bundle', skin: '#1c1c1c', core: '#c87533' },
  power_cable_aluminium: { shape: 'bundle', skin: '#1c1c1c', core: '#b8bcc0' },
  coax_cable: { shape: 'coil', skin: '#e6e3d6', core: '#c87533' },
  lead_sheathed_cable: { shape: 'bundle', skin: '#55585a', core: '#c87533' },
  motor_winding: { shape: 'coil', skin: '#b8662e', core: '#b8662e' },
  catenary_wire: { shape: 'coil', skin: '#b8662e', core: '#d98a4a' },
  traction_motor: { shape: 'coil', skin: '#6a675e', core: '#b8662e' },
  medal: { shape: 'medal' },
  wristwatch: { shape: 'watch' },
  old_coins: { shape: 'coins' },
  silver_spoons: { shape: 'spoons' },
  old_tv: { shape: 'tv' },
  old_radio: { shape: 'radio' },
  circuit_board: { shape: 'board', board: '#3d5a3a' },
  military_board: { shape: 'board', board: '#2f4a2e' },
  old_fridge: { shape: 'fridge' },
  relay_silver: { shape: 'relay' },
  // Scrap reuses the cable 'bundle' / 'coil' pictures in rust and steel greys (no new drawing needed).
  scrap_rod: { shape: 'bundle', skin: '#6a675e', core: '#b8bcc0' },
  scrap_radiator: { shape: 'bundle', skin: '#55585a', core: '#b8bcc0' },
  scrap_rim: { shape: 'coil', skin: '#6a675e', core: '#b8bcc0' },
  scrap_beam: { shape: 'bundle', skin: '#b8662e', core: '#6a675e' },
};

// The backpack drawing: an army-surplus canvas sack.
export const PACK_COLOURS = {
  canvas: '#4a4f3f',   // guard-coat green canvas
  shade: '#2b2d27',
  strap: '#5a4632',    // plank-brown leather
  buckle: '#e0b25a',   // brass
  stitch: '#8a9174',
};
