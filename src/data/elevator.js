// The game's goal (#66, #39): a space elevator built from scrap in the courtyard.
// Six stages; each needs metal from your storage (kg, ids from data/metals.js) and,
// for the launch, money ('money' = roubles). Metal you donate can't be sold any more:
// that is the "sell or build" choice. Balanced in #89; the final balance pass is #93.
// heat: how much Heat finishing the stage causes (building is loud; used once #65 is in).
//
// ---- How the numbers were chosen (details: docs/BALANCE.md, section "Elevator") ----
// Goal: the whole elevator takes about 40-60 in-game days. A raid takes one day, so
// days ~ raids. Estimated METAL per raid (bag ~80% full, from data/loot.js + items.js;
// the bag is 20 kg by bike, 40 kg Lada, 70 kg UAZ, see data/vehicles.js + player.js):
//
//   tier / vehicle         carried   copper  steel  aluminium  lead
//   1  kolkhoz, bicycle     16 kg     5.6     1.7     2.9      0.8
//   2-3 depot etc., Lada    32 kg    17       2.7     1.3      4
//   3-4 big sites, UAZ      56 kg    34       5       0.2      9
//
// Typical run: ~12 bicycle raids, ~18 Lada raids, ~20 UAZ raids = ~50 days. Over that
// you find roughly 1050 kg copper, 170 kg steel, 60 kg aluminium, 260 kg lead.
// Steel and aluminium are rare and nobody pays for steel, so most of it goes into the
// elevator (~55% of the steel, ~50% of the aluminium). Copper is the money metal: the
// elevator takes ~25% of it, so every kilo you donate is a kilo you didn't sell.
// Stage 5 (precious metals) needs Wave E's electronics (radar-base boards): no raid
// can give you gold or palladium before that, on purpose.
export const ELEVATOR_STAGES = [
  // ~day 20: steel only, bicycle + first Lada raids. Steel is worth 2 rub./kg, so no regret.
  { id: 'foundation', name: 'Fundament',            blurb: 'Stalowe szyny wbite w podwórko. Sąsiedzi pytają, co to będzie.',
    needs: { steel: 40 },                                    heat: 10 },
  // ~day 28: first real choice: aluminium sells for 25 rub./kg.
  { id: 'tower',      name: 'Wieża',                blurb: 'Kratownica z aluminium rośnie nad trzepakiem.',
    needs: { aluminium: 30, steel: 25 },                     heat: 15 },
  // ~day 36: copper starts to flow (Lada / UAZ). Costs ~5000 rub. of sales.
  { id: 'power',      name: 'Zasilanie',            blurb: 'Gruby kabel z podstacji i transformator na balkonie.',
    needs: { copper_burnt: 50, copper_bright: 30 },          heat: 15 },
  // ~day 45: the biggest copper bill (~9600 rub.) plus the last steel.
  { id: 'tether',     name: 'Lina',                 blurb: 'Miedziany warkocz znika we mgle. Nikt nie widzi, gdzie się kończy.',
    needs: { copper_bright: 120, steel: 30 },                heat: 20 },
  // ~day 52: ~35 000 rub. worth of precious metal, only from Wave E electronics.
  { id: 'control',    name: 'Sterowanie',           blurb: 'Złote styki z wojskowych płytek. Radar mruga do gwiazd.',
    needs: { silver: 1, gold: 0.05, palladium: 0.03 },       heat: 10 },
  // ~day 55: a pile of cash on top of upgrades (~10 000) and the UAZ (4 500).
  { id: 'launch',     name: 'Start',                blurb: 'Paliwo, odwaga i ostatnia butelka dla strażnika.',
    needs: { money: 20000 },                                 heat: 30 },
];
