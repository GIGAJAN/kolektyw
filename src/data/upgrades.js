// Station upgrades: prices and what each level changes. Balance here, no logic.
// levels[n] describes level n of that station. Level 1 is what you start with
// (its numbers come from src/data/cellar.js), so it has no price. To add level 3
// later, just append one more entry to `levels`; the shop and the code that
// reads `effects` pick it up (new visuals go in src/cellar/upgradeVisuals.js).
import { STOVE, BENCH } from './cellar.js';

export const UPGRADES = {
  stove: {
    name: 'Piec',
    levels: [
      null, // index 0 unused: levels start at 1
      {
        name: 'Rdzewiejąca beczka',
        effects: { burnSeconds: STOVE.burnSeconds, smokeFactor: 1 },
      },
      {
        name: 'Piec z cegły z kominem',
        price: 400, // roubles
        desc: 'Pali kable szybciej i kopci o połowę mniej (mniej podejrzeń sąsiadów).',
        // smokeFactor multiplies the smoke (Heat) a burn makes; used by the Heat meter.
        effects: { burnSeconds: 1.8, smokeFactor: 0.5 },
      },
    ],
  },
  strippingBench: {
    name: 'Stół do zdejmowania izolacji',
    levels: [
      null,
      {
        name: 'Nóż kuchenny',
        effects: { secondsPerCable: BENCH.secondsPerCable, secondsPerKg: BENCH.secondsPerKg, copperYield: 1 },
      },
      {
        name: 'Ręczna ściągaczka izolacji',
        price: 600,
        desc: 'Zdejmuje izolację prawie dwa razy szybciej i nie marnuje miedzi (+10% błyszczącej miedzi).',
        // copperYield multiplies the bright copper you get from a cable.
        effects: { secondsPerCable: 1.2, secondsPerKg: 0.25, copperYield: 1.1 },
      },
    ],
  },
};
