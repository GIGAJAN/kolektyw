// Station upgrades: prices and what each level changes. Balance here, no logic.
// levels[n] describes level n of that station. Level 1 is what you start with
// (its numbers come from src/data/cellar.js), so it has no price. To add level 3
// later, just append one more entry to `levels`; the shop and the code that
// reads `effects` pick it up (new visuals go in src/cellar/upgradeVisuals.js).
import { STOVE } from './cellar.js';
import { DISMANTLING } from './minigames.js';
import { SCRAP } from './scrap.js';

// Smelting (stove level 3): copper in the cellar becomes copper_ingot (data/metals.js).
// keepBright / keepBurnt = share of the weight you get as ingots (burnt copper carries more dirt).
const SMELT_POWERED = { seconds: 5, keepBright: 0.95, keepBurnt: 0.8, heat: 3 };
const SMELT_UNPOWERED = { seconds: 11, keepBright: 0.85, keepBurnt: 0.7, heat: 5 };

// The torch and anvil (#341): steel scrap in the cellar becomes steel. yield = share of the scrap's weight
// that ends up as steel (the base numbers are SCRAP in scrap.js), seconds = base + perKg, heatPerKg = Heat
// per kg of scrap worked (before the smokeFactor). Without generator power (the cutting disc) it is slower and loses more.
const SCRAP_L1 = { yield: SCRAP.yield, seconds: 4, secondsPerKg: 0.1, heatPerKg: 0.4, smokeFactor: 1 };
const SCRAP_L1_UNPOWERED = { ...SCRAP_L1, yield: 0.78, seconds: 8, secondsPerKg: 0.25 };
const SCRAP_L2 = { yield: SCRAP.yieldUpgraded, seconds: 3, secondsPerKg: 0.08, heatPerKg: 0.4, smokeFactor: 0.5 };
const SCRAP_L2_UNPOWERED = { ...SCRAP_L2, yield: SCRAP.yield, seconds: 7, secondsPerKg: 0.2 };

// Hand tools you get without power, reused as the "no fuel" fallback of the level-3 machines.
const STRIPPER_BY_HAND = { copperYield: 1.1, minigame: { bandMult: 1.4, speedMult: 1.3 } };
const BENCH_SOLDERING = { yieldMult: 0.93, minigame: { zoneMult: 1.25, heatMult: 1.15 } };

// The chemical lab (#35): yieldMult = share of the metal you get out on a right recipe, fumeMult scales the
// Heat a ruined bath makes, tolMult widens the recipe's temperature and time tolerance (better thermometer).
const LAB_GLASS = { yieldMult: 0.95, fumeMult: 0.6, tolMult: 1.25 };

