// Special orders from the scrapyard owner + reputation (#89). Logic: src/market/orders.js.
// Reputation is 0..100. It gives a small permanent price bonus at the official scrapyard,
// a second order slot, and unlocks the bigger templates (minRep).
export const ORDERS = {
  maxRep: 100,
  priceBonusPerPoint: 0.0008, // reputation 100 = +8% on every sale at the scrapyard
  kgGrowthPerPoint: 0.01,     // orders ask for more kg as you grow: reputation 100 = twice as much
  offersPerDay: 2,            // how many orders the owner offers on a new day
  // How many orders you can carry at once, by reputation (the last row you qualify for counts).
  slots: [{ minRep: 0, n: 1 }, { minRep: 20, n: 2 }],
  // Each template: what, how much (kg range), days to deliver, reward = board price x mult,
  // rep = reputation gained on delivery, lose = reputation lost when you miss the deadline.
  // Metals here must be ones a raid can actually give you.
  templates: [
    { id: 'rebar',   weight: 3, minRep: 0,  metal: 'steel',         kg: [10, 20], days: [4, 6], mult: 3,   rep: 4, lose: 4,
      line: 'Płot się sypie, potrzebuję stali na pręty. Płacę potrójnie, bo nikt nie chce jej dźwigać.' },
    { id: 'pots',    weight: 3, minRep: 0,  metal: 'aluminium',     kg: [8, 15],  days: [4, 6], mult: 1.8,  rep: 5, lose: 5,
      line: 'Stołówka zamawia garnki. Aluminium, byle szybko. Płacę podwójnie.' },
    { id: 'sinkers', weight: 2, minRep: 0,  metal: 'lead',          kg: [10, 20], days: [4, 7], mult: 2,   rep: 4, lose: 4,
      line: 'Wędkarze z kółka chcą ciężarków. Ołów, każdy kilogram, i to bez pytań o pochodzenie.' },
    { id: 'burnt',   weight: 3, minRep: 0,  metal: 'copper_burnt',  kg: [8, 15],  days: [4, 6], mult: 1.4, rep: 5, lose: 5,
      line: 'Szwagier remontuje transformator i nie ma czym. Miedź opalona wystarczy.' },
    { id: 'bright',  weight: 3, minRep: 20, metal: 'copper_bright', kg: [15, 30], days: [5, 8], mult: 1.4,  rep: 7, lose: 7,
      line: 'Pan z huty chce czystą, błyszczącą miedź. Dla niego to "materiał na pamiątki".' },
    { id: 'girders', weight: 2, minRep: 30, metal: 'steel',         kg: [30, 50], days: [6, 9], mult: 3,   rep: 8, lose: 8,
      line: 'Budowa za torami potrzebuje stali. Dużo. Dobrze płacą, nie wiadomo komu.' },
    { id: 'foil',    weight: 2, minRep: 40, metal: 'aluminium',     kg: [20, 30], days: [6, 9], mult: 1.8, rep: 9, lose: 9,
      line: 'Fabryka puszek się rozkręca. Aluminium w większej partii, zapłacę ponad stawkę.' },
    { id: 'big',     weight: 2, minRep: 50, metal: 'copper_bright', kg: [40, 70], days: [7, 10], mult: 1.5, rep: 12, lose: 12,
      line: 'Duży odbiorca. Powiem tylko tyle: nie pytaj, po co mu tyle miedzi.' },
  ],
};

// Volumes (0..1) of the three order sounds (src/market/orderSounds.js). Quiet on purpose.
export const ORDER_SOUNDS = { accepted: 0.5, delivered: 0.5, missed: 0.6 };
