# Depot 6: hall complex proposal + workshops layout D2 (agreed, not built yet)

> Agreed with the Raider on 2026-12-18, decisions 2026-12-19 (below), **parked for a later stage** (stage 6a "hall complex interiors" of
> `DEPOT6_BUILD.md`). Nothing here is in the game yet. Next step when picked up: `zlomiarz-plan` turns this into
> issue text(s), then build in a fresh session. Before building, read the moodboard sections the rooms touch.

![D2 plan, section and upper floors](img/depot6-workshops-d2.png)
![Where trains stand and where the floor is free](img/depot6-halls-free-space.png)

## Why
Today the workshops (`warsztaty`, 46 × 22 m, 10 m, saw roof, `buildings.json`) are ~850 m² of empty floor with one
small mezzanine (`antWar`, +3.5) and nothing to climb. The loco hall's free strip north of track t6 is empty too.
Goal: use the space where trains do not stand, add vertical play (levels, loops, a route over the roof), and lay the
rooms out like a real PKP/ZNTK workshop. **The loco hall keeps its size and both tracks (t5, t6) untouched.**

## Real-workshop model it follows
Tall production hall with a crane + a 2–3 storey service strip along one long wall; the foreman's glass booth up
where he sees the floor; hazardous stores (oil, gas bottles) in a low annex at an outside wall.

## Layout (coordinates in metres, same as `godot/data/depot6/*.json`; x west→east, z south→north)
**Service strip (zaplecze) inside the workshops, along the north wall: x −88…−42, z 88.2…95.2, three floors.**

| Floor | Rooms (x ranges) |
|---|---|
| 0 | tool issue window −88…−79 · drive-through −79…−75 (keeps the przybudówka gate and the wheelset track at x −77) · staircase −75…−69 · parts store −69…−58 · compressor room −58…−50 · battery room −50…−42 |
| +3.5 | mini changing room (lockers) −88…−82 · washroom −82…−79 · WC −79…−75 · staircase · break room −69…−60 · dispatcher −60…−51 · section manager −51…−42; balcony along the hall side (z 87.2…88.2) |
| +7 | chemical lab (fume hood, bottles) −88…−75 · staircase · quality control −69…−56 · drawings archive −56…−47 · door onto the przybudówka roof −47…−42 |

Replaces today's `antWar` + `stWar`. Steel stairs from the hall floor to the +3.5 balcony at x −50…−44, z 85.4…87.2.

**Workshop floor (z 73.2…87.2):** west = wheelset shop (lathe in a pit, wheel press, wheelsets along the existing
wheelset track x −77); middle = two rows of machine tools (crouch cover); east by the forge = fitters' benches and a
bogie. Tunnel stairs (`zejWar`) stay.

**Foreman's gallery, +4 m: x −88…−49, z 70.0…75.0** (39 × 5 m), straddling the column line z 73.2 between the
loco hall and the workshops; above the loco hall it stays north of the loco envelope (t6 at z 67.5 ± 1.6, locos
~4.5 m tall), never over a track.
- **Foreman's booth 10 × 4.4 m** on it: x −68…−58, z 70.3…74.7, height 2.6 m, glass to both halls.
- Stairs: west end of the loco hall behind the buffer stops, x −87.8…−86.2, z 65.0…69.9 (north of the west door
  z 63.4…64.6); and from the workshop floor at x −54…−50, z 75.1…76.7.
- The crane-walkway ladder `drLok` (x −87.5, z 71.6…72.4) now starts from the gallery, up to `suwLok` +9.

**Loco hall free strip under the gallery (z 69.2…73.2):** pantograph stands, traction motors, tool carts, oil
drums (hiding spots by the track). South wall strip (z 57.2…58.8): shelves only.

**Przybudówka roof (6 m, flat) is walkable:** reached from the +7 door, leads onto the compressed-air pipe bridge
`estPow` (+5.5, x −51, z 99…112) over the road: a hidden route out over the top.

## Whole hall complex: proposal (2026-12-18, parked with D2)
![Whole hall complex proposal](img/depot6-halls-proposal.png)

