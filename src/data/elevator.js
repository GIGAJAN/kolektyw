// The game's goal (#66, #39): a space elevator built from scrap in the courtyard.
// Six stages; each needs metal from your storage (kg, ids from data/metals.js) and,
// for the launch, money ('money' = roubles). Metal you donate can't be sold any more:
// that is the "sell or build" choice. The amounts are FIRST GUESSES: the Trader's
// elevator economy (#89) and the balance pass (#93) tune them.
// heat: how much Heat finishing the stage causes (building is loud; used once #65 is in).
export const ELEVATOR_STAGES = [
  { id: 'foundation', name: 'Fundament',            blurb: 'Stalowe szyny wbite w podwórko. Sąsiedzi pytają, co to będzie.',
    needs: { steel: 300 },                                   heat: 10 },
  { id: 'tower',      name: 'Wieża',                blurb: 'Kratownica z aluminium rośnie nad trzepakiem.',
    needs: { aluminium: 120, steel: 150 },                   heat: 15 },
  { id: 'power',      name: 'Zasilanie',            blurb: 'Gruby kabel z podstacji i transformator na balkonie.',
    needs: { copper_burnt: 60, copper_bright: 40 },          heat: 15 },
  { id: 'tether',     name: 'Lina',                 blurb: 'Miedziany warkocz znika we mgle. Nikt nie widzi, gdzie się kończy.',
    needs: { copper_bright: 150, steel: 100 },               heat: 20 },
  { id: 'control',    name: 'Sterowanie',           blurb: 'Złote styki z wojskowych płytek. Radar mruga do gwiazd.',
    needs: { silver: 1, gold: 0.05, palladium: 0.03 },       heat: 10 },
  { id: 'launch',     name: 'Start',                blurb: 'Paliwo, odwaga i ostatnia butelka dla strażnika.',
    needs: { money: 20000 },                                 heat: 30 },
];
