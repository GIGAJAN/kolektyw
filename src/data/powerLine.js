// The old wooden power line that feeds the depot's transformer substation (src/raid/depotPowerLine.js).
// Route: down the east side of the yard, just outside the fence, from the north edge of the map;
// the last span crosses the fence and lands on the substation roof insulators.
export const POWER_LINE = {
  poles: [[61.5, 101], [61.5, 76], [61.5, 51], [61.5, 26], [61.5, 1]],   // [x, z], north to south
  poleH: 6.6,          // m, tip of the pole
  sagPerM: 0.024,      // how much a wire sags per metre of span
  guyLength: 3.4,      // m from the last pole to its concrete anchor
};
