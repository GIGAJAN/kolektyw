// Tunable numbers of the depot's administration office (src/raid/depotOffice*.js).
// Local frame: x across (9 m), z along (14 m), the entrance in the +z wall; y up.
export const OFFICE = {
  // Centre on the ground: the north-east corner of the goods yard, on the road side (fence x 7.5..58, z -58..8),
  // 2.9 m from the east fence and 3 m from the guards' north lane (z 5.5) and south lane (z -9.5).
  at: { x: 47.8, z: -2.0 },
  // Turned a quarter turn (-90 degrees about y) so the entrance, the local +z wall, faces west towards the goods shed;
  // the fire-escape ladder (local +x) then climbs the north wall and the substation's cable box is on the south wall.
  turn: -Math.PI / 2,
  W: 9, D: 14,               // outside size (widened so the player (radius 0.35) moves freely: 1.2 m aisles, 1.2 m doors)
  T: 0.3,                    // outer wall thickness
  P: 0.12,                   // partition thickness
  F1: 0.3,                   // ground-floor level (a raised plinth, like real Soviet buildings)
  STOREY: 3.0,               // clear height of each floor
  SLAB: 0.3,                 // the floor between the storeys
  ROOF_T: 0.2,               // roof slab
  PARAPET: 0.5,              // the low wall round the flat roof
  LAMPERIA: 1.4,             // height of the green painted lower wall
  STAIR_RISE: 0.3,           // 11 steps of 0.3 m: less than PLAYER.stepHeight, so you simply walk up
  STAIR_RUN: 0.29,
};

// The sodium lamp over the entrance. A fake: one real light more would make every shader in
// the depot slower, so it is a glowing bowl, a halo and orange pools on the wall and the ground.
export const OFFICE_LAMP = {
  glow: 0xffb86a,            // the same orange-yellow as the shed's lamp
  warm: 0x8a4a35,            // dull pink when it warms back up
  halo: 0.9,                 // size of the halo round the bowl (m)
  poolRadius: 3.4,           // m: orange pool on the ground in front of the door
  poolOpacity: 0.34,
  wallOpacity: 0.3,
  stutterEvery: [7, 18],     // s of steady light between hiccups
  stutterFor: [0.4, 1.2],
};
