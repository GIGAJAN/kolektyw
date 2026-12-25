# Overhead traction (catenary) over the depot tracks

Soviet-style 3 kV DC overhead line above the depot. The richest copper in the game, and
the only thing that kills you the moment you touch it.

**This document is stage 1 of the plan: reference, asset list and numbers. No gameplay code yet.**
Stages 2-9 (electrical state, lethality, climbing, cutting, guards, feedback, balance) come later,
one issue and one pull request each.

---

## 1. What the player will see and do

High above the depot tracks hangs a second, thinner set of wires: the contact wire the
trains used to draw power from. It is still live. You can hear it before you see it — a
faint hum overhead.

The rules, in plain words:

- **Come too close and it arcs to your hands; touch it and your raid is over.** (Godot, #768,
  section 9; it replaces the old "die at once anywhere near it".)
- **The poles are safe.** They are earthed to the rails with a steel strap, so you can
  put your hands on them and climb them. That is the real reason, not a game rule we invented.
- **To cut the wire you need insulated gear.** Plain bolt cutters or the grinder will not do it —
  they will kill you. The insulated gloves and the voltage tester finally have a job.
- **Cutting a live wire is a short circuit.** A bang, a white flash, the lamps across the yard
  dip, and every guard knows something happened. There is no quiet way to take the copper.
- **The wire is always live.** There is no switch, no sectioning and no substation automation.
  It hums from the moment you arrive to the moment you drive away.
- **Copper is heavy.** One coil is 15 kg and your bag holds 20 kg. A span of wire is several
  coils, so it is several trips past guards who are already looking for you. How much you
  take is how much you risk.

The intended feeling: you climb a pole in the fog, with the hum getting louder, knowing that
one careless move up there ends the raid.

---

## 2. What the game already has (do not rebuild any of this)

The recon found that about half the groundwork is in the repo already. Several of these are
ready to use as they are.

| Thing | Where | State |
|---|---|---|
| `catenary_wire` item, 15 kg, 15 kg copper | `src/data/items.js` | **Done.** Model in `cableModels.js`, bag icon `[3,2]` in `src/data/inventory.js`, listed in `BUYERS.hotItems`, price justified in `docs/BALANCE.md` |
| The overhead wire's hum, at height 6.5 over the main line | `src/data/raidSounds.js` (`wireHum`) | **Sound already plays, with nothing up there to see.** This spec builds the geometry that sound has been describing |
| Instant death on a live cable without gloves | `src/raid/pickup.js` (`isLive` -> `playZap()` -> `failRaid('shock')`) | **Done.** `FAIL_START.shock` note and the `PORAŻONY` screen in `depotHud.js` already exist |
| Tools: bolt cutters, angle grinder, **insulated gloves, voltage tester** | `src/data/tools.js`, `src/raid/tools.js` | Bought in the cellar catalogue, no models yet. `TOOL_RULES.thickCableKg: 8`, `cutNoise` |
| How a live cable is telegraphed: faint hum, tiny spark in `#ffe3a8` | fuse box, `src/raid/generator/props.js` | **The convention to follow.** The traction wire uses the same language, louder |
| Sagging-wire geometry helper and a porcelain insulator | `src/raid/depotPowerLine.js` (`wireGeoms()`, `insulator()`) | **Reuse directly.** Chain of thin boxes on a parabola, merged into one mesh |
| Climbing: ladder contract `{ hit, base, exit, top }` | `src/raid/ladders.js`, `playerControls.js` | **Done.** `PLAYER.climbSpeed: 1.3`, load slows the climb, `GUARD_TUNING.reachUp: 3.0` keeps guards off you up high |
| Noise reaching the guards | `raid:noise` event, `GUARD_TUNING.noiseRadius` | Exists, see the gap below |
| "Cut a wire -> alarm -> guards cordon off the place" | `src/raid/officeAlarm.js`, `depotAlarm.js`, `GuardPost.startCordon()` | **The pattern to copy** for stage 7 |
| A transformer substation on the map, warning plate «ОПАСНО! 10 кВ» | `src/raid/depotSubstation*.js` | Done. The traction feed can read as coming from it |
| Main line geometry, 1520 mm gauge, turnout to the siding | `src/raid/depotTrack.js` | Done. Main line runs along z at x = 0, heading -z |
| Wheelbarrow and handcart as objects we want | `docs/MOODBOARD.md` section 5 | On the board, not built. The hauling option for later |

