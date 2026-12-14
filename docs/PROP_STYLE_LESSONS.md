# Prop style lessons (what the raggedy PS1 packs do, and what we copy)

Source of these notes (Refs #385): two licensed packs we tried in the Godot cellar, **PSX Post-Soviet Props** (60 props) and **PSX Survivor Hands** by LESED. They are not in the repo (no redistribution, see MOODBOARD section 5). We learn *methods* from them; we never copy their pixels into our files. Numbers below were measured on the files unless it says "my reading".

## Why ours look clean and "AI-made"
Our boxes are one flat colour per part, lit evenly, with perfect edges and perfect text. Real objects are never like that: paint chips at the edges, rust runs down from bolts, dirt collects at the bottom, one door hangs a bit crooked. The packs get the hand-made look almost entirely from **what is painted on the surface**, not from clever geometry.

## What the packs do (measured)
| Thing | Post-Soviet props | Survivor hands |
|---|---|---|
| Triangles | 44 to 1680, median 304, mean 373 | about 2500 for both arms + hands |
| Materials per prop | 1 to 6 (mean 3) | 1 skin sheet |
| Texture sizes | tiling "base" materials 512x512; one unique "decal" sheet per prop up to 1024 px | 256x256, nearest filter |
| Colours in a texture | tens of thousands: grainy, noisy, painted (not flat) | only 42 to 76: blobs of 3 or 4 tones |
| Surface | metallic 0, roughness 0.85 on everything (no shine) | roughness 0.75 |
| Filtering | nearest with mipmaps (sharp pixels up close, no shimmer far away, #497) | nearest |

The low-res PS1 feel comes from the **screen** (small render + dither, our retro pass), not from tiny textures. So 256 to 512 px textures are fine for us.

## The tricks
1. **Two layers per prop.** Reusable tiling base materials (rust, chipped green paint, grey paint, veneer, cast iron, zinc, rubber, cardboard, enamel, chrome) plus **one unique decal sheet** mapped to the single face people look at (front of the fridge, door of the fuse box). A barrel is: green base + rust on the rolled rims + one decal on the side. Cheap, and every prop reads as "its own object".
2. **Wear sits where wear happens.** Paint is chipped along edges, seams and around handles and locks; rust runs **down** from bolts and rims in thin vertical streaks; dark grime at the bottom, cleaner at the top; scratches near handles; small dents and pits. Not an even noise over everything.
3. **Detail is painted, not modelled.** Handle, lock, bolts, rivets, panel lines, rubber seals are drawn in the decal (the fuse-box door has a painted handle, keyhole and four bolts on a flat quad). That is how 292 triangles look busy.
4. **Text is a stencil, and it is damaged with the paint.** Cyrillic words and numbers in a stencil font with bridges (МАСЛО, ГОСТ 1033-79, НЕТТО 210 КГ, ЩИТ, 380В), off-white not pure white, with the same chips and rust as the paint under it, slightly uneven, small drips under letters, and a warning triangle with a red border. Real words from real standards make a prop believable. My reading: text and wear are one painted layer, so the letters can never look "printed on top".
5. **Palette is dark and dirty.** Base colours are muted (olive green, grey-green, cream enamel gone yellow, brown); the only clean saturated spots are tiny accents (red border of the hazard sign, a red stripe). Most tiling textures have mean brightness 0.2 to 0.5; only enamel and fabric are brighter (0.7 to 0.8), and that is the one case where we tint down in a dark room.
6. **Triangles go to the silhouette, not to greeble.** The radiator has 1680 (every fin), the fridge 892 (rounded corners, feet, handle). Small stuff costs 0. Silhouettes in these packs are mostly clean; my reading: the crooked, uneven feel is the texture. We add our own silhouette noise (rule 6 below).
7. **Hands skin (256 px, about 60 colours).** The two arms share one atlas: each finger is an island only a few pixels wide. Skin is 3 or 4 soft blotches: a pinkish base, slightly darker in the creases and between fingers, tiny pale flecks on the knuckles and nails; the sleeve is one separate dull olive-grey area with no folds painted. No outline, soft edges, shading baked in (no normal map). Under a hard-pixel render it looks like worn wax, which is the point.

## Rules for our own props and UI from now on
1. **Never one flat colour on a visible face.** At minimum: two-scale blotches (about 10 percent lightness variation) plus fine grain. The cellar textures in `src/cellar/textures.js` already do this for the room; props must use the same functions, not `MeshStandardMaterial({color})`.
2. **Base + decal.** Every new prop: one tiling dirty base (256 to 512 px) and, if it has a "front", one decal canvas (256 to 512 px) with its details and its text painted in.
3. **Wear rules** (write them as code once, reuse): chip mask = edge distance + noise; rust streaks = a few random vertical lines starting under bolts and seams, fading downwards; grime = darker gradient over the bottom 20 percent; scratches = a few thin light lines near handles. Same masks multiply the paint and the text.
4. **Stencil text, not UI text.** Painted lettering uses a stencil or block font, off-white `#e8dfc8` (palette), 1 to 2 degrees of random tilt, alpha eroded by the wear mask, in Cyrillic or Polish as the place needs. Real-sounding numbers and standards. Never perfectly centred.
5. **Detail goes in the texture.** Do not add boxes for bolts, handles or panel lines; draw them. Spend triangles on the silhouette (rolled rims, feet, rounded corners).
6. **Break the symmetry in the silhouette.** Tilt a door, lid or drawer 2 to 5 degrees, leave one drawer half open, give a stack a lean of 1 to 3 degrees, move a few vertices 1 to 3 cm with a seeded random so every copy differs, add one missing or bent part. Do it with a seed so a rebuilt building is the same each time.
7. **Budget.** Props 100 to 600 triangles (median about 300); big hero pieces up to about 1700. Textures 512 px max for bases, 1024 only for a unique decal that fills the screen.
8. **Filtering.** Nearest with mipmaps (sharp pixels up close, no shimmer far away, #497), roughness about 0.85, metallic 0. No glossy plastic look (see MOODBOARD "What we avoid").
9. **UI panels and signs, same idea.** A panel is a dark paper or steel base with grain, edge wear and a few stains; text in a stencil or typewriter style with slight misregistration (1 to 2 px); no perfect rounded rectangles with soft drop shadows. Keep the palette hexes.
10. **Check before you call it done.** Stand 1 m from it in the game, with only the flashlight. Does any face look like a flat colour? Is there a stain, chip or streak you can point to? Is anything perfectly straight and perfectly centred? If yes, fix that face.

## Licence reminder
Licensed packs live in `godot/licensed/` (git-excluded). Code that uses them must skip them silently when the folder is missing, so CI and other checkouts still run (`godot/scripts/local_props.gd`). Credit: props "PSX Post-Soviet Props". Our first-person hands (`godot/scripts/fp_hand.gd`) are built from code: smooth swept tubes, one soft generated diffuse texture per part in palette colours, creases at the joints, soot, a twill-weave sleeve with a frayed cuff.
