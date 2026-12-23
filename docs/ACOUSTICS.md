# Acoustics: echo and muffling (#184)

Sounds in Złomiarz know where they are. An empty concrete warehouse rings for seconds, a
furnished flat is dead, a field is almost dry with maybe one faint slap-back off a far wall
or treeline, and a guard behind a brick wall sounds dull and quiet.

## What it does

- **Feeler rays.** About twice a second the game sends ~40 invisible rays out from your head
  in every direction. Each ray reports how far the nearest surface is and what it is made of
  (concrete, brick, wood, grass...). Rays that hit nothing within 60 m are "open air".
- **The room.** From the rays it works out how closed-in you are (open sky above matters
  most), how big the space is, how much each material soaks up low, middle and high tones,
  and from that how long an echo lasts (real-world maths, the Eyring formula).
- **The echo.** It builds the sound of "one clap in this room" in code and plays every sound
  of the place through it: your own footsteps and breathing, guards, dogs, drips. When you
  walk into another space the echo blends into the new one (no clicks, no jumps).
- **Distance.** Far sounds get more echo and less direct sound, as in real life.
- **Walls in between.** For every sound the game checks the straight line from it to you.
  Each wall on the way muffles it (fewer high tones, quieter), by how much depends on the
  material: a curtain hardly, a concrete wall a lot. Up to 3 walls count.
- **Music and menu clicks stay dry.**

It works in every place automatically, including new ones. Telling it what things are made
of makes it better.

## Telling it what things are made of

Materials: `concrete`, `brick`, `plaster`, `tile`, `metal`, `wood`, `glass`, `fabric`,
`soil`, `grass`, `gravel`, `sand`, `water`, `foliage` (and `open` = nothing). Their numbers
are in `src/data/acoustics.js`.

**One object** (its children get the same material):

```js
const wall = new THREE.Mesh(geo, mat);
wall.userData.acoustic = 'brick';
```

**A whole place** (what untagged things are, what the ground is, and whether it is mostly outdoors):

```js
scene.userData.acoustics = { default: 'concrete', ground: 'gravel', outdoor: true };
```

- Untagged objects use the place's `default`; with no default the game guesses from the
  colour or name (green = grass or leaves, brown = wood or soil, red-brown = brick), and
  otherwise says concrete.
- `outdoor: true` = mostly outside (buildings inside it still get their own echo, measured);
  `outdoor: false` = never outside (a cellar: a gap in the wall is not the sky).
- `mesh.userData.acoustic = 'none'` makes sound ignore an object completely.
- **Merged scenery** (`mergeStatic`, e.g. the depot) loses the mesh's `userData`. There, put
  the tag on the material instead (`material.userData.acoustic = 'metal'`) or mark the mesh
  `userData.noMerge`. Two meshes with the same colour but different tags get merged together.
- Ignored automatically: small things (under 25 cm), see-through effects (light cones, smoke),
  your own body, and anything carrying a 3D sound (guards, dogs, radios).

## The debug view

Open the game with `?debug&acoustics` in the address (e.g. `/?debug&acoustics&scene=depot`)
and click once so sound starts. You see:

- the feeler rays as thin lines, coloured by what they hit (dark grey = open air);
- a readout bottom-left: how closed-in (%), outdoors (%), volume (m³), RT60 low / mid / high
  (seconds the echo takes to die away), mean free path (how far sound travels between two
  bounces), absorption, the main surfaces, how many sounds are behind a wall right now, and
  how many milliseconds per frame it costs.

Rough targets: a carpeted flat ~0.3 s, a concrete stairwell ~1.5 s, an empty steel and
concrete warehouse 2.5–4 s, outdoors under 0.35 s. Tune in `src/data/acoustics.js`
(`wetLevel` for how loud the echo is overall).

## Where the code is

`src/audio/acoustics/`: `routing.js` (sound wiring), `sceneCache.js` + `bvh.js` (fast ray
tests), `materials.js`, `probe.js` (rays), `space.js` (room maths), `impulse.js` (building
the echo), `occlusion.js` (walls between), `debugView.js`, `index.js` (runs it every frame).

