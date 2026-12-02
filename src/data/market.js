// Tunable numbers for the scrapyard's daily prices (see src/market/prices.js).
export const MARKET = {
  swing: 2,          // how big a day's jump is, times each metal's volatility (2 × 5% ≈ up to ±10%)
  pullToBase: 0.15,  // each day the price moves this share of the way back to its base price
  historyDays: 14,   // how many days the chart on the price board shows
};

// Precious metals (#36): shown and sold in grams in their own section at the scrapyard.
// Limited demand (GAME_DESIGN section 7): selling a lot at once pushes the price down.
// Selling g grams in one go pays like the price sliding down smoothly, ending at
// price * e^(-g / depth). Example, gold with depth 150 g: selling 50 g ends 28% lower
// (you got about 14% less than the board on average). The price then recovers over a few days.
export const PRECIOUS = {
  metals: ['silver', 'gold', 'palladium', 'platinum'],
  depthGrams: { silver: 3000, gold: 250, palladium: 200, platinum: 250 },
  quickSellGrams: 10, // the "sell 10 g" button
};
