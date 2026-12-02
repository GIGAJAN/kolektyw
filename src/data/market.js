// Tunable numbers for the scrapyard's daily prices (see src/market/prices.js).
export const MARKET = {
  swing: 2,          // how big a day's jump is, times each metal's volatility (2 × 5% ≈ up to ±10%)
  pullToBase: 0.15,  // each day the price moves this share of the way back to its base price
  historyDays: 14,   // how many days the chart on the price board shows
};
