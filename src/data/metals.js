// Everything the scrapyard buys, with today's starting price per kg (roubles).
// Prices are placeholders for balancing: a little precious metal is worth a lot of copper.
//
// volatility = how much the price can jump in one day (0.05 = up to about ±5%).
// Used later by the fluctuating prices task (#16).
//
// Raw scrap (items of kind 'scrap') is NOT here on purpose: it would show up on the price board.
// Its price per kg is SCRAP.pricePerKg in scrap.js (1.5, a bit under steel's 2).
export const METALS = {
  steel:         { name: 'Stal',            pricePerKg: 2,      volatility: 0.02 },
  aluminium:     { name: 'Aluminium',       pricePerKg: 14,     volatility: 0.05 },
  lead:          { name: 'Ołów',            pricePerKg: 8,      volatility: 0.02 },
  brass:         { name: 'Mosiądz',         pricePerKg: 22,     volatility: 0.05 },
  copper_burnt:  { name: 'Miedź opalona',   pricePerKg: 30,     volatility: 0.05 },
  copper_bright: { name: 'Miedź błyszcząca', pricePerKg: 42,    volatility: 0.05 },
  silver:        { name: 'Srebro',          pricePerKg: 6000,   volatility: 0.10 },
  gold:          { name: 'Złoto',           pricePerKg: 400000, volatility: 0.10 },
  palladium:     { name: 'Pallad',          pricePerKg: 300000, volatility: 0.15 },
  platinum:      { name: 'Platyna',         pricePerKg: 250000, volatility: 0.10 },
  // Smelted at the level-3 stove (#90): clean ingots pay more than bright copper.
  copper_ingot:  { name: 'Sztaby miedzi',   pricePerKg: 55,    volatility: 0.05 },
};
