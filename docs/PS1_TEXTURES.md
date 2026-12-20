# PS1 texture pack (#472)

A library of small, dirty, post-Soviet textures for building maps, drawn by code in the PS1 look: 64 or 128 px, sharp pixels (nearest filter), at most 16 colours each, every pixel exactly one colour of `godot/scripts/palette.gd`, a light ordered dither, no normal maps. Each one tiles without a seam and is mapped in world space (triplanar), so a wall needs no UVs and a big wall does not stretch. Existing maps and materials are untouched: the pack is separate, and maps move to it one at a time.

Picture of all of them: `docs/img/ps1_pack.png` (each tiled 2x2, name and size under it).

## Stage 1: walls and roofs (13)

| Name | What for | Metres per tile | px |
|---|---|---|---|
| `brick_red_sooty` | red brick wall, soot blotches, chipped bricks | 1.04 | 128 |
| `brick_silicate` | pale cream-grey silicate brick, water streaks | 1.04 | 128 |
| `plaster_white_peeling` | whitewash peeling off to red brick, damp stains | 2.0 | 128 |
| `plaster_grey_cracked` | grey cement render: cracks, patches, rain streaks | 2.0 | 128 |
| `lamperia` | oil-green lower wall, dark stripe at 1.5 m, pale distemper above | 3.0 | 128 |
| `panel_wall` | great-panel (wielka płyta) concrete, sealed seams on the tile edges, rust streaks | 3.0 | 128 |
| `fence_concrete_rhombus` | concrete fence panels with a rhombus lattice, moss | 2.0 | 128 |
| `tiles_15` | 15 cm kitchen / bathroom tiles, dirty grout, cracked and missing ones | 0.6 | 64 |
| `wallpaper_faded` | faded yellowed wallpaper, damp stain, torn seam | 0.5 | 64 |
| `boazeria` | varnished pine boards (about 10 cm), vertical | 1.0 | 64 |
| `roofing_felt` | tar roofing felt, lap seams every 1 m, blisters, gravel, moss | 2.0 | 64 |
| `eternit_corrugated` | grey fibre-cement corrugated roof, 6 waves per tile, moss and lichen | 1.06 | 128 |
| `tin_corrugated_rust` | rusty corrugated tin over faded green paint, 10 waves per tile | 0.76 | 64 |

## Stage 2: metal, windows, floors (12)

