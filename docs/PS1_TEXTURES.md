# Code-drawn textures (PS1 look)

The big pack of 69 tiling textures (#472) and its F8 gallery were **removed on 2026-12-22**: maps use whole-object textures and photos (#648) now. The old files are in git history. What is left:

## Metal tiles of depot 6 (2)

| Name | What for | Metres per tile | px |
|---|---|---|---|
| `sheet_galvanized` | galvanised sheet (ocynkowana), calm crystal grain | 0.8 | 64 |
| `grating_deck` | steel walkway grating, square mesh, dark holes | 0.5 | 64 |

- In depot 6 code and data they are `ps1:<name>`, `ps1:<name>_light`, `ps1:<name>_heavy` (files in `godot/materials/ps1/`), mapped by world position, so no UVs are needed.
- The tile is drawn calm and is the same in all three; rust and dirt are laid out over the whole surface by `godot/shaders/surface_wear.gdshader` (numbers in `wear_layers.json` `surface`), light / heavy only change its `wear` number (#588).
- Numbers: `godot/data/ps1_pack.json`. Drawing: `godot/scripts/ps1_metal.gd` (recipes), `ps1_draw.gd` (helpers, also used by the foliage and title art), `ps1_tiles.gd` (palette index to colour, dither).

```
godot --headless --path godot -s res://tools/bake_ps1_pack.gd     # writes materials/ps1/tex/*.png and materials/ps1/*.tres
godot --headless --path godot --import
godot --headless --path godot -s res://test/ps1_pack_test.gd      # prints PS1_PACK OK (committed files equal a fresh bake)
```

## Object sheets (#499)

Hall props (drums, shelves, benches, bogies, jacks, trestles, sandboxes, trolleys, the compressor, carts, stepladders, pallets, wheelsets) are not tiled: each part of a prop looks up its own drawn **region** of one atlas, `godot/materials/obj/hall_props.png` (512x512, one material `materials/obj/hall_props.tres`, so draw calls stay the same). The picture rule for every region: top of the region = top of the face, bottom = the floor, left to right along the face. Props never get the wall grime band: the shader uses a low `prop_grime_height` there (rust at the foot is painted into the picture).

- Regions, colours (palette names only), seed and size: `godot/data/obj_sheets.json` (`regions`). Which region each part of a prop uses: the same file, `hallProps.kinds`. Drawing: `godot/scripts/obj_sheets_draw.gd` (one `_<draw>` function per painter), `obj_sheets.gd` (layout and bake).
- **Add a region:** a free rectangle in `regions` (`rect` [x, y, w, h], `draw`, `colours`, optional `text`), a painter if it needs a new one, an entry in `hallProps.kinds`, then use it in `godot/scripts/depot6/depot6_hall_parts.gd` through `part(kind, key)` and `abt()` (boxes), `cylt()` (drums) or `disct()` (wheels).
- **Re-bake:** `godot --headless --path godot -s res://tools/bake_obj_sheets.gd`, then `godot --headless --path godot --import`, then `godot --headless --path godot -s res://test/obj_sheets_test.gd` (prints `OBJ_SHEETS OK`; it checks the committed png equals a fresh bake, every region varies but is not noise, and that every routed prop kind has its UVs inside a region, not mirrored and not upside down).

## Foliage cards (#558)

Bushes in the depot 6 wagon graveyard are not blobs but PS1 foliage: three upright quads crossed at 60 degrees (sometimes a tilted one on top), each showing one tile of `godot/materials/foliage/bush_atlas.png` (192x64: dark green | dull olive | autumn with straw leaves). Hard alpha (alpha scissor, no blending), nearest filter, both sides drawn, no shadow, so a 20 m cell is one extra draw. Drawing: `scripts/foliage_atlas.gd`, numbers and palette names: `data/foliage_cards.json`, placing: `scripts/depot6/depot6_graveyard_growth.gd`. The atlas is now 320x64: two more tiles are **weeds** (green: tall stalks, side blades, a dock-like broad leaf, a few seed heads; dry: straw/brown stalks with seed heads, `kind: weed` in the json). A weed = two crossed narrow cards (90 degrees, 0.4-0.9 m wide, 0.7-1.8 m tall, random yaw, slight lean), 65 % green / 35 % dry, along the 3 graveyard tracks (`graveyardGrowth.weeds` in shells.json); the JS cones are no longer in `graveyard.glb` (`noWeeds` export option). Re-bake: `godot --headless --path godot -s res://tools/bake_foliage.gd`, then `--import`, then `-s res://test/foliage_test.gd` (`FOLIAGE OK`: the committed png equals a fresh bake, only palette colours, hard alpha, ragged).
