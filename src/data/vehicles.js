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
    maxTier: 1,
  },
  lada: {
    name: 'Łada 2105',
    icon: '🚗',
    desc: 'Rdzewiejąca, ale jedzie. Większy bagażnik i dalsze wyprawy.',
    price: 1500, // roubles
    bonusKg: 20,
    maxTier: 3,
  },
  uaz: {
    name: 'Furgon UAZ',
    icon: '🚐',
    desc: 'Wojskowa buda na kołach. Zabierzesz prawie wszystko.',
    price: 4500,
    bonusKg: 50,
    maxTier: 4,
  },
};
export const START_VEHICLE = 'bicycle';
