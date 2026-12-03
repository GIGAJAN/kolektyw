// Tools you can own (state.tools, see src/raid/tools.js). Tunable numbers for
// how they gate the raid. Prices are in roubles.
export const TOOLS = {
  bolt_cutters: {
    name: 'Nożyce do prętów',
    price: 350,
    desc: 'Przecinają kłódki: zamknięte kraty i bramy przestają być przeszkodą.',
  },
  angle_grinder: {
    name: 'Szlifierka kątowa',
    price: 1200,
    desc: 'Bez niej nie ruszysz grubego kabla (8 kg i więcej). Piłuje głośno.',
  },
  insulated_gloves: {
    name: 'Rękawice izolacyjne',
    price: 500,
    desc: 'Pozwalają chwycić kabel pod napięciem bez porażenia.',
  },
  voltage_tester: {
    name: 'Próbnik napięcia',
    price: 450,
    desc: 'Pokazuje, które kable są pod napięciem, zanim ich dotkniesz.',
  },
};

export const TOOL_RULES = {
  thickCableKg: 8,      // a cable this heavy (or more) needs the angle grinder to pick up
  gateRange: 2.4,       // how close you must be to a locked gate to use it
  cutNoise: 1,          // size of the 'raid:noise' event for bolt cutters (the grinder uses 'grinder')
};

// One row per tool for shop screens (the cellar's upgrade shop renders these).
export const TOOL_SHOP_ROWS = Object.entries(TOOLS).map(([id, t]) => ({ id, ...t }));