**Allowed by the Raider:** the **walls of the complex may be re-laid**, and the **unconnected narrow wheelset track
going north** (`tracks.json` id `wheelset`, x −77, z 79…128, through the workshops, the przybudówka gate and
`placKol` / `wiata`) **may be removed**. Then D2 needs no drive-through in the service strip (that bay becomes a
room) and the przybudówka gate can move or go. Open: keep `placKol` / `wiata` as yards without the track?

Numbered as in the picture (orange = new):
1. **Paint shop, west end** (x −88…−85.5): paint mixing room on the floor, extraction fan room at +4 above it,
   entered from the paint-shop walkway (+3).
2. **Wagon hall, west end** behind the buffer stops (x −88…−85.5, z 33.5…50.8): gallery at +3.8 joining the two
   walkways `pomWag1` / `pomWag2` (today both dead ends) → a loop up high.
3. **Workshop service strip** (D2), 4. **foreman's gallery** (D2), 5. **workshop floor** (D2), 6. **przybudówka roof
   → pipe bridge** (D2).
7. **Forge:** a platform at +5 where the heating pipe from `estCiep` enters (outside → inside link).
8. **Later option:** a maintenance walkway on the sawtooth roof (+10, for cleaning the skylights), reached from the
   crane walkways: a route over the whole complex. Big job, decide separately.
9. **Glass blocks (luksfery)**, the element made in **#579**, also here: staircase and changing rooms of the
   workshop strip (hall side), WC + staircase in the back rooms between the halls, a high band in the paint shop's
   fire wall (glass blocks are fire-rated), the socjal.

**Correction to D2:** the back rooms between the halls (`BACK` in `buildings.json`) already have a battery room,
compressors and a foreman's office at +4. To avoid doubles, the D2 strip gets an **electrical shop (aparatownia)**
and a **crack-testing room (defektoskopia)** instead of its battery and compressor rooms; the D2 booth is the
loco-hall/workshop foreman, the one at +4 between the halls is the wagon-hall foreman.

Unchanged: all 6 tracks, pits, gates, the transfer table, the back rooms between the halls, the tunnel, walkways
+3/+3.2/+3.8 and crane walkways +8/+9.

## Decisions (Raider, 2026-12-19)
1. **Accepted, all of them:** 1 paint-shop rooms, 2 wagon-hall gallery loop, 3–6 D2, 7 forge platform, 9 glass blocks.
2. **Item 8, the sawtooth-roof walkway (+10), is in this plan now**, not "later": its own issue, built after the rest.
3. **The wheelset track goes.** `placKol` and `wiata` stay as yards (scrap, wheels) without it. The D2
   drive-through bay (x −79…−75, floor 0) becomes a room; the przybudówka gate may move or go.
4. The "Correction to D2" above applies (electrical shop + crack-testing room in the strip).
5. **The przybudówka gate stays a big gate**, just without the track.
6. **Build order (approved):** first a cleanup issue that splits the depot 6 data (`levels.json`, `interiors.json`,
   ...) into one file per hall, so later issues don't edit the same file and can run in parallel. Then 7 issues:
   A. workshop service strip (3 floors) + wheelset track removal · B. przybudówka roof → pipe bridge `estPow` ·
   C. foreman's gallery +4 with booth + loco-hall strip under it · D. workshop floor machines + loot ·
   E. paint-shop rooms + wagon-hall gallery loop + forge platform · F. glass blocks (#579, merged in #598) in the new
   rooms · G. sawtooth-roof walkway +10 (last). Stairs, holes, ladders and roof heights are the conductor's 3D maths.
   **Issues:** 0 #605 · A #606 · B #607 · C #608 · D #609 · E #610 · F #611 · G #612. #605 first; then #606 → #607 →
   #608 → #609 in a row, #610 beside them; #611 after #606 and #610; #612 last.

## Loot by room (ideas)
Parts store: brass, copper · tool issue: tools · battery room: lead · lab: silver ware, platinum crucible ·
manager / dispatcher: papers, small valuables.

## Open points for the build
- Exact stair runs and the gallery/crane-ladder hole: conductor's 3D maths (CLAUDE.md).
- Probably split into 2–3 issues: (1) service strip + floors + roof route, (2) gallery + booth + loco-hall strip,
  (3) workshop floor machines + loot.
- Guards (stage 7) need routes on the new levels.
