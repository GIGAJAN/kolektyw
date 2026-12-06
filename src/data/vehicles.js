// Vehicles in the garage: price, how much extra you can carry on a raid, and
// the highest location tier you can reach (see `tier` in src/raid/locations.js).
// Balance here, no logic. Order matters: cheapest first.
export const VEHICLES = {
  bicycle: {
    name: 'Rower',
    icon: '🚲',
    desc: 'Stary rower z bagażnikiem. Dojedziesz na najbliższe wyprawy.',
    price: 0, // you start with it
    bonusKg: 0, // added to PLAYER.bagCapacityKg
    carriesHeavy: false, // can't haul pieces marked `heavy` in items.js (#304)
    maxTier: 1,
    speedKmh: 14, // travel speed (src/data/raid.js TRAVEL)
  },
  lada: {
    name: 'Łada 2105',
    icon: '🚗',
    desc: 'Rdzewiejąca, ale jedzie. Większy bagażnik i dalsze wyprawy.',
    price: 2000, // roubles
    bonusKg: 20,
    carriesHeavy: true,
    maxTier: 3,
    speedKmh: 55,
  },
  uaz: {
    name: 'Furgon UAZ',
    icon: '🚐',
    desc: 'Wojskowa buda na kołach. Zabierzesz prawie wszystko.',
    price: 8000,
    bonusKg: 50,
    carriesHeavy: true,
    maxTier: 4,
    speedKmh: 45, // slower on the road, but it gets through anywhere
  },
};
export const START_VEHICLE = 'bicycle';
