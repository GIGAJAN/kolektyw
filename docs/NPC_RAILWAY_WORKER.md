# NPC: the railway worker (pracownik kolei)

**Status: DRAFT.** A model, a data file and a viewer page. He is not in the raid yet.
Look at him: open `worker-room.html` (served locally, e.g. `python -m http.server 8123`, then `/worker-room.html`).

## Who he is

An ordinary railway technical worker at the depot: a man of 40-55, average looks, a face rolled at random.
He is neutral to the player and harmless: **no weapon, he cannot attack, he never chases.** His one power is
that he tells the guards.

## Look

- Navy quilted jacket (kufajka), navy trousers tucked into dark boots.
- Hi-vis vest over the jacket: washed-out dirty orange with two dull grey reflective stripes (never neon).
- Hard hat, faded white or faded orange. Work gloves or bare hands. Sometimes a small notebook in the vest pocket.
- Random per spawn (`rollWorkerLook` in `src/data/railWorker.js`): height 1.70-1.82 m, build thin / average / with a belly,
  clean / stubble / moustache (thin or thick), eyebrows, nose size, skin tone, hair grey at the temples, age 40-55.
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
- `worker-room.html`: viewer with all poses, walk speeds, a 5-person line-up and a "day in the life" demo
  with a placeholder player box. The demo's "does he see it" check (distance under 6 m and inside a wide cone
  in front of him) is **fake**.

## Still to do for real integration

1. Spawn near the wagons (`src/raid/depotWagons.js`, `src/raid/depotTrain.js`) and give him a patrol / nav graph
   (wagon stops, a bush spot, a route to the guards' hut).
2. A routine runner using `WORKER_TUNING` (inspect, pee-break timer, walking).
3. Real detection of "player is stealing in view" (line of sight, light, distance): the stealth agent's job.
4. Hand-off to the guard AI in `guardAI.js`: after he arrives, guards go to alert / search at the theft spot.
5. Footsteps and a shout sound (moodboard sounds section first), the speech bubble in the HUD style.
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
