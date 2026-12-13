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

Stage 2 adds metal (doors, plate, tread plate, galvanised), windows, floors, ground and a gallery scene to walk along the samples.

## Using one when building a map

- Assign `res://materials/ps1/<name>.tres` as the surface material (or `material_override`) of a box, wall or roof. The texture is mapped by world position, so no UVs are needed and neighbouring boxes line up.
- Nothing is tinted: `albedo_color` is white, the colours are in the picture.
- **`lamperia` is anchored to the world height:** the floor of the room must be at y = 0 (then the stripe is at 1.5 m, green below, distemper above). A floor at another height shifts the stripe by the same amount; a wall taller than 3 m repeats the pattern.
- **`panel_wall`** has its seams on the tile edges, so one tile is one panel (3 x 3 m); the seams sit at multiples of 3 m in world space.
- **Corrugated** textures have vertical waves; on a sloped roof use them on the roof surface as usual, the world mapping decides the direction.
- Walls whose real size is much bigger than a tile just repeat: the sooty patches and chips repeat every tile, so mix two materials (brick and silicate, or the same brick on a different box) on very long walls.

## Re-baking

Numbers (size, metres per tile, seed, which palette colours each texture may use) live in `godot/data/ps1_pack.json`. The drawing is in `godot/scripts/ps1_walls.gd` (recipes), `ps1_draw.gd` (helpers) and `ps1_tiles.gd` (palette index to colour, dither).

```
godot --headless --path godot -s res://tools/bake_ps1_pack.gd              # writes materials/ps1/tex/*.png and materials/ps1/*.tres
godot --headless --path godot -s res://tools/bake_ps1_pack.gd -- catalog   # also rewrites docs/img/ps1_pack.png (python3 + Pillow)
godot --headless --path godot --import                                     # so the new pngs get their .import files
godot --headless --path godot -s res://test/ps1_pack_test.gd               # prints PS1_PACK OK
```

The same seed always gives the same picture. The test checks that the committed pngs equal a fresh bake, so change the generator and the pack together. A new colour goes into `palette.gd` and the MOODBOARD section 2 table first.
