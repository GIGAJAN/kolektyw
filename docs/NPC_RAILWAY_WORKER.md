# NPC: the railway worker (pracownik kolei)

**Status: DRAFT.** A model, a data file, a viewer page, and (`src/raid/workerAI.js`) one worker in the depot raid who tells the guards about thefts he sees.
Look at him: open `tools/worker-room.html` (served locally, e.g. `python -m http.server 8123`, then `/tools/worker-room.html`).

## Who he is

An ordinary railway technical worker at the depot: a man of 40-55, average looks, a face rolled at random.
He is neutral to the player and harmless: **no weapon, he cannot attack, he never chases.** His one power is
that he tells the guards.

## Look

- Navy quilted jacket (kufajka) with broad shoulders and a longish torso, baggy quilted trousers (thick thigh, slimmer
  shin, knees a little bent at rest) over chunky dark boots. Hip height is about 0.51 of his height.
- Hi-vis vest over the jacket: washed-out dirty orange with two dull grey reflective stripes (never neon).
- Hard hat, faded white or faded orange. Work gloves or bare hands. Sometimes a small notebook in the vest pocket.
- Random per spawn (`rollWorkerLook` in `src/data/railWorker.js`): height 1.70-1.82 m, build thin / average / with a belly, age 40-55,
  and a face rolled from big, few features so five men in a line are told apart at 5-10 m:
  head width 0.85-1.15x and length; jaw narrow / square / round (a round jaw or a belly gives a double chin);
  nose small / long / wide and flat / big red drinker's nose; eyebrows thin / bushy / grey / dark / joined;
  facial hair none / stubble / thin moustache / big walrus moustache / short full beard / grey stubble;
  ears that sometimes stick out; thin dark glasses on about a third; ruddy cheeks on some; hair under the hat
  dark / brown / grey / salt-and-pepper / dull ginger, or a bald back of the head; five-plus skin tones.
  Warm and low-poly, never a caricature (moodboard section 9).
- A random name per raid, `rollWorkerName()`: plain everyday Russian name, patronymic, surname and a short nickname.
- Colours: see the palette in `docs/MOODBOARD.md` (railway worker rows).

## Behaviour

| State | What he does |
|---|---|
| **Wander at the wagons** (default) | Ambles (about 1.1 m/s) along the wagons, stops to inspect a wheel or axle box (10-25 s), looks around. |
| **Pee break** | Every 3-5 minutes of game time he walks to the bushes and stays 25-40 s (back to the player, hands at the belt, head tipped up), then returns. Warm humour, nothing shown. |
| **Neutral** | Ignores the player. Does not block, does not talk. |
| **Sees a theft** | If he SEES the player picking up scrap in view, he points, shouts ("Hej! Ochrona!") and hurries (about 1.6 m/s) on foot to the guards' hut. |
| **Reports** | At the hut he tells the guards. The guards switch to alert / search at the spot of the theft. |

Decided by the team:

- **He reports every time** he sees a theft. No once-per-raid limit: each seen theft is a new trip to the guards.
- **He cannot be bribed.**

Other rules: he never fights and never chases; if the player blocks his way he walks around; he can be avoided
by timing his pee break (he does not see anything while he is at the bushes).

## What is in the draft

- `src/data/railWorker.js`: colours, look ranges, speeds, routine timings, name roll.
- `src/raid/workerModel.js`: `createWorker(seed)`, `animateWorker(w, dt, moving, speedScale)`,
  `setWorkerPose(w, 'idle' | 'inspect' | 'pee' | 'alarm')`.
- `tools/worker-room.html`: viewer with all poses, walk speeds, a 5-person line-up and a "day in the life" demo
  with a placeholder player box. The demo's "does he see it" check (distance under 6 m and inside a wide cone
  in front of him) is **fake**.

## Godot