### One gap worth knowing now

`src/raid/depot.js` **does not listen to the `raid:noise` event today** — only
`hazards/patrol.js` and `hazards/residents.js` do. The depot's guards react through
`detection.js` and `GuardPost.sendToCheck()`. So stage 7 has to wire the depot up to the
noise event (or call `bumpNoise` / `sendToCheck` directly), and that is a change to a file
🔦 Raider owns.

---

## 3. The asset list

Everything is boxes and cylinders in flat moodboard colours, like the rest of the depot.
**No new colours** — every colour below is already in the palette table.

| Part | Russian | Built from | Colour |
|---|---|---|---|
| Reinforced-concrete pole, type CO 136.6 | опора | one tapered 8-sided cylinder, about 10 m standing, 49 cm across at the foot narrowing to 29 cm, with a dark cap on top because the real pole is a hollow tube | concrete `#8f8d84`, damp patches and cracks `#7a7870` |
| Steel lattice pole (at the anchors and over the yard) | металлическая опора | four thin corner boxes with cross-bracing boxes | dark steel `#2b2d27`, rust `#5a3a26` |
| Pole number plate | номер опоры | one small flat box with stencilled digits | cream `#cdb98a`, rust blotches |
| Warning plate, 300 x 150 mm | «Не влезай! Убьёт!» | one small flat box: pale ground, red border and red lightning arrow, black lettering | cream `#e8dfc8`, red `#d9583b`, black `#1e1d1b` |
| Earthing strap down the pole to the rail | заземление | one very thin flat box | dark steel `#2b2d27` |
| Cantilever arm out over the track | консоль | two boxes (tube and the diagonal tie) | dark steel `#2b2d27`, rust `#5a3a26` |
| Rigid cross-span, 16.9 m, the shortest real one | ригель | one lattice beam 500 mm deep and 400 mm wide on four-post legs | dark steel `#2b2d27`, rust `#5a3a26` |
| Insulator chain: 2 discs at a pole, 3 at the anchor | изоляторы | the existing `insulator()`, with the disc count passed in | porcelain `#b5b1a0` |
| Contact wire (the valuable one) | контактный провод МФ-100 | `wireGeoms()` chain of thin boxes, almost no sag | copper `#c87533` |
| Carrying cable above it | несущий трос | `wireGeoms()`, visible sag | copper `#c87533`, darkened |
| Droppers hanging between the two | струны | short thin boxes at intervals | dark steel `#2b2d27` |
| Registration arm holding the wire sideways | фиксатор | one thin box across the track | dark steel `#2b2d27` |
| Counterweight stack at the anchor | грузовой компенсатор | a column of 25 kg discs on a rod, 35 cm across and 13 cm thick, hanging clear of the ground | concrete `#8f8d84`, rod `#2b2d27` |
| Section insulator in the wire run | секционный изолятор | a short box with two porcelain discs | porcelain `#b5b1a0`, steel `#2b2d27` |
| Disconnector, hand drive, lever padlocked down | разъединитель, type R | small box, insulators, a lever in its lower position with a padlock and a wired number tag | steel `#2b2d27`, porcelain `#b5b1a0`, padlock `#e0b25a`, tag `#cdb98a` |
| Voltage signal over a track gate (not built yet) | сигнализатор напряжения | a dark head with one 150 mm lens | head `#1e1d1b`, red lens `#d9583b`, green lens `#4f6b4c` |
| The arc when a wire is cut | — | a fake additive flash, like the office beacon | white, cooling through `#ffe3a8` |
| Cut wire lying on the ground | — | the existing `cableModels.js` coil | copper `#c87533` |

---

## 4. Real-world numbers this is modelled on

Soviet and post-Soviet main-line electrification at 3 kV DC. These are now checked against the
railway's own documents (pole series 3.501.1-160 and GOST 19330, RZD guidance 1047r/2022, the
KS-160 hardware album, and the PUTEKS maintenance rules TsE-868). PUTEKS was formally withdrawn
in 2019, which does not matter here: the game is set in the late 1990s, so these are exactly the
right-era figures. Anything still unconfirmed is marked **(open)**.

