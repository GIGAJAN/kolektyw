// Tunable numbers for the scrap cart (src/raid/scrapCart.js, bought in the cellar shop, tools.js).
export const SCRAP_CART = {
  capacityKg: 150,     // what fits on the cart (the bag is separate)
  nearM: 3.5,          // within this distance of you, picked-up scrap goes onto the cart first
  carHomeM: 8,         // at the car this close (or being pushed) its load comes home with you
  pushSpeedMul: 0.6,   // your walk speed while pushing
  offsetM: 1.1,        // how far in front of you the cart sits while pushing
  grabM: 2.5,          // how close you must be (and look at it) to grab it
  parkOffsetM: 2.5,    // where it stands beside the car at the start of a raid
  width: 0.7,          // footprint used for wall collisions (metres)
  length: 1.2,
  height: 0.9,
  lift: 0.15,          // footprint starts this far off the ground so kerbs don't block it
  kgPerBox: 30,        // one dark steel box on the bed per this many kg (max 5)
  maxBoxes: 5,
};
