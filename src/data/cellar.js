// Tunable numbers for the cellar stations.
export const STOVE = {
  burnSeconds: 3, // how long burning a load of cable takes
};

export const BENCH = {
  secondsPerCable: 2,    // stripping one cable takes this long...
  secondsPerKg: 0.4,     // ...plus this much for every kg it weighs (thick cable is slow)
};

// Heat: smoke from burning makes the neighbours suspicious (see src/cellar/heat.js).
export const HEAT = {
  perKgPlastic: 6,    // burning 1 kg of insulation adds this much Heat (out of 100)
  dailyCooldown: 15,  // every new day it drops by this much
};