| Name | What for | Metres per tile | px |
|---|---|---|---|
| `steel_door_green` | green-painted steel door sheet, chipped to primer and rust, rivet seams | 1.5 | 128 |
| `sheet_rust` | flat rusty steel sheet, streaks, pits, bare scrapes | 1.0 | 64 |
| `sheet_checker` | tread plate (riflowana), worn shiny ridges, dirt in grooves | 0.5 | 64 |
| `sheet_galvanized` | galvanised sheet (ocynkowana), spangles, white oxide, rust spots | 0.8 | 64 |
| `window_steel_grid` | industrial steel window, 4x4 opaque dirty panes, some broken or boarded | 1.2 | 128 |
| `glass_block` | glass blocks (luksfery), 4x4 blocks of 20 cm, wavy greenish glass | 0.8 | 64 |
| `concrete_oil` | concrete floor, 1 m slabs with joints, oil stains, cracks | 2.0 | 128 |
| `concrete_floor_dirty` | dirty dark poured concrete, ONE slab, no joints or tiles: soft oil stains and drips, dust blotches, wheel tracks, thin cracks, chips, rust spots (depot 6 hall floors, #466) | 3.0 | 128 |
| `terrazzo` | terrazzo (lastryko), grey with coloured chips, cracks | 0.8 | 64 |
| `linoleum_worn` | green linoleum worn through to concrete along a walking path | 1.0 | 64 |
| `parquet_herringbone` | herringbone parquet (jodelka), varnished oak, missing staves | 0.8 | 64 |
| `boards_painted` | floor boards painted brown-red and ochre, worn on the walkway | 1.0 | 64 |
| `terracotta` | terracotta (terakota) 15 cm floor tiles, dirty grout, chips | 0.6 | 64 |

Recipes: `ps1_metal.gd` (metal, windows), `ps1_floors.gd`. Damage is always a threshold on its own noise, so the `_light` / `_heavy` wear variants grow from the same spots. ## Stage 2: ground (7)

| Name | What for | Metres per tile | px |
|---|---|---|---|
| `asphalt_cracked` | asphalt: crack network, tar-sealed patches, gravel showing | 2.0 | 128 |
| `road_slab` | concrete road slab (plyta drogowa) 3 x 1.5 m, joints, chipped corners | 3.0 | 128 |
| `depot_slab_road` | slab road of the old depot: two 3 x 1.5 m slabs crosswise, tyre grime, lifting pockets with rusty rebar, chips, moss in the seams (floor) | 3.0 | 128 |
| `road_slab_openwork` | openwork slab (plyta azurowa), square holes with dirt and grass | 1.2 | 128 |
| `cobbles` | cobblestones (kocie lby) in sand, some missing | 0.7 | 64 |
| `ballast` | ballast (tluczen), angular crushed stone, rusty stains | 1.0 | 64 |
| `mud` | mud, tyre ruts, puddles, a darker wet band | 1.5 | 64 |
| `grass_dead` | dry yellow-grey grass, green shoots, bare earth | 1.0 | 64 |

## Stage 2: Metro (3)

| Name | What for | Metres per tile | px |
|---|---|---|---|
| `tunnel_tiles` | grimy station wall tiles, many missing, soot from the top (anchored to the ceiling) | 2.0 | 128 |
| `tubing_castiron` | cast-iron tunnel segments (tubingi), flanges, bolts, rust, grime | 1.5 | 128 |
| `patch_tin_boards` | makeshift patch of tin sheets and boards, rust, nails | 1.2 | 128 |

The Metro textures only take the mood of a grimy Soviet-era tunnel (generic materials, nothing from any game). Recipes: `ps1_ground.gd`, `ps1_metro.gd`.

## Stage 2d: from our maps (12)

Surfaces copied in mood from places that already exist (old depot, new depot, cellar). Recipes: `ps1_places.gd`. All have light / heavy wear variants. Picture at 10 m with the torch: `docs/img/ps1_gallery_places_10m.png`.

| Name | Comes from | Metres per tile | px |
|---|---|---|---|
| `depot_yard_plaza` (floor) | old depot, goods-yard plaza (`depotYardFloor.js`): slabs 3 x 6 m in brickwork, tyre grime, lifting pockets, worn to earth | 6.0 | 128 |
| `earth_trodden` (floor) | old depot, trodden paths round the doors and the gate (`depotGround.js`) | 2.0 | 64 |
| `grass_autumn_dark` (floor) | old depot ground, dull dark autumn grass with bald dirt | 1.5 | 64 |
| `gravel_track` (floor) | old depot, fine gravel along the tracks and the road; calmer than `ballast` | 1.0 | 64 |
| `ditch_water` (floor) | old depot, the drainage ditch: swampy water, duckweed, dry rushes | 2.0 | 64 |
| `wagon_boards_rust` (wall) | old depot, freight wagons (`depotWagons.js`): rust planks, dark ribs | 2.0 | 128 |
| `planks_door` (wall) | doors, the dog kennel, boarded windows (`doors.js`): dark planks, gaps, nails | 1.0 | 128 |
| `asphalt_worn_grey` (floor) | new depot (depot 6), road loop: faded dusty grey, never black | 3.0 | 128 |
| `platform_slab` (floor) | new depot, station platform: slabs 2.5 m, faded yellow safety line, dark kerb; anchored (`seamlessY` false: row 0 is the building side, the bottom is the platform edge) | 5.0 | 128 |
| `tiles_greygreen` (wall) | office toilet and tiled stove: grey-green 30 cm tiles, larger and calmer than `tiles_15` | 1.2 | 64 |
| `cellar_painted_wall` (wall) | the cellar wall (`cellar/textures.js` `paintedWall`): green oil paint to 1.3 m, dark line, whitewash above; anchored (floor at the bottom, 2.4 m) | 2.4 | 128 |
| `ceiling_slab` (wall) | the cellar ceiling slab (`ceilingSlab`): formwork ridges every 30 cm, stains, leaks | 2.4 | 64 |

New palette colours: `SAFETY_YELLOW_FADED` `#b39a4a` (platform line) and `DITCH_WATER` `#262b22` (ditch), both already in the MOODBOARD section 2 table.

## Stage 3: industrial — railway (9), pipes and soot (10)

Railway surfaces and pipes (#475). Recipes: `ps1_industry.gd` (railway + pipes), `ps1_smoke.gd` (soot and chimney). All have light / heavy wear variants. Stage B added two palette colours: `WOOL` and `WOOL_DARK` (mineral wool, MOODBOARD section 2). `sleeper_creosote` was lifted one step after the 10 m review (it read black). Picture at 10 m with the torch (sleepers, ballast, rail): `docs/img/ps1_gallery_railway_10m.png`; pipes and soot at 10 m (five rows stitched, brighter ambient only for the picture): `docs/img/ps1_gallery_pipes_10m.png`, `docs/img/ps1_gallery_soot_10m.png`.

| Name | What it is | Metres per tile | px |
|---|---|---|---|
| `sleeper_creosote` | wooden sleeper soaked in creosote: near-black brown, grain along X, splits with pale dried wood, oily sheen; wear: more splits, grey weathered ends | 1.3 | 64 |
| `sleeper_concrete` | prestressed concrete sleeper: two fastening plates, rust stains round them, chipped edges | 1.3 | 64 |
| `ballast_oily` (floor) | track ballast darker than `ballast`, big stones, soft dark-grey oil patches (never black) | 1.0 | 64 |
| `rail_side` | side of a rail, anchored (`seamlessY` false: row 0 = top of the head; one tile = one rail 16 cm high, put the rail's bottom on a multiple of 0.16 m): bright head band, rusty web, dark foot | 0.16 | 64 |
| `wagon_wall_brown` | steel freight-wagon side: faded brown-red sheet, ribs every metre, rivets, rust streaks, repainted rectangles (no marks) | 3.0 | 128 |
| `wagon_deck_boards` (floor) | wagon floor boards along X, grey-brown, steel strap with bolts, oil drips | 1.0 | 64 |
| `loco_skin` | locomotive body sheet in loco green, seams, rivets, oil run-downs, soot toward the top; anchored (`seamlessY` false: row 0 = top) | 2.0 | 128 |
| `grating_deck` (floor) | opaque steel walkway grating, square mesh, holes as dark grey shadow, rust at crossings | 0.5 | 64 |
| `platform_edge` (floor) | concrete platform edge, anchored (`seamlessY` false: the bottom rows are the edge): faded yellow stripe (~30 cm), pale nosing, joints every metre | 2.0 | 128 |
| `pipe_steel_rust` | rusty steel pipe, axis along X (rings round the pipe are vertical lines): horizontal rust streaks, weld ring at the tile edge, flaky scale | 0.5 | 64 |
| `pipe_cladding_sheet` | sheet-metal insulation jacket: lap seam every metre with screws, lengthwise seam, dents; wear: more dents, rust at seams, one opened patch | 1.0 | 128 |
| `pipe_wrap_felt` | tar-paper wrap, two wide diagonal strips (light grey / dark tar) with a dark and a light line at each lap, torn patches showing yellow mineral wool; wear: more tears, hanging strips | 0.5 | 64 |
| `pipe_cast_tar` | tarred cast-iron pipe (dull brown-grey, not black): 6 px socket collar at the tile edge with a bright top and a dark shadow edge, big tar drips, rust where the tar flaked | 0.5 | 64 |
| `pipe_painted_bands` | pipe with three faded bands 0.5 m each (yellow gas, green water, red-brown steam) and bare grey between, peeling to rust; no lettering | 2.0 | 128 |
| `chimney_brick_sooty` | chimney brick much darker than `brick_red_sooty`, heavy soot, creosote runs | 1.04 | 128 |
| `plaster_soot_streaks` | plaster under a smoke outlet: wide soot tongues from the top thinning down. Anchored like `tunnel_tiles` (`seamlessY` false: row 0 = the top, under the outlet) | 2.0 | 128 |
| `ceiling_soot` | concrete ceiling blackened by campfires: big soft soot clouds in stepped shades, cleaner patches (never pure black) | 2.0 | 128 |
| `chimney_steel` | rusty steel stack sheet: two ring seams with rivets, soot, rust runs | 1.0 | 64 |
| `slag_ash` (floor) | boiler-house ground: grey ash, big dark porous slag lumps, a few burnt rusty pieces | 1.0 | 64 |

## Gallery (debug build, F8)

**F8** (debug builds only) opens `scenes/places/ps1_gallery.tscn` from anywhere; **F8** again goes back to the cellar. It is a dark, foggy hall with the PS1 retro pass and your torch, built in code (`scripts/ps1_gallery.gd`) from `data/ps1_pack.json`, so a new texture appears by itself. One row per texture, 14 m apart, walking down the hall (-Z): three 3 x 3 m wall samples light | base | heavy with a label. Entries with `"surface": "floor"` in the JSON (floors and ground) also get a 3 x 3 m floor patch in front of each sample. Test: `test/ps1_gallery_test.gd` (`PS1_GALLERY OK`). Screenshots (torch on, 1280x720): `docs/img/ps1_gallery_panel_10m.png`, `_tin_10m.png`, `_metro_10m.png` (10 m from the wall), `_floor_6m.png` (6 m, looking down at `concrete_oil`), `_depot_slab_7m.png` (7 m, `depot_slab_road`). 10 m retune: `tin_corrugated_rust` has strong light and dark stripes and a few big vertical rust areas; `tunnel_tiles` has 25 cm tiles, clustered missing patches and a stepped soot gradient; `concrete_oil` stains are soft dark grey (never black); light wear is 0.55.


## Wear variants (light and heavy)

Every texture above also comes in two more worn versions: `<name>_light` (well kept, little damage) and `<name>_heavy` (a ruin, abandoned for years), for example `brick_red_sooty_light`, `brick_red_sooty`, `brick_red_sooty_heavy`. The plain `<name>` is the middle one. Each has its own `.tres` in `res://materials/ps1/`. Picture of all three side by side: `docs/img/ps1_pack_wear.png`.

- **Only the damage changes, never the pattern.** Brick layout, tile grid, panel seams, waves and board widths are the same, and so are the metres per tile. Damage means soot, damp stains, streaks, peeled plaster, chips, cracks, missing or cracked tiles, moss, lichen, rust, torn wallpaper, blisters.
- **The damage grows from the same spots.** What is damaged in `_light` is also damaged in the plain one and in `_heavy`, so a heavy patch is the light patch grown bigger.
- **Mixing on one wall:** put `_light` and `_heavy` side by side (or light under a good roof and heavy near the leak) and it reads as one wall ageing, not as two different walls. The bricks, seams and waves line up because the tiles have the same size and the pattern is in world space.
- **Changing the levels:** the numbers are in `godot/data/ps1_pack.json`. `wearLevels` gives one number for light and one for heavy (the plain texture is 1.0: below 1.0 less damage, above 1.0 more). A texture can have its own `"wear": {"light": .., "heavy": ..}` (a few do, set by eye). After a change run the bake and the test below.
- **Seamless exceptions (#588):** `sheet_galvanized` and `grating_deck` have `"shaderWear": true` in `ps1_pack.json`. Their tile is drawn calm (no rust, no oxide blooms; the grating mesh is a real regular grid) and the same for `_light` / base / `_heavy`; the damage is laid out by world position in `godot/shaders/surface_wear.gdshader` (numbers in `wear_layers.json` `surface`), so no rust pattern repeats every 0.5-0.8 m. Their `.tres` is a ShaderMaterial and the light / heavy numbers are its `wear` uniform. Writing it is `godot/tools/surface_wear_tres.gd`.
- Not every future texture needs variants: `Ps1Tiles.has_wear(kind)` says which kinds have them.

## Using one when building a map

**Rule (#634): the tile gives only a calm pattern, the shader gives all the wear.** A tile from this pack may decide the layout of the material (brick bond, planks, corrugation waves, plate seams) and nothing else. Dirt, soot, rust, streaks, stains and chips always come from a wear shader, laid out over the **whole object** by its world position and shape (denser at the ground, soot under the eaves, streaks under flashings). A stain painted into a 1 m tile repeats every metre, and that is the grid the player sees.

- **Depot 6 and every new place:** do not assign a pack `.tres` (`res://materials/ps1/<name>.tres`) to a surface directly. Use the whole-object materials: walls `wall_wear.gdshader` (`proc` on), other surfaces `surface_wear` / `floor_wear` / `rolling_wear` (`proc` 1 plain, 2 planks, 3 plates), ground, roofs and sheds `ground_wear` / `roof_wear` / `shed_wear` (`style` 1 or higher). In depot 6 whole-object is the default: a material that arrives with `proc` / `style` 0 is switched on (`scripts/depot6/depot6_whole_object.gd`).
- **The guard:** `godot/test/depot6_whole_object_test.gd` fails when a depot 6 surface is a pack tile with baked dirt, or a wear shader with `proc` / `style` 0. Its exception list `godot/data/depot6/whole_object_exceptions.json` has a fixed length written in the test: adding an entry needs a person's approval in the PR.
- **Old maps** (built before #634) still use pack tiles directly; leave them as they are unless a task is about them.
- Pack textures are mapped by world position, so no UVs are needed and neighbouring boxes line up; `albedo_color` is white, the colours are in the picture.
- **`lamperia` is anchored to the world height:** the floor of the room must be at y = 0 (then the stripe is at 1.5 m, green below, distemper above). A floor at another height shifts the stripe by the same amount.
- **`panel_wall`** has its seams on the tile edges, so one tile is one panel (3 x 3 m); the seams sit at multiples of 3 m in world space.
- **Corrugated** textures have vertical waves; on a sloped roof the world mapping decides the direction.

## Object sheets (#499)

Hall props (drums, shelves, benches, bogies, jacks, trestles, sandboxes, trolleys, the compressor, carts, stepladders, pallets, wheelsets) are not tiled: each part of a prop looks up its own drawn **region** of one atlas, `godot/materials/obj/hall_props.png` (512x512, one material `materials/obj/hall_props.tres`, so draw calls stay the same). The picture rule for every region: top of the region = top of the face, bottom = the floor, left to right along the face. Props never get the wall grime band: the shader uses a low `prop_grime_height` there (rust at the foot is painted into the picture).

- Regions, colours (palette names only), seed and size: `godot/data/obj_sheets.json` (`regions`). Which region each part of a prop uses: the same file, `hallProps.kinds`. Drawing: `godot/scripts/obj_sheets_draw.gd` (one `_<draw>` function per painter), `obj_sheets.gd` (layout and bake).
- **Add a region:** a free rectangle in `regions` (`rect` [x, y, w, h], `draw`, `colours`, optional `text`), a painter if it needs a new one, an entry in `hallProps.kinds`, then use it in `godot/scripts/depot6/depot6_hall_parts.gd` through `part(kind, key)` and `abt()` (boxes), `cylt()` (drums) or `disct()` (wheels).
- **Re-bake:** `godot --headless --path godot -s res://tools/bake_obj_sheets.gd`, then `godot --headless --path godot --import`, then `godot --headless --path godot -s res://test/obj_sheets_test.gd` (prints `OBJ_SHEETS OK`; it checks the committed png equals a fresh bake, every region varies but is not noise, and that every routed prop kind has its UVs inside a region, not mirrored and not upside down).

## Foliage cards (#558)

Bushes in the depot 6 wagon graveyard are not blobs but PS1 foliage: three upright quads crossed at 60 degrees (sometimes a tilted one on top), each showing one tile of `godot/materials/foliage/bush_atlas.png` (192x64: dark green | dull olive | autumn with straw leaves). Hard alpha (alpha scissor, no blending), nearest filter, both sides drawn, no shadow, so a 20 m cell is one extra draw. Drawing: `scripts/foliage_atlas.gd`, numbers and palette names: `data/foliage_cards.json`, placing: `scripts/depot6/depot6_graveyard_growth.gd`. The atlas is now 320x64: two more tiles are **weeds** (green: tall stalks, side blades, a dock-like broad leaf, a few seed heads; dry: straw/brown stalks with seed heads, `kind: weed` in the json). A weed = two crossed narrow cards (90 degrees, 0.4-0.9 m wide, 0.7-1.8 m tall, random yaw, slight lean), 65 % green / 35 % dry, along the 3 graveyard tracks (`graveyardGrowth.weeds` in shells.json); the JS cones are no longer in `graveyard.glb` (`noWeeds` export option). Not part of the 69-texture pack. Re-bake: `godot --headless --path godot -s res://tools/bake_foliage.gd`, then `--import`, then `-s res://test/foliage_test.gd` (`FOLIAGE OK`: the committed png equals a fresh bake, only palette colours, hard alpha, ragged).

## Re-baking

Numbers (size, metres per tile, seed, which palette colours each texture may use) live in `godot/data/ps1_pack.json`. The drawing is in `godot/scripts/ps1_walls.gd` (recipes), `ps1_draw.gd` (helpers) and `ps1_tiles.gd` (palette index to colour, dither).

```
godot --headless --path godot -s res://tools/bake_ps1_pack.gd              # writes materials/ps1/tex/*.png and materials/ps1/*.tres (207: 69 plain + 138 wear variants)
godot --headless --path godot -s res://tools/bake_ps1_pack.gd -- catalog   # also rewrites docs/img/ps1_pack.png and ps1_pack_wear.png (python3 + Pillow)
godot --headless --path godot --import                                     # so the new pngs get their .import files
godot --headless --path godot -s res://test/ps1_pack_test.gd               # prints PS1_PACK OK
```

The same seed always gives the same picture. The test checks that the committed pngs equal a fresh bake (variants too, and that light < plain < heavy in damage), so change the generator and the pack together. A new colour goes into `palette.gd` and the MOODBOARD section 2 table first.