| What | Value | Note |
|---|---|---|
| Track gauge | 1520 mm | already in `depotTrack.js` as `GAUGE = 1.52` |
| System voltage | 3 kV DC | decides the pole type (CO, with extra reinforcement against stray-current corrosion) and the insulator count |
| Pole, the base model | **CO 136.6**: 13.6 m long, 290 mm across at the top, 492 mm at the foot, 60 mm wall, 1.5 % taper, about 2.2 t | spun hollow concrete: the pole is a slightly tapered concrete *tube*, and that is the look to get right |
| Pole above ground | about 10 m | **(open)** the burial depth is not confirmed; sources imply between 9.6 and 11.1 m standing |
| Pole set back from track centre | **3100 mm** minimum | 2450 and 2750 mm on older lines |
| Contact wire height above the rail | **6500 mm** on open line, 6600 mm in a station; 5750 the floor, 6800 the ceiling | **we use 6.5 m**: both the norm and where the existing `wireHum` already sits |
| Carrying cable above the contact wire, at the pole | **1800 mm**, the "structural height" | so the carrier sits at 8.3 m |
| Contact wire | **MF-100**: 12.81 x 11.80 mm, 0.89 kg/m, tensioned to 10 kN | grooved copper |
| Carrying cable | **M-120**: 14.0 mm across (19 strands of 2.8 mm), 1.058 kg/m, 18 kN | copper |
| Droppers | 4 mm wire, every 8 m or closer, bottom link 300 mm | we use every 6 m |
| Span between poles | **60 m** typical on straight track, 70 m maximum, 40-50 m on embankments and bridges | **we use 45 m**, the short end of the real band, so a whole span fits the yard |
| Sideways zigzag | **+/- 300 mm** alternating on straight track, up to 400 mm in curves | this is why the registration arm exists |
| Cantilever arm | 60 x 7 mm tube, 2500 / 2850 / 3200 mm long, about 45 kg | with a 51 x 3.5 mm telescopic tie |
| Registration arm | 42 x 4 mm tube, held 300 mm above the contact wire | |
| Insulator discs in a chain | **2** at an ordinary pole, **3** at an anchor | for 3 kV DC |
| Counterweights | reinforced-concrete discs of **25 kg**, about 350 mm across and 130 mm thick, never less than 0.2 m off the ground | |
| Anchor section | up to **1600 m**, compensated at both ends | far longer than our map, so we show one anchor as scenery |
| Rigid cross-span | spans of 16.9-44.2 m, lattice section 1200 x 740 mm, mounted 6500 mm above the rail | |
| Warning plate | **300 x 150 mm**: white ground, a 15 mm red border, a red lightning arrow, black lettering | the separate yellow triangle is sometimes stencilled in black paint straight onto the concrete |

### Weathering, from the maintenance rules

Useful because it says what counts as normal rather than broken. **Longitudinal cracks of
0.1-1.5 mm in the concrete are within tolerance**, so a cracked pole is a healthy pole, not a
ruined one. A pole may lean up to 2 % away from the track, and an anchor pole is *correctly*
leaning up to 50 mm against the pull of the wires. Factory markings are brushed on in indelible
paint about 250 mm above the ground line.

### What a depot's own wiring looks like

Checked separately, and it settles the layout question in section 5.

- **A locomotive depot hall has no contact wire over it.** The loco is fed at reduced voltage from a
  flexible cable, or a shunter pushes it in. The depot roads are their own section on their own
  feeder, and roads that only ever see diesel shunters are not wired at all. A motor-coach depot is
  the exception: there each hall road is its own section with its own disconnector and a signal over
  the gate. Either way, wiring only the main line and leaving the siding bare is the normal arrangement.
- **The disconnector by a gate is a whole little ritual.** Its off position earths the wire as it
  opens. The lever sits in its lower position under a padlock; the disconnector, the padlock and the
  key all carry the same number on a wired tag; a second padlock goes on while anyone is working up
  there; and the duty man leans an earthing pole against it. Drives are lettered by job, and the one
  with the earthing blade is **R**.