His look and movement are ported (#1102); he stands in no place yet and has no walking, sight or sounds of his own.

- `godot/scripts/npc/railway_worker.gd`: `RailwayWorker.create(seed)`, `play('idle' | 'walk' | 'inspect' | 'pee' | 'alarm')`,
  `speed_scale` (1 = 1.1 m/s), `looks_back`, `set_head_yaw()`, `set_draw_range()`. He faces -Z.
- `worker_look.gd` rolls the look and the name from the seed (ranges and chances: `godot/data/railWorker.json`),
  `worker_body.gd` and `worker_face.gd` build the shapes. A seed gives another man than the same seed in JS.
- Different from JS on purpose: the body's height comes from where the soles really are, so the lower boot stays exactly on the floor
  (the JS formula let the boots sink about 1 cm at a brisk walk).
- Look at him: open `godot/scenes/npc/worker_viewer.tscn` and press F6 (1-5 = views, Space = new men). Pictures: `docs/img/worker-godot-*.png`,
  made with `godot/tools/worker_shot.gd`. Test: `godot/test/worker_model_test.gd`.

## Sounds (draft)

`src/raid/sounds/workerSounds.js` (recipes in `workerRecipes.js`, tunables in `WORKER_SOUNDS` in `src/data/railWorker.js`),
modelled on `guardSounds.js`: 3D sources on his body, all synthesized in code.
`createWorkerSounds(worker, scene)` returns `{ update(dt, { state, moving, hurrying, peeLeft? }), say(lineKey), stop() }`
with `state` = `'idle' | 'inspect' | 'pee' | 'alarm'` (the same names as the poses); `say('alarm')` is "Hej!" then "Ochrona!"
(also `'hej'`, `'ochrona'`, anything else is a mutter). He makes:

- boots on gravel, one step per footfall of his walk cycle (so the pace follows his speed, amble or hurry);
- a quiet tuneless whistle every 20-40 s while he works at the wagons, now and then a cough, a throat-clear or a sigh;
- a knuckle tapping the axle box while he inspects (every 2.5-5 s);
- the pee break: a zip, a soft trickle on leaves for the whole break, a sigh, a zip (pass `peeLeft`, seconds left, to land
  the sigh and the second zip before he walks off);
- the alarm: a startled "Hej!" and 0.9 s later a hurried "Ochrona!", in his own pitch (90-130 Hz, `look.voicePitch`).

Everything is quiet on purpose: the fairness rule is that you hear NPCs before you see them (about 15-20 m). The viewer has a
`dźwięk: wł/wył` button (audio starts on the first click) and plays them with the poses, the walk and the day-in-the-life demo.
Not yet listened to by a human: levels (the whistle especially) will need tuning by ear.

## Still to do for real integration

1. Spawn near the wagons (`src/raid/depotWagons.js`, `src/raid/depotTrain.js`) and give him a patrol / nav graph
   (wagon stops, a bush spot, a route to the guards' hut).
2. A routine runner using `WORKER_TUNING` (inspect, pee-break timer, walking).
3. Real detection of "player is stealing in view" (line of sight, light, distance): the stealth agent's job.
4. Hand-off to the guard AI in `guardAI.js`: after he arrives, guards go to alert / search at the theft spot.
5. The speech bubble in the HUD style. (Sounds: see below, drafted.)
6. Decide what counts as "stealing" (any scrap? only from certain heaps?).

## Open questions

- Can the player scare him off (flashlight in the face, throwing something) so that he drops the report, or is he only avoidable?
- Is there more than one worker per raid, and does each have a fixed wagon?
- How long does a trip to the hut take at most, and can the player intercept him on the way?
- Does he report from far away (shouting) or only after reaching the hut?

## How the railway worker sees

Code: `src/raid/workerSight.js` (`createWorkerEyes`), numbers in `src/data/workerSight.js`. Same eye maths as the guards.

- He is a sober man in the dark with no torch, and he is not hunting anyone. So he sees **less far than a guard** (12 m, a guard 20),
  looks through a **narrower cone** (50 degrees, a guard 70) and needs about **1.2 s** of clear view to be sure (a guard is quicker).
  He forgets faster (half a second per second of lost sight).
- Light matters like for a guard: you in a lamp's light or a guard's torch beam are seen from about 10 m, an unlit player only from 2-3 m.
  Sharp straight ahead, weak at the side (a walking player 40 degrees off to the side takes much longer), nothing behind him.
  A wagon, wall or crate in the line hides you. He sees nothing while he is at the bushes (`pee`).
- **Only a theft makes him report.** Walking around in his view means nothing. If you take an item while he is sure of you
  (or lost sight of you less than 1.5 s ago, so ducking behind a crate right after grabbing does not save you), he reports: every time, no limit.
  Cutting with the grinder in his view counts the same way.
- **Hearing never makes him report.** A noise (grinder, gate, door...) only makes him turn his head toward it for 3 s.
- Hiding spots: behind a wagon or crate, lying under a wagon (cuts visibility), going dark, staying 12+ m away, or timing his pee break.

## In the depot (workerAI.js)

One worker per raid (new seed = new face and name each raid). He walks the guards' nav graph between 6 work spots beside the wagons' bogies, inspects each for 10-25 s,
and every 3-5 min walks to the grove at (-11, 6) and pees for 25-40 s with his back to the yard (he sees nothing then). If `eyes.noticeTheft()` is true on `raid:took` or the grinder,
he points and shouts ('Hej! Ochrona!') for 1.5 s, hurries (1.6 m/s) to the nearest guard who is not already hostile and out in the yard, and within 3 m tells him
('Panie, tam kradną złom!', `GuardPost.reportTheft(spot)` puts the guard in `assist` towards the spot). No free guard: he waits at the hut door. Every seen theft is a new report.
He has no collider (does not block you). Friends see him through the `gsnap` snapshot; a friend's own thefts do not reach the host's worker yet.
Test hooks (`?debug`): `__z.worker.debug.teleport(x, z, yaw)`, `.pee()`, `.peeNow()`, `.work()`, `.info`.
