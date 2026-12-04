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

- **Touch the wire with your body and you die at once.** No health bar, no second chance. It is
  the one thing in the game that kills instantly.
- **The poles are safe.** They are earthed to the rails with a steel strap, so you can
  put your hands on them and climb them. That is the real reason, not a game rule we invented.
- **To cut the wire you need insulated gear.** Plain bolt cutters or the grinder will not do it —
  they will kill you. The insulated gloves and the voltage tester finally have a job.
- **Cutting a live wire is a short circuit.** A bang, a white flash, the lamps across the yard
  dip, and every guard knows something happened. There is no quiet way to take the copper.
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
| Reinforced-concrete pole (the standard one) | опора | one tapered cylinder, 8 sides | concrete `#8f8d84`, damp patches `#7a7870` |
| Steel lattice pole (at the anchors and over the yard) | металлическая опора | four thin corner boxes with cross-bracing boxes | dark steel `#2b2d27`, rust `#5a3a26` |
| Pole number plate | номер опоры | one small flat box with stencilled digits | cream `#cdb98a`, rust blotches |
| Warning plate, lightning bolt and the "do not climb" line | «Не влезай! Убьёт!» | one small flat box, triangle drawn on | warning yellow `#b39a4a`, black `#1e1d1b`, warning red `#d9583b` |
| Earthing strap down the pole to the rail | заземление | one very thin flat box | dark steel `#2b2d27` |
| Cantilever arm out over the track | консоль | two boxes (tube and the diagonal tie) | dark steel `#2b2d27`, rust `#5a3a26` |
| Rigid cross-span over several tracks | ригель / жёсткая поперечина | one long lattice beam of thin boxes | dark steel `#2b2d27`, rust `#5a3a26` |
| Insulators | изоляторы | the existing `insulator()`: a pin and three ribbed discs | porcelain `#b5b1a0` |
| Contact wire (the valuable one) | контактный провод МФ-100 | `wireGeoms()` chain of thin boxes, almost no sag | copper `#c87533` |
| Carrying cable above it | несущий трос | `wireGeoms()`, visible sag | copper `#c87533`, darkened |
| Droppers hanging between the two | струны | short thin boxes at intervals | dark steel `#2b2d27` |
| Registration arm holding the wire sideways | фиксатор | one thin box across the track | dark steel `#2b2d27` |
| Counterweight stack at the anchor | грузовой компенсатор | a column of flat discs on a rod | concrete `#8f8d84`, rod `#2b2d27` |
| Section insulator in the wire run | секционный изолятор | a short box with two porcelain discs | porcelain `#b5b1a0`, steel `#2b2d27` |
| Disconnector with a hand lever (scenery for now) | разъединитель | small box, three insulators, a lever | steel `#2b2d27`, porcelain `#b5b1a0` |
| The arc when a wire is cut | — | a fake additive flash, like the office beacon | white, cooling through `#ffe3a8` |
| Cut wire lying on the ground | — | the existing `cableModels.js` coil | copper `#c87533` |

---

## 4. Real-world numbers this is modelled on

Soviet and post-Soviet main-line electrification at 3 kV DC. Figures marked **(verify)** still
need a second source before they go into the data file.

| What | Value | Note |
|---|---|---|
| Track gauge | 1520 mm | already in `depotTrack.js` as `GAUGE = 1.52` |
| System voltage | 3 kV DC | the warning plate text and the hum pitch follow from it |
| Contact wire | МФ-100: copper, 100 mm², about 0.89 kg/m | grooved profile, roughly 12 x 12 mm |
| Carrying cable | М-120: copper, 120 mm², about 1.07 kg/m | the thicker, sagging one above |
| Contact wire height above rail | 6.0-6.8 m normal; 5.75 m is the absolute floor | **we use 6.5 m**, because the existing `wireHum` already sits at 6.5 |
| Span between poles | 45-70 m on straight track, shorter in a yard | **(verify)** we use the short end so a span fits the depot |
| Sideways zigzag of the wire | about +/- 300 mm on straight track | why the registration arm exists |
| Anchor section length | up to about 1600 m, compensators at each end | far longer than our map: we show one anchor as scenery |
| Concrete pole above ground | about 8-9 m **(verify)** | buried roughly 3 m of a 10.8 or 13.6 m pole |
| Pole set back from track centre | about 3.1-3.5 m **(verify)** | has to clear the loading gauge |

### Why one span is worth the risk

A 50 m span carries roughly 45 kg of contact wire plus about 53 kg of carrying cable, so
call it **90-100 kg of copper per span**. At the existing `catenary_wire` item of 15 kg that
is **six coils**, and with a 20 kg bag that is **six trips**. The player decides where to stop.
No new multiplier needed: the weight does the balancing.

---

## 5. Where it goes on the map

- The main line runs along z at x = 0, heading -z (`depotTrack.js`). The catenary follows it.
- Contact wire at **y = 6.5**, to match the hum that is already playing there.
- Concrete poles down one side of the main line; a lattice pole with the counterweight stack
  at the end of the run, as the anchor.
- One rigid cross-span where the siding fans out, so the player sees the Soviet habit of
  bridging several tracks with one beam.
- The siding with the shunter and wagons stays **unwired** — a dead-end siding would not have
  had catenary, and it gives the player a safe place to stand and look up at the live one.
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

1. **Does the first cut kill the power?** A real short trips the substation, and the breaker
   then tries to close again. If the cut wire falls on the rails it stays dead and the rest of
   the span is safe to take; if it swings clear the line comes back live. It is good tension,
   but it is a whole system. Stage 2 can ship with the line simply always live.
2. **Does the grinder kill you?** Proposed: yes. Only the insulated gloves let you cut, and the
   voltage tester tells you the wire is live before you find out the hard way.
3. **Is there a way to haul more than 20 kg?** The wheelbarrow and handcart are on the
   moodboard. Six trips may be five too many.
4. **Should an unwired siding be the tutorial?** Standing under a dead wire teaches the hum
   without killing anyone.