- **The signal over a track gate is the authentic "is it live" tell, and it is fail-safe.** Red means
  the wire is live, green means it is dead, and **a dark lamp counts as live**. Lenses are at least
  150 mm across. Inside and outside the hall the colours mean opposite things, and before the wire is
  energised there is a horn and an announcement over the loudspeakers.
- Poles that bound an air gap wear **four black and three white bands**, and the first one in the
  direction of travel gets a vertical black stripe as well. We are not building those yet: an air gap
  implies sectioning, and question 1 in section 8 has not decided whether sectioning exists at all.
- A section insulator's number plate hangs **on the carrying cable, not on the pole**.

### Why one span is worth the risk

A 45 m span carries about 40 kg of contact wire plus about 48 kg of carrying cable: call it
**88 kg of copper**. At the existing `catenary_wire` item of 15 kg that is **six coils**, and
with a 20 kg bag that is **six trips**. The player decides where to stop. No new multiplier is
needed; the weight does the balancing.

### Still open

Digit height and colour of the pole number, lettering height on the plate, how much an anchor
section shortens on curves, the burial depth, and **the mounting height of the rigid cross-span**:
no source gave one. It is now 8.8 m, derived rather than normative. The binding constraint is not the
contact wire at 6.5 m but the **carrying cable at 8.3 m**, because the beam holds that cable up and so
has to sit above it. None of these block stages 2-9.

The long reference notes behind these tables are not in the repo; they were handed over in the chat
as `01-siec-trakcyjna.md` (the hardware, 37 sources) and `02-depo.md` (the depot's own wiring,
signalling and layout).

## 5. Where it goes on the map

- The main line runs along z at x = 0, heading -z (`depotTrack.js`). The catenary follows it.
- Contact wire at **y = 6.5**, to match the hum that is already playing there.
- **The poles stand east of the line, 3.1 m out, because the ditch (`x = -3.2`) takes the whole
  west side.** There is nowhere to plant a pole to the west, down the entire length.
- **A rigid cross-span replaces a pole only where no pole fits on either side.** In this depot that
  happens twice: right under the turnout, where the siding peels off straight through the spot a
  pole would occupy, and again further south where the siding and the storage track come alongside
  the main line and the three of them leave no gap wide enough. Everywhere else a single pole does
  the job and gets one.
- Which support is a pole and which is a cross-span is **worked out in `depot.js` from the real
  track positions** (`align.xAt`, `storage.xAt`, `polyDist`), not written into the data. Move a
  track and the supports follow. The beam length snaps to the real catalogue ladder, and its
  lattice depth follows the length, the way the real table does.
- The run starts 8 m south of the turnout toe and steps 45 m at a time; the southern end is the
  anchor, with the lattice pole and the counterweights.
- The siding with the shunter and wagons stays **unwired** — a dead-end siding would not have had
  catenary, and it gives the player a safe place to stand and look up at the live one. Now confirmed:
  depot roads are their own section, often with no wire at all, and a depot hall has none over it.
- The climbable poles should be the ones where falling is interesting: near the wagons and
  the ramp, not in the open where guards see everything.

## 6. Build notes and traps

- Boxes and cylinders only, `MeshLambertMaterial` with `flatShading`, like every depot file.
- `depot.js` calls `mergeStatic(...)`: the wires must carry `userData.noMerge = true`,
  plus `groundOnly = true` and `frustumCulled = false`, exactly as `depotPowerLine.js` does.
- `Object3D.position` is read-only: always `position.set(...)`, never `Object.assign`
  (noted in `docs/HANDOVER.md`).
- **No new real lights.** The depot is already at its light budget, which is why the office
  lamp is a fake glow. The cutting arc must be a fake flash too.
- Fog eats everything past ten metres, so a 9 m pole fades out near the top. The parts that
  matter — the plate, the arm, the insulators, the wire itself — have to read from close up
  and from below, in a flashlight beam.
- Up on a pole you are against the cold sky (`#232a2c`) and easier to spot. That is the
  existing `skylineFrom` rule and it should apply here too.

## 7. Files this will touch