// The generator (#90): fuel in litres lives in state.fuel. Every use of an electric
// station burns some (fuelPerUse on its level, times the generator's burnMult).
// With an empty tank (or no generator) electric stations fall back to their `unpowered` effects.
export const FUEL = {
  canisterLitres: 5,
  canisterPrice: 60, // roubles
};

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
        price: 600, // roubles
        desc: 'Pali kable szybciej i kopci o połowę mniej (mniej podejrzeń sąsiadów).',
        // smokeFactor multiplies the smoke (Heat) a burn makes; used by the Heat meter.
        effects: { burnSeconds: 1.8, smokeFactor: 0.5 },
      },
      {
        name: 'Piec hutniczy (przetop na sztaby)',
        price: 2500,
        desc: 'Pali jeszcze szybciej i kopci mniej. Do tego przetapia miedź na sztaby, które kosztują więcej (tygiel obok pieca). Potrzebuje prądu z generatora.',
        // smelt: seconds = how long a melt takes, keep = share of each copper that ends up in ingots.
        effects: { burnSeconds: 1.3, smokeFactor: 0.4, smelt: SMELT_POWERED },
        // Electric part (the induction coil): without fuel in the generator the melt is slow and lossy.
        electric: { fuelPerUse: 1, unpowered: { burnSeconds: 1.3, smokeFactor: 0.4, smelt: SMELT_UNPOWERED } },
      },
    ],
  },
  strippingBench: {
    name: 'Stół do zdejmowania izolacji',
    levels: [
      null,
      {
        name: 'Nóż kuchenny',
        // minigame: bandMult widens the good-depth band, speedMult speeds up the knife (stripping minigame).
        effects: { copperYield: 1, minigame: { bandMult: 1, speedMult: 1 } },
      },
      {
        name: 'Ręczna ściągaczka izolacji',
        price: 1000,
        desc: 'Łatwiej utrzymać głębokość cięcia (szerszy pas, szybszy nóż) i nie marnuje miedzi (+10% błyszczącej miedzi).',
        // copperYield multiplies the bright copper you get from a cable.
        effects: STRIPPER_BY_HAND,
      },
      {
        name: 'Maszyna do zdejmowania izolacji (silnik)',
        price: 2500,
        desc: 'Silnik sam prowadzi nóż: pas dobrej głębokości jest dużo szerszy i nóż jedzie szybciej, ale tnie z małą stratą (-5% miedzi). Potrzebuje prądu z generatora, bez paliwa działa jak ściągaczka.',
        effects: { copperYield: 0.95, minigame: { bandMult: 2.2, speedMult: 1.6 } },
        electric: { fuelPerUse: 0.4, unpowered: STRIPPER_BY_HAND },
      },
    ],
  },
  // The workbench (#34) opens the dismantling minigame; src/minigames/dismantling.js reads yieldMult
  // (share of the metal you get out) and minigame.zoneMult / heatMult (wider green zone, slower heating = easier).
  electronicsBench: {
    name: 'Stół do elektroniki',
    levels: [
      null,
      {
        name: 'Śrubokręt',
        effects: { yieldMult: DISMANTLING.baseYieldMult, minigame: { zoneMult: 1, heatMult: 1 } },
      },
      {
        name: 'Lutownica i lupa',
        price: 1000,
        desc: 'Lutownica trzyma temperaturę: szersza zielona strefa przy wylutowywaniu i mniej metalu ginie (93% zamiast 85%).',
        effects: BENCH_SOLDERING,
      },
      {
        name: 'Pełny stół naprawczy',
        price: 2500,
        desc: 'Stacja lutownicza z regulacją i lampą: najszersza strefa, wolniejsze nagrzewanie i brak strat metalu. Potrzebuje prądu z generatora, bez paliwa działa jak lutownica.',
        effects: { yieldMult: 1, minigame: { zoneMult: 1.5, heatMult: 1.3 } },
        electric: { fuelPerUse: 0.3, unpowered: BENCH_SOLDERING },
      },
    ],
  },
  // Level 0 = you don't own one. burnMult multiplies the fuel an electric station burns.
  generator: {
    name: 'Generator',
    levels: [
      { name: 'Brak', effects: { tank: 0, burnMult: 1 } },
      {
        name: 'Agregat benzynowy',
        price: 1200,
        desc: 'Zasila maszyny elektryczne (poz. 3 pieca, stołu do izolacji i do elektroniki oraz dygestorium). Zbiornik 10 l, pali paliwo przy każdej pracy. Paliwo kupisz niżej.',
        effects: { tank: 10, burnMult: 1 },
      },
      {
        name: 'Agregat diesla',
        price: 2200,
        desc: 'Większy zbiornik (25 l) i oszczędniejszy: pali o 40% mniej paliwa na jedną pracę.',
        effects: { tank: 25, burnMult: 0.6 },
      },
    ],
  },
  scrapStation: {
    name: 'Palnik i kowadło',
    levels: [
      null,
      {
        name: 'Palnik gazowy i kowadło',
        effects: SCRAP_L1,
        electric: { fuelPerUse: 0.5, unpowered: SCRAP_L1_UNPOWERED },
      },
      {
        name: 'Palnik z okapem i szlifierką',
        price: 1500,
        desc: 'Okap wyciąga dym (o połowę mniej Heat), szlifierka tnie szybciej, a ze złomu wychodzi 92% stali zamiast 85%. Bez prądu z generatora działa wolniej i traci więcej.',
        effects: SCRAP_L2,
        electric: { fuelPerUse: 0.5, unpowered: SCRAP_L2_UNPOWERED },
      },
    ],
  },
  chemLab: {
    name: 'Laboratorium chemiczne',
    levels: [
      null,
      {
        name: 'Plastikowe miski',
        effects: { yieldMult: 0.8, fumeMult: 1, tolMult: 1 },
      },
      {
        name: 'Szklany zestaw laboratoryjny',
        price: 1100,
        desc: 'Szklane kolby i dobry termometr: szersze tolerancje temperatury i czasu, mniej strat metalu (95%) i o 40% mniej oparów.',
        effects: LAB_GLASS,
      },
      {
        name: 'Dygestorium (wyciąg oparów)',
        price: 2800,
        desc: 'Szafa z wyciągiem: prawie żadnych oparów (Heat), najszersze tolerancje i metal z nadwyżką (110%). Potrzebuje prądu z generatora, bez paliwa wyciąg stoi i działa jak szklany zestaw.',
        effects: { yieldMult: 1.1, fumeMult: 0.1, tolMult: 1.5 },
        electric: { fuelPerUse: 0.5, unpowered: LAB_GLASS },
      },
    ],
  },
};
