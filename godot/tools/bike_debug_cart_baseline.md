# The towed cart: which test rides ended blocked, before the towing fixes and now

Made with `godot/tools/bike_debug_cart.gd -- targets` (empty cart): every solid thing on the allotments is ridden at from
four sides, head-on and 0.55 m to the side (so that the bike passes and only the cart's corner meets it), W held for 6 s.
A ride "ended blocked" when the cart refused more than 30 ticks and the bike moved less than 0.5 m in the last second;
"only the cart" when the bike itself met no wall on that ride.

| | rides | ended blocked | of those, only the cart blocked |
|---|---|---|---|
| Then: commit `afdce4c2`, the last before the towing fixes of #1185 | 576 | 57 | 40 |
| Now: this branch at the commit that added this file | 572 | 6 | 3 |

Both columns come from today's tool: for "then" the tool was copied into a checkout of `afdce4c2` and run on that commit's
game code. To make the list again: run the line above here and there, keep the `RUN|` lines, compare by name, direction
ridden (x z) and offset. (Four rides fewer now: the tool leaves out a ride whose start is not free, and four by the guardhouse are left out
today: Desk 0 -1, DoorLeaf 0 1, FrontPost 0 1 at both offsets.)

| Thing | Ridden: x z, offset m | Then (`afdce4c2`) | Now |
|---|---|---|---|
| ElevatorSite/Colliders/Bench | 0 -1, 0.55 | BLOCKED, the bike too: it met Bench (161 ticks refused) | not blocked (went 12.52 m, 0 ticks refused) |
| ElevatorSite/Colliders/Board | 0 1, 0.00 | BLOCKED, the bike too: it met Board (120 ticks refused) | not blocked (went 7.75 m, 0 ticks refused) |
| ElevatorSite/Colliders/Heap | 0 1, 0.55 | BLOCKED, **only the cart** (329 ticks refused) | not blocked (went 14.55 m, 0 ticks refused) |
| Guardhouse/Desk | 0 1, 0.55 | BLOCKED, **only the cart** (185 ticks refused) | not blocked (went 5.29 m, 0 ticks refused) |
| Guardhouse/DoorLeaf | 0 1, 0.00 | BLOCKED, the bike too: it met Pole (319 ticks refused) | no ride (the start is not free) |
| Guardhouse/DoorLeaf | 1 0, 0.55 | BLOCKED, **only the cart** (87 ticks refused) | not blocked (went 19.25 m, 0 ticks refused) |
| Guardhouse/FrontPost | 0 1, 0.00 | BLOCKED, **only the cart** (336 ticks refused) | no ride (the start is not free) |
| Guardhouse/FrontPost | 0 1, 0.55 | BLOCKED, **only the cart** (326 ticks refused) | no ride (the start is not free) |
| Guardhouse/FrontWall | 1 0, 0.55 | BLOCKED, **only the cart** (172 ticks refused) | not blocked (went 6.35 m, 0 ticks refused) |
| Guardhouse/Rubble | -1 0, 0.00 | BLOCKED, **only the cart** (214 ticks refused) | BLOCKED, **only the cart** (205 ticks refused) |
| Guardhouse/Stool | 1 0, 0.55 | BLOCKED, **only the cart** (208 ticks refused) | BLOCKED, **only the cart** (210 ticks refused) |
| Radio/RadioSet/@Node3D@377/@StaticBody3D@384 | -1 0, 0.00 | BLOCKED, the bike too: it met Thing28_paleb (262 ticks refused) | not blocked (went 2.95 m, 0 ticks refused) |
| Radio/RadioSet/@Node3D@377/@StaticBody3D@384 | 0 -1, 0.00 | BLOCKED, the bike too: it met RightWall (162 ticks refused) | not blocked (went 13.05 m, 0 ticks refused) |
| Sheds/Bench/BackWall | 0 1, 0.55 | BLOCKED, the bike too: it met RightWall (155 ticks refused) | not blocked (went 15.36 m, 0 ticks refused) |
| Sheds/Bench/Bench | 0 -1, 0.55 | BLOCKED, the bike too: it met LeftWall (199 ticks refused) | not blocked (went 13.78 m, 0 ticks refused) |
| Sheds/Bench/Bench | 1 0, 0.55 | BLOCKED, the bike too: it met BackWall (138 ticks refused) | not blocked (went 14.10 m, 0 ticks refused) |
| Sheds/Bench/Crate | 1 0, 0.55 | BLOCKED, the bike too: it met BackWall (51 ticks refused) | not blocked (went 13.59 m, 0 ticks refused) |
| Sheds/Bench/LeftWall | 1 0, 0.55 | BLOCKED, the bike too: it met BackWall (144 ticks refused) | not blocked (went 13.58 m, 0 ticks refused) |
| Sheds/Bench/RightWall | -1 0, 0.55 | BLOCKED, **only the cart** (164 ticks refused) | not blocked (went 6.91 m, 0 ticks refused) |
| Sheds/Stove/AshBucket | -1 0, 0.55 | BLOCKED, **only the cart** (214 ticks refused) | not blocked (went 3.17 m, 0 ticks refused) |
| Sheds/Stove/Drum | -1 0, 0.00 | BLOCKED, **only the cart** (203 ticks refused) | not blocked (went 3.57 m, 0 ticks refused) |
| Sheds/Stove/FrontWall | 0 1, 0.00 | BLOCKED, **only the cart** (250 ticks refused) | not blocked (went 3.54 m, 0 ticks refused) |
| Sheds/Stove/RightWall | 0 1, 0.00 | BLOCKED, **only the cart** (243 ticks refused) | not blocked (went 3.28 m, 0 ticks refused) |
| Shelter/Bucket | 1 0, 0.00 | BLOCKED, **only the cart** (337 ticks refused) | no ride (the start is not free) |
| Shelter/Firewood | 1 0, 0.55 | BLOCKED, the bike too: it met Wardrobe (157 ticks refused) | not blocked (went 6.37 m, 0 ticks refused) |
| Shelter/Hearth | -1 0, 0.55 | BLOCKED, **only the cart** (82 ticks refused) | not blocked (went 16.57 m, 0 ticks refused) |
| Shelter/LeftWall | 0 1, 0.00 | BLOCKED, the bike too: it met LeftWall (117 ticks refused) | not blocked (went 11.46 m, 0 ticks refused) |
| Thing0_shed | 1 0, 0.00 | BLOCKED, **only the cart** (225 ticks refused) | not blocked (went 3.67 m, 0 ticks refused) |
| Thing0_shed | 1 0, 0.55 | BLOCKED, **only the cart** (228 ticks refused) | not blocked (went 7.42 m, 0 ticks refused) |
| Thing10_greenhouse | 0 -1, 0.55 | BLOCKED, the bike too: it met Thing37_frames (156 ticks refused) | BLOCKED, the bike too: it met Thing37_frames (139 ticks refused) |
| Thing10_greenhouse | 1 0, 0.00 | BLOCKED, **only the cart** (241 ticks refused) | not blocked (went 4.02 m, 0 ticks refused) |
| Thing15_block0 | -1 0, 0.00 | BLOCKED, **only the cart** (301 ticks refused) | not blocked (went 11.16 m, 0 ticks refused) |
| Thing15_block0 | -1 0, 0.55 | BLOCKED, **only the cart** (124 ticks refused) | not blocked (went 11.24 m, 0 ticks refused) |
| Thing15_block0 | 1 0, 0.00 | BLOCKED, **only the cart** (148 ticks refused) | not blocked (went 18.43 m, 0 ticks refused) |
| Thing15_block0 | 1 0, 0.55 | BLOCKED, **only the cart** (199 ticks refused) | not blocked (went 17.97 m, 3 ticks refused) |
| Thing16_block1 | -1 0, 0.00 | BLOCKED, **only the cart** (158 ticks refused) | not blocked (went 16.72 m, 0 ticks refused) |
| Thing16_block1 | -1 0, 0.55 | BLOCKED, **only the cart** (62 ticks refused) | not blocked (went 16.81 m, 0 ticks refused) |
| Thing16_block1 | 0 -1, 0.00 | BLOCKED, **only the cart** (307 ticks refused) | not blocked (went 18.17 m, 0 ticks refused) |
| Thing16_block1 | 0 1, 0.00 | BLOCKED, **only the cart** (157 ticks refused) | not blocked (went 18.43 m, 0 ticks refused) |
| Thing16_block1 | 1 0, 0.00 | BLOCKED, **only the cart** (301 ticks refused) | not blocked (went 18.24 m, 0 ticks refused) |
| Thing18_block0 | 0 -1, 0.00 | BLOCKED, **only the cart** (152 ticks refused) | not blocked (went 18.43 m, 0 ticks refused) |
| Thing18_block0 | 0 1, 0.00 | BLOCKED, **only the cart** (308 ticks refused) | not blocked (went 14.89 m, 0 ticks refused) |
| Thing23_treea | -1 0, 0.00 | BLOCKED, **only the cart** (224 ticks refused) | not blocked (went 3.61 m, 0 ticks refused) |
| Thing27_palea | 0 -1, 0.00 | BLOCKED, **only the cart** (159 ticks refused) | not blocked (went 14.29 m, 0 ticks refused) |
| Thing27_palea | 0 1, 0.00 | BLOCKED, **only the cart** (159 ticks refused) | not blocked (went 16.24 m, 0 ticks refused) |
| Thing27_palea | 1 0, 0.00 | BLOCKED, **only the cart** (164 ticks refused) | not blocked (went 7.14 m, 0 ticks refused) |
| Thing29_palea | 0 -1, 0.00 | BLOCKED, **only the cart** (292 ticks refused) | BLOCKED, **only the cart** (284 ticks refused) |
| Thing2_fence | -1 0, 0.55 | BLOCKED, **only the cart** (186 ticks refused) | not blocked (went 8.80 m, 0 ticks refused) |
| Thing33_barrow | 0 -1, 0.55 | BLOCKED, the bike too: it met Thing43_rubble (231 ticks refused) | not blocked (went 14.00 m, 0 ticks refused) |
| Thing36_scarecrow | 0 -1, 0.55 | BLOCKED, **only the cart** (274 ticks refused) | not blocked (went 9.70 m, 1 ticks refused) |
| Thing36_scarecrow | 1 0, 0.55 | BLOCKED, **only the cart** (254 ticks refused) | not blocked (went 17.67 m, 0 ticks refused) |
| Thing37_frames | 1 0, 0.55 | BLOCKED, **only the cart** (190 ticks refused) | not blocked (went 6.25 m, 0 ticks refused) |
| Thing40_trunk | -1 0, 0.00 | BLOCKED, the bike too: it met Thing40_trunk (143 ticks refused) | BLOCKED, the bike too: it met Thing40_trunk (143 ticks refused) |
| Thing40_trunk | 0 -1, 0.00 | BLOCKED, the bike too: it met Thing41_stump (133 ticks refused) | BLOCKED, the bike too: it met Thing41_stump (150 ticks refused) |
| Thing40_trunk | 1 0, 0.00 | BLOCKED, the bike too: it met Thing40_trunk (141 ticks refused) | not blocked (went 7.17 m, 0 ticks refused) |
| Thing45_tyrea | -1 0, 0.00 | BLOCKED, **only the cart** (261 ticks refused) | not blocked (went 3.54 m, 0 ticks refused) |
| Thing6_ | 1 0, 0.55 | BLOCKED, **only the cart** (184 ticks refused) | not blocked (went 10.90 m, 0 ticks refused) |