**New, all inside `src/raid/` and `src/data/` (🔦 Raider's area):**

- `src/data/catenary.js` — every tunable number
- `src/raid/depotCatenary.js` — `createCatenary()`, returning the usual
  `{ group, colliders, navBoxes, sightBoxes, keepClear, ladders, liveWires, cutSpots }`
- `src/raid/depotCatenaryCut.js` — the lethal zone, the cutting interaction, the loot, the alarm (stage 6-7)

**Shared files, minimal edits, and the pull request must say so:**

- `src/raid/depot.js` — build it, add the colliders, add the poles to `createLadders`, add the
  loot batch, and listen for noise (the gap in section 2)
- `src/data/loot.js` — a batch for the traction spots in `LOOT.depot`
- `src/data/guards.js` — a `catenary` entry in `GUARD_TUNING.noiseRadius`
- `src/data/raidSounds.js` — the hum moves to the real geometry, plus the arc crack
- `docs/MOODBOARD.md` — the entry for all of this (done in the same pull request)
- `docs/BALANCE.md` — what a span is worth

**Not touched:** `src/state.js`, `src/interact.js`, `src/raid/bag.js`, `src/raid/pickup.js`,
`src/raid/ladders.js`, `src/raid/playerControls.js`, `src/raid/locations.js`.

## 8. Open questions for the three of us

1. ~~Does the first cut kill the power?~~ **Decided: no. The line is always live.** No sectioning,
   no manual cut-off, no substation automation (`CATENARY.alwaysLive`). The cut is dangerous every
   time and the alarm is certain every time, which is the whole tension; the automation would have
   been a second system to build and tune for a second-order effect.
2. **Does the grinder kill you?** Proposed: yes. Only the insulated gloves let you cut, and the
   voltage tester tells you the wire is live before you find out the hard way.
3. **Is there a way to haul more than 20 kg?** The wheelbarrow and handcart are on the
   moodboard. Six trips may be five too many.
4. **Should an unwired siding be the tutorial?** Standing under a dead wire teaches the hum
   without killing anyone.
5. **Do we want the gate signal?** A real depot puts a lamp over the gate: red for live, green for
   dead, and a dark lamp means live. It tells the player the state of the wire without being a switch
   they can throw. With the line always live it would simply always show red, which is not useless:
   a standing reminder, in the one colour the palette keeps for warnings.

## 9. In Godot (depot 6, #767)

Scenery, except one live line (#768, below). Built by `godot/scripts/depot6/depot6_catenary.gd`, positions and wear in
`godot/data/depot6/catenary.json`, real sizes still from `godot/data/catenary.json`. Test: `godot/test/depot6_catenary_test.gd`.

- **Wired:** `main`, the passing `loop`, and the two loco shed roads (`shed1`, `shed2`) from the east up to the shed doors, where
  the wires end on a bolt in the wall. In depot 6 the tracks run along x, so "east side" above reads "south side" (z -3.1).
- **Not wired:** goods and the works siding, the warehouse siding (the dead-end siding at z 17 has the live wire), the graveyard, the transfer table, and inside every hall.
- **Supports:** concrete masts wherever one fits; one beam (x 14) where main, loop and goods lie too close together; the footbridge (x 31.5, #724) carries the wires past it;
  lattice anchors with counterweights at the ends.
- **Heights:** contact wire 6.2-6.5 m over the rail head (`railTop` 0.26 m above the ground), dipping to about 6.0 m under the
  footbridge, with the carrying cable only 0.4 m above it there, so both pass below the deck.
- **The live wire (#768):** line `siding` (`"live": true`), hung low on four masts (B1-B4, x -5.4 to 29.2: it ends before the footbridge, #724, contact
  wire 6.0 m over the rail at the masts) over the two covered wagons on the siding (z 17): about 1.4-1.5 m above their
  roofs. A ladder on the west end of the first wagon (x -5, z 17; `levels.json` `drWagR`) gets you up. Every other line
  is scenery.
- **What it does** (`godot/scripts/live_wire.gd`, numbers `godot/data/health.json` `WIRE`): within 3 m of your head it
  crackles and one caption warns you (once a raid). Within 1 m sideways, standing, it arcs to your hands (25 arm HP,
  at most every 3 s); touching it (0.35 m) ends the raid through the knock-out (#765). Crouching passes under it, and
  from the ground it is out of reach. The crack carries to guards. At night an insulator spits a small spark.
  `Depot6Catenary.live_segments()` is what it measures; `wire_segments()` still gives every drawn piece.
