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

## Object sheets (#499, photo surfaces since #648)

Hall props (drums, shelves, benches, bogies, jacks, trestles, sandboxes, trolleys, the compressor, carts, stepladders, pallets, wheelsets, cans, scrap) and the overhead steel of the halls (beams, cranes, lamps) share ONE material, `godot/materials/obj/hall_props.tres` with `godot/shaders/prop_photo.gdshader`. There is no drawn atlas any more: every face tells the shader what part it is, its size in metres and the seed of its prop, and the shader lays photo states of wear (base, pale, dirty, rusting through) over the whole prop at 64 px per metre. So two drums side by side never look the same.

- Everything to tune is in `godot/data/obj_sheets.json`: `parts` (picture, what is laid out on the face, how rusty and dirty), `kinds` (which part each piece of a prop is), `paintByColour` / `paintByKind`, `wear`. Code: `godot/scripts/depot6/depot6_prop_photo.gd`.
- **Use it on something new:** an entry in `parts` and `kinds`, then `part(kind, key)` with `abt()` (boxes), `cylt()` (drums) or `disct()` (wheels) in `depot6_hall_parts.gd`. For a plain box anywhere in depot 6 the colour name `prop:<part>` is enough (e.g. `prop:beam`).
- **Pictures:** `props_tank`, `props_brown`, `props_junk`, `props_marks` (our stencils) from `godot/tools/bake_photo_props.py` (needs the private photo repo), the rest from `bake_photo_rolling.py` and `bake_photo_gallery.py`. After a bake: `--import`, then `-s res://test/obj_sheets_test.gd` (`OBJ_SHEETS OK`: palette colours only, at most 24 each, faces in metres and not mirrored, every copy worn differently, no flat colour on props in the halls).

## Foliage cards (#558)

Bushes in the depot 6 wagon graveyard are not blobs but PS1 foliage: three upright quads crossed at 60 degrees (sometimes a tilted one on top), each showing one tile of `godot/materials/foliage/bush_atlas.png` (192x64: dark green | dull olive | autumn with straw leaves). Hard alpha (alpha scissor, no blending), nearest filter, both sides drawn, no shadow, so a 20 m cell is one extra draw. Drawing: `scripts/foliage_atlas.gd`, numbers and palette names: `data/foliage_cards.json`, placing: `scripts/depot6/depot6_graveyard_growth.gd`. The atlas is now 320x64: two more tiles are **weeds** (green: tall stalks, side blades, a dock-like broad leaf, a few seed heads; dry: straw/brown stalks with seed heads, `kind: weed` in the json). A weed = two crossed narrow cards (90 degrees, 0.4-0.9 m wide, 0.7-1.8 m tall, random yaw, slight lean), 65 % green / 35 % dry, along the 3 graveyard tracks (`graveyardGrowth.weeds` in shells.json); the JS cones are no longer in `graveyard.glb` (`noWeeds` export option). Re-bake: `godot --headless --path godot -s res://tools/bake_foliage.gd`, then `--import`, then `-s res://test/foliage_test.gd` (`FOLIAGE OK`: the committed png equals a fresh bake, only palette colours, hard alpha, ragged).