## Godot

The sections above describe the old browser version. The Godot port comes in stages (#967); stage 2 (#975) gives every
place its own echo; stage 3 (#980) muffles what is behind walls.

- `godot/scripts/acoustics.gd` (added by `place_sounds.gd`; `plots.tscn` and `pgr.tscn` have the node themselves) builds
  the bus `Room` with one reverb, checks which box the camera is in 4 times a second and blends to that preset over
  0.35 s. The smallest box wins; outside every box the place's `"outside"` preset.
- Presets: `small` (rooms), `corridor`, `hall`, `yard`, `open` (almost dry), `dry` (the bus after leaving a place).
- On `Room` (through `Acoustics.world_bus()`): footsteps, doors, stove, drips, pipes, dogs, guard cuffs, stones,
  bottles, cans, cart, radio, fuse box, limping and breath, police raid. Menu, UI, coins, stamp, phone and music stay on
  `Master`.
- Data: `godot/data/acoustics.json`, `"GODOT"`. The boxes are generated: after a layout moves run
  `python godot/tools/gen_echo_rooms.py`. To tune a preset: `wet` (how loud the echo), `room_size` (how long it rings),
  `damping` (higher = duller and shorter). `"enabled": false` turns it all off.
- Not covered (they were not on `main`): an inside for the plots shelter, the PGR cowshed and workshop. Wagons are solid.
- TEMPORARY: F4 claps, to compare places (stage 5 removes it). Test: `godot/test/acoustics_test.gd`.

### Behind walls and shut doors (#980)

- `godot/scripts/muffle.gd`: buses `Wall1` (one wall or a shut door) and `Wall2` (two or more), each a low-pass plus a
  lower volume, both into `Room`. Never silent. Numbers: `"GODOT"."muffle"` in `godot/data/acoustics.json`
  (`db`, `cutoffHz`).
- The walls are counted by `godot/scripts/wall_count.gd`, the same code the guards' ears use (rays on layer 1, two at
  most, from the listener to the sound). One difference: a solid thing the sound sits inside (the stove round its fire,
  a door's or dog's own body) does not count.
- One-shots are decided when they start; loops twice a second. The bus switches at once (Godot's mixer cross-fades it)
  and the loudness step is ramped on the player's own `volume_db` over 0.3 s.
- Your own steps, breath and the cart you push are never muffled. Round corners: below.
- Off switch: the same `"enabled": false`. Test: `godot/test/muffle_test.gd`.

### Through open doorways and round corners (#984)

- When the straight line is blocked, `muffle.gd` tries one opening (no chains through two rooms): sound to a point just
  off the doorway on its side, straight through, then to the listener. All three clear = bus `Corner` (-4 dB, 5000 Hz)
  instead of `Wall1`/`Wall2`. A shut door in the doorway blocks the middle ray, so the wall result stays.
- Openings: every working door that is open now (found by itself), plus doorways and gates with no door leaf from
  `"GODOT"."openings"` (generated by `gen_echo_rooms.py`; add your own to `"openingsExtra"`). The nearest 3 to the
  listener within 30 m.
- Rays: a clear line costs one. A loop keeps its result until it or you move 0.25 m, a door changes, or 3 s pass; the
  loops share 36 rays a second and take turns (`maxRaysPerSecond`), so with many blocked loops a change may take a
  second or two.
- Distance still counts in a straight line, not along the path round the corner.
- Guards and dogs use the same test (`round_corner` in `wall_count.gd`, #1024): round such a corner a sound reaches
  them x0.63 (= -4 dB; `cornerHearing` in `guard_brain.json`) instead of x0.35 (-9 dB) or x0.12 (two walls). A shut
  door or a wall with no opening is as before. Test: `godot/test/guard_corner_hearing_test.gd`.
- Numbers: `"GODOT"."muffle"` (`corner`, `openingDepthM`, `openingReachM`, `maxOpenings`, `cacheMoveM`,
  `cacheSeconds`, `maxRaysPerSecond`).
