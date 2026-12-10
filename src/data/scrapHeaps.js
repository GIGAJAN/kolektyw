// Steel scrap heaps in the depot yard (#338). The heaps themselves are the rusty piles from depotJunk.js;
// each raid a few of the spots below are "full" (hold F to pull a piece out), the rest are just decoration.
// What a piece is worth, weighs and how fast / how loud it comes out: items.js and scrap.js.
export const SCRAP_HEAPS = {
  fullMin: 3, fullMax: 6,      // how many heaps are full each raid
  piecesMin: 1, piecesMax: 3,  // pieces in one full heap
  // chance weights per piece: loose rods and rims are common, the beam (needs a tool) is rare
  weights: { scrap_rod: 5, scrap_rim: 4, scrap_radiator: 3, scrap_beam: 2 },
  range: 2.8,                  // m: how far away you can work on a heap (wider than a cable: the heap is big)
  noiseEvery: 1,               // s between clangs while a piece is being pulled out
  rad: 1.6,                    // m: size of a heap
  // Where heaps may lie: [x, z, turn]. Open ground in the works yard, the warehouse yard and the graveyard.
  spots: [
    [-62, 29, 0.4], [-36, 27, 2.1], [-44, 49, 1.2], [-88, 44, 0.8], [-62, 76, 2.6], [-34, 94, 0.2],
    [30, 42, 1.9], [52, 46, 0.6], [66, 62, 2.9], [31, 66, 1.4], [28, 100, 2.2], [62, 104, 0.9],
  ],
};
