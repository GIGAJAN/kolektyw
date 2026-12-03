// Tunables for world time, the calendar and the weather (src/world/).
export const TIME = {
  // Day 1 of a new game. A made-up post-Soviet republic, late autumn 1997 (docs/GAME_DESIGN.md).
  startDate: { year: 1997, month: 10, day: 14 },
  startMinutes: 18 * 60, // a new game starts at 18:00 (minutes after midnight)
  // How fast the world clock runs while you play: game minutes per real second.
  // 0.75 = the old raid pace (20:00 to 23:00 in four real minutes); a full day is 32 real minutes.
  minutesPerSecond: 0.75,
  // Sunrise / sunset (minutes after midnight) per month, roughly central Europe at 52°N.
  sun: [
    [7 * 60 + 40, 15 * 60 + 50], [7 * 60 + 5, 16 * 60 + 45], [6 * 60 + 5, 17 * 60 + 40], [5 * 60 + 0, 19 * 60 + 30],
    [4 * 60 + 5, 20 * 60 + 20], [3 * 60 + 35, 21 * 60 + 0], [3 * 60 + 55, 20 * 60 + 50], [4 * 60 + 45, 19 * 60 + 55],
    [5 * 60 + 35, 18 * 60 + 45], [6 * 60 + 25, 17 * 60 + 35], [6 * 60 + 25, 15 * 60 + 40], [7 * 60 + 25, 15 * 60 + 20],
  ],
  twilight: 45, // minutes of dusk / dawn light around sunset / sunrise
};

// The weather (src/world/weather.js). One kind per day that follows yesterday's
// (a Markov chain), blended into the next day over the evening, plus a temperature.
export const WEATHER = {
  kinds: ['clear', 'cloudy', 'overcast', 'drizzle', 'rain', 'fog'],
  // Chance of tomorrow's kind given today's (each row is weights, same order as kinds).
  next: {
    clear:    [4, 3, 1, 0.5, 0.3, 1],
    cloudy:   [2, 3, 2.5, 1, 0.7, 0.8],
    overcast: [0.8, 2, 3, 2, 1.5, 1],
    drizzle:  [0.5, 1.5, 2.5, 2, 1.5, 1],
    rain:     [0.6, 1.5, 2.5, 1.5, 2, 0.6],
    fog:      [1.5, 2, 2, 1, 0.5, 1.5],
  },
  // How each kind looks and feels: cloud cover, rain, extra fog, wind (all 0..1).
  look: {
    clear:    { cloud: 0.1, rain: 0, fog: 0, wind: 0.2 },
    cloudy:   { cloud: 0.5, rain: 0, fog: 0.05, wind: 0.35 },
    overcast: { cloud: 0.9, rain: 0, fog: 0.15, wind: 0.4 },
    drizzle:  { cloud: 0.95, rain: 0.35, fog: 0.25, wind: 0.3 },
    rain:     { cloud: 1, rain: 0.85, fog: 0.2, wind: 0.6 },
    fog:      { cloud: 0.7, rain: 0, fog: 0.8, wind: 0.05 },
  },
  // Mean day temperature (°C) per month, and how much a day can wander from it.
  monthTemp: [-3, -2, 2, 8, 14, 17, 19, 18, 13, 8, 3, -1],
  tempSpread: 4,
  nightCooler: 5,        // nights are this much colder than the day mean
  forecastWrong: 0.2,    // chance the radio's forecast for tomorrow is off by one kind
};
