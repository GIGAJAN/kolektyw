// The game's goal (#66, #39): a space elevator built from scrap in the courtyard.
// Six stages; each needs metal from your storage (kg, ids from data/metals.js) and,
// for the launch, money ('money' = roubles). Metal you donate can't be sold any more:
// that is the "sell or build" choice. Balanced in #89, tuned in #93.
// heat: how much Heat finishing the stage causes (building is loud; used once #65 is in).
//
// ---- How the numbers were chosen (details: docs/BALANCE.md, sections "Balance pass" and "Elevator") ----
// Goal: the whole elevator takes about 40-60 in-game days (the simulation in tools/balance/sim.py
// says about day 53, 10%-90% of runs between day 49 and 58). A raid takes one day.
// Steel and aluminium are rare (only motor windings, lead cable, TVs and fridges hold steel) and
// nobody pays for them, so the elevator takes most of what you find. Copper is the money metal:
// every kilo you donate is a kilo you didn't sell. Stage 5 (precious metals) comes mostly from
// the radar base boards (about 3-4 raids there); no other place gives enough gold or palladium.
export const ELEVATOR_STAGES = [
  // ~day 34: steel only (panel-block TVs and fridges, motor windings). Steel is worth 2 rub./kg, so no regret.
  { id: 'foundation', name: 'Fundament',            blurb: 'Stalowe szyny wbite w podwórko. Sąsiedzi pytają, co to będzie.',
    needs: { steel: 50 },                                    heat: 10 },
  // ~day 39: first real choice: aluminium sells for 14 rub./kg.
  { id: 'tower',      name: 'Wieża',                blurb: 'Kratownica z aluminium rośnie nad trzepakiem.',
    needs: { aluminium: 35, steel: 30 },                     heat: 15 },
  // ~day 41: copper (depot, phone exchange). Costs ~2400 rub. of sales.
  { id: 'power',      name: 'Zasilanie',            blurb: 'Gruby kabel z podstacji i transformator na balkonie.',
    needs: { copper_burnt: 50, copper_bright: 30 },          heat: 15 },
  // ~day 50: the biggest copper bill (~6300 rub.) plus the last steel.
  { id: 'tether',     name: 'Lina',                 blurb: 'Miedziany warkocz znika we mgle. Nikt nie widzi, gdzie się kończy.',
    needs: { copper_bright: 150, steel: 40 },                heat: 20 },
  // ~day 50: ~10 000 rub. worth of precious metal, mostly from radar-base boards.
  { id: 'control',    name: 'Sterowanie',           blurb: 'Złote styki z wojskowych płytek. Radar mruga do gwiazd.',
    needs: { silver: 0.4, gold: 0.015, palladium: 0.01 },       heat: 10 },
  // ~day 53: a pile of cash on top of upgrades (~14 000) and the UAZ (8 000).
  { id: 'launch',     name: 'Start',                blurb: 'Paliwo, odwaga i ostatnia butelka dla strażnika.',
    needs: { money: 25000 },                                 heat: 30 },
];
