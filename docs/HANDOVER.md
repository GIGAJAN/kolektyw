# Handover: where the game stands and what already hurt

For the next session, a person or Claude Code, so nobody rediscovers what already cost time.

> **If you are Claude Code and someone just pointed you here:** read `CLAUDE.md` first (the
> rules), then this file, then `docs/ROADMAP.md` and `docs/WORKFLOW.md`. The traps section
> below is the part that will save you an afternoon.

## Where things stand (December 2026)

- **The browser (JS) version is finished and archived** (CLAUDE.md, "Archive"): all milestones
  and upgrade waves are merged (history: issue #66, `docs/ROADMAP.md`). Read it, don't build in it.
- **The active game is the Godot one, in `godot/`.** What to build next:
  [`GODOT_GAMEPLAY_PLAN.md`](GODOT_GAMEPLAY_PLAN.md).
- **Home is the allotments** (`plots`, #836): a new game and an old save wake under the lean-to; the
  courtyard is gone. The cellar is kept in the files (scene, data, stations, tests) for later use:
  not home, and no way there for the player.
- **In Godot today:** home (stove, cable stripping, electronics bench, torch and anvil for scrap, bed, radio, phone, elevator payments),
  world clock and night-only raids, scrapyard, pawnshop, shady garage, news moving prices,
  bicycle → Łada → UAZ, buying station upgrades by phone (levels 1-2), Heat and the militia raid, the depot raid with loot, cables and exit
  markers, throwing stones, the eye under the crosshair, a key rebinding screen, and
  multiplayer steps M1-M3 (`GODOT_MULTIPLAYER.md`).
- **Guards and dogs** (patrol, chase, cuffing) are only in "Depo 6 (test)", the new depot
  still being built. The dog is leashed only. Cuffing ends the raid; the rest of #241 is open.
- **Not ported yet:** the other raid places, the chemistry station,
  orders and reputation, the generator and power, the sausage (#324), music.
- **Tests:** 75 test scripts in `godot/test/`, run by the `godot` check on every pull request
  that changes `godot/` (the last two were added to it in #644).
- **Nobody has written down a full playthrough of the Godot game yet.** That is the next real
  check: GitHub → New issue → "Test gry (playtest)", then one issue and PR per problem.

## How to run it

- **Publicly:** `https://gigajan.github.io/kolektyw/`, nothing to install.
- **Locally:** `python -m http.server 8123` in the repo folder, then
  `http://localhost:8123/`. Opening `index.html` by double-click does **not** work:
  browsers refuse ES modules over `file://`.

## How work lands

- One issue, one branch (`<issue>-<short-name>`), one PR with `Closes #<issue>` and a
  "How to test" section. Never commit to `main`.
- The active game is `godot/`; the **`godot`** check runs its headless tests and builds the
  Windows .exe on every PR that touches `godot/`. The browser version is an archive (#420):
  its old `smoke` check (`tests/smoke.mjs`) runs only by hand (Actions → `js-archive`).
- Anyone can put the `do-not-merge` label on a PR to stop it.

## Traps already paid for

Every one of these cost real time. Do not pay for them twice.

**Never use a tilted box as a railing or wall beside a ramp or stairs.** A player rubbing along it at the foot or head of the flight stood still: Godot blocks the move but reports only the floor, so there is nothing to slide on. Use upright boxes, flush with the next railing (1 cm of ledge already catches): `_stair_rail_colliders` in `depot6_levels.gd`; `unstick` in `player_stairs.gd` is the safety net, `stairs_test.gd -- rails` the test.

**After `move_and_slide` beside a wall the player's feet can be under the floor.** Godot's own floor snap sometimes misses the floor while the capsule is pressed into a wall, for one tick, up to 0.2 m (#1248): `out_of_floor` in `player_stairs.gd` puts them back, `wall_rub_test.gd` is the test. New movement code that calls `move_and_slide` or `apply_floor_snap` on the player needs the same call.

**A ledge is a step only if the player fits on it.** A foundation sticking out a few centimetres under a wall was taken for a step: the feet were lifted up to 0.25 m and dropped, again and again when rubbing along it (#1302). `_fits` in `player_stairs.gd` asks; both ways up (`_edges` and `step_up`) use it, a third one must too. Do not ignore a narrow ledge altogether: it may hold the feet where they are, or a body wedged against it trembles (the roof valleys of the halls). A low wall (0.6 m) behind such a ledge is less than a step above it and looks like the next tread: a tread needs 15 cm for the foot, and the next step counts from the last height with room to stand. Test: `narrow_ledge_test.gd`.

**On steep stairs the body leans on the second step before its middle is over the first.** The feet were held to one step (0.4 m) above the ground under the middle of the body, and with treads under 0.35 m deep that can be too low to pass: the player stood still in the old signal box (0.32 m up, 0.31 m deep, #1310). `_next_step` in `player_stairs.gd` lets them follow the second step, only ahead, only when `_edges` says it is a real step and only up to 52 degrees of slant from where the keys point (squeezed more sharply along a side wall the player climbed halfway and the camera trembled without end). Do not raise the 0.4 m itself. Test: `signal_box_stairs_test.gd`.

**What stops the player must fit what is drawn, with smooth sides.** The wagon graveyard kept the boxes of the JS export: up to 1 m of invisible wall, and a turned wagon made of a staircase of straight boxes, where the player stood still. Turn one box instead, and keep one width along a side (8 cm of ledge between two boxes catches). `Depot6Wrecks.solids`, test `depot6_graveyard_walk_test.gd`.

**PNGs used in 3D must import with `mipmaps/generate=true`**, otherwise they shimmer at distance even with `texture_filter=2` (#497; project default now set in `[importer_defaults]`).

**A number a shader feeds into `hash()` must be a `varying flat`.** Blended between corners, even a constant (the size of a face) gets rounding noise; the hash blows it up and the stains of long faces jump with every camera step (the transfer table's deck, `prop_photo.gdshader`). It looks like two surfaces fighting, but it is not.

**Two drawn faces in one plane, looking the same way, flicker** when they are painted differently: the graphics card picks another one at every camera step. Paid for at the joints of the depot 6 sheet garages (side wall ends in the plane of the facade) and along the foot of every hall (floor edge in the plane of the outer wall). Let one of them stop 2 cm short, or stand 2 cm proud; keep the collider as it was. `depot6_garages_test.gd` checks both places.

**A deck or floor that reaches a building's outer edge lies level with the bricks** and flickers through them as a band across the facade (the workshops' west wall, two storeys). `Depot6Levels.off_facade` pulls such edges 5 cm into the wall; any other box inside a hall must stop short of the outer face too.

**A box that ends exactly at a ground hole flickers.** The ground layers (`areas_and_roads`, 0 to 0.05 m) are cut at the hole too, so their cut edges lie in the same plane as the box's face (the coping of the transfer-table pit). Let the box hang over the hole by 2 cm (`copingLip` in `shells.json`).

**The walkable mesh sometimes never joined the map when a place was loaded again** (Godot 4.8's threaded navigation update): guards stood at (0, 0, 0) all raid, no error printed. The threaded update is now off for the whole project (`project.godot`, `[navigation]`, #1060); never switch a map over while the game runs: a threaded build in flight at that moment is stranded and the map never changes again.

**`Object3D.position` is read-only in three.js.** It is defined with
`Object.defineProperties` and no writable flag, so `Object.assign(mesh, { position: ... })`
throws in a module (strict mode) and takes the whole page down. Always `position.set(...)`.
The same goes for `rotation`, `scale` and `quaternion`.

**The player's position is his eyes, 1.7 m up.** Anything at ankle height (the dog) can
never get closer than about 1.7 m in straight 3D distance, so with a 1 m catch range the
chase was unloseable. Compare distances involving the player **on the ground plane**
(`guardAI.js` has `groundDist` for this).

**A closed room plus a far camera means you see the back of a wall.** Clamp any orbit
camera inside the room it is looking into.

**A page that fails silently looks like a black screen.** Keep the plain (non-module)
script in the HTML pages that catches `error` and `unhandledrejection` and prints the
message on screen. A readable error beats twenty minutes of guessing.

**State that lives in a module survives between raids.** Guards, timers and prompts kept
their old state on the second raid (#82). Anything that should start fresh each raid needs
an explicit reset when the scene starts.

**Three.js is pinned to 0.160.0** in the import map in `index.html`. If you bump it, bump it
everywhere at once.

**Build scripts that read from git do not see your working tree.** A fix that is not
committed is not in the build or the check. Commit, then build.

**A hidden browser draws no frames.** When the Claude app window (or its browser pane) is
not on screen, `requestAnimationFrame` never fires, so key presses move nothing and every
"the player didn't move" test is meaningless. Count frames first; with 0, test without
movement and say so.

**Agents in `.claude/agents/` load when a session starts.** A session opened before an agent
was merged (or before `git pull`) can't use it. Open a new session.

**Anything that expires on screen counts game time, not the computer's clock.** The noise bar forgot a silent dog
(`dogStale`, `noise_bar.gd`) by `Time.get_ticks_msec`, while tests step game time: one stall of a loaded machine
emptied the bar (#986). Add up `delta` instead (#991). The same went for a guard's claim on the eye's tick
(`eyeClaimSeconds`, `guard_brain.gd`): a stall or a pause gave it to a farther guard (#994).

**Measure draw calls only when Godot's log says "Forward+".** On a machine without Vulkan drivers Godot silently falls back to OpenGL (the log then names the Compatibility renderer), and that renderer reports about 200 more draw calls for the same view (plots at night: 639 instead of 426, PR #1011). Numbers taken that way cannot be compared with the limits in `docs/RULE_DETAILS.md` or with other PRs. On a Linux container `apt-get install -y mesa-vulkan-drivers` gives a software Vulkan that is enough for counting.

**Take pictures only in Forward+ too.** The whole road of #1189 was painted and judged on pictures from the OpenGL fallback; there lamps are brighter, haze thinner and the glow of the town is missing, so in the game the wood was a grey-black haze. In the cloud `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json` gives Forward+ in software; `python godot/tools/quiet.py` sets it by itself when that file is there and no driver was chosen (`QUIET_NO_LAVAPIPE=1` stops it). Read the renderer in Godot's first line before you believe a picture.

**A body moved by script is not where physics thinks it is until the next tick.** A friend's guest took the scrap cart off the bike's hook and asked the host for the handle: in that round trip his own player was shoved by the cart's old place into the bike, and the grab said "no room". A collision exception until the host answers (`cart_room.gd` `hold_off`; `net_bike_cart_test.gd` part c).

**"Offline" does not yet mean "mine again".** A guest's own save got the host's scrap cart, load included: the room closed, `net_state` restored the guest's state at once, but the cart still stood where the room had it, and its next write (a physics tick, or `release()` in `_leave_room`) took `_link() == null` for "my own cart" and saved it. What a guest borrows from a room needs its own flag, set on joining and cleared only after his own has been put back (`cart_room.gd` `borrowed`; `net_cart_leave_test.gd` part 1).

**A test that walks the player round depot 6 must switch the guards off**, unless it is about them. They draw new places every run, so the test fails only now and then: a guard hears the runner and cuffs them (held still, then sent off the other way), or the runner lands on his dog's back (0.6 m). Right after `add_child`: `_map.guards.process_mode = Node.PROCESS_MODE_DISABLED` (`depot6_walks_test.gd`); `roll_places = false` alone only keeps them on their own rounds.

## Decisions about the guard, as built

The four questions that were open in `docs/NPC_RAILWAY_GUARD.md` were settled by the code:

1. **Bribe:** money (`bribePrice` in `src/data/guards.js`). The sausage is for the dog.
2. **Being caught:** drops about half the bag, it is not an instant fail (#76).
3. **Reporting:** no, the guard does not raise Heat. Heat comes from smoke, noise, the shady
   buyer and the elevator.
4. **Dog memory:** no, the dog does not remember being fed.

Any of these can change if playtesting says so; open an issue first.
