# The OKT guard and his dog

> Enemy design for **#27** (guard with patrol route and flashlight cone), met at the **railway depot** (#22).
> Build him in **M4**. This document is the agreed design, so nobody has to invent him twice.
>
> To look at him now, open `tools/guard-room.html` (character viewer, needs #42 for the grey room)
> or `tools/guard-test.html` (the depot, with the shakedown and the dog).

## Who he is

Thirty years on the same stretch of track, for an invented service: **ОКТ — Охрана Колеи и Транспорта**
(invented on purpose, so we are not putting these words in a real service's mouth). The state stopped
paying on time about two years ago, so he drinks on shift and nobody checks.

He is not a professional. He is a worn-out man with a flashlight, a dog and a uniform he half still wears.
He does not arrest people — **he negotiates with them**. That is the whole character in one sentence.
If the negotiation fails and you are standing within reach, he **reaches for his baton**.

He is dangerous **not because he is good at his job**, but because he is loud. When he starts shouting, the
noise meter goes up and the dogs wake. He is the cheapest way for the player to lose a raid without ever
being touched.

## Why he works as a *game* element

A drunk guard is not a weaker guard — he is a **different** guard. That is the point of him.

| | A sober guard | This one |
|---|---|---|
| Noticing you | fast | slow (long reaction delay) |
| Flashlight cone | narrow, aimed | wide and **swaying** |
| Chasing | steady | short, wheezy, gives up |
| Memory | searches the area | forgets, wanders off |
| What beats him | line of sight | **timing and sound** |
| Can be bought off | no | **yes, and he asks first** |

He talks to himself constantly and his keys jingle, so **you always hear him before you see him**. That is
the fairness contract: if you got caught, you were not listening.

## His name: roll it per raid

Give him a **random Russian name every raid**. Same man, new nameplate — it costs nothing and the players
will start telling stories about which one caught them. Pick one from each column:

| Имя | Отчество | Фамилия | Zdrobnienie |
|---|---|---|---|
| Виктор | Степанович | Кабанов | Витёк |
| Аркадий | Палыч | Сухарев | Аркаша |
| Геннадий | Фёдорович | Щукин | Гена |
| Николай | Трофимович | Бурый | Колян |
| Семён | Игнатьевич | Кривошеев | Сёма |
| Валерий | Петрович | Дроздов | Валера |
| Пётр | Савельевич | Тулупов | Петрович |
| Михаил | Остапович | Зябликов | Мишаня |
| Леонид | Кузьмич | Пахомов | Лёня |
| Анатолий | Егорович | Шишкин | Толян |

Notes on the names:

- **Палыч** is the spoken short form of *Павлович*. Keep it — it instantly sounds like a man nobody has
  addressed formally in twenty years.
- **Кабанов** (from *кабан*, boar) and **Сухарев** (from *сухарь*, a dried rusk) happen to fit the two body
  variants exactly. Use them as the defaults and randomise the rest.
- The player learns his name because **he demands it himself** during the shakedown: *«Для тебя — Пётр
  Савельевич!»* No name tag needed, no HUD label.

**Dog names:** Шарик, Бим, Полкан, Тузик, Найда, Дружок, Жулька, Пальма, Байкал, Гром.

## How he looks

At our polygon count you cannot show "ruined by life" with a face. It has to be **silhouette and walk**.
Build the body out of boxes and cylinders like everything else, and let the proportions do the work.

**Both variants ship.** Roll one per depot, so the players never know which they are getting.

| | 🫧 **КАБАН** (the swollen one) | 🦴 **СУХАРЬ** (the dried one) |
|---|---|---|
| Torso | barrel trunk, wider than the hips; quilted jacket hangs **open** | narrow box, shoulders dropped |
| Belly | a real beer drum under a grey sweater: swells from the chest, widest just above the belt, tucks back in under it so it overhangs the belt and half hides the buckle. The jacket won't close: the belly pushes the two flaps apart and they wrap round its sides, then hang straight down. One shape, not a ball stuck on a box | none; belt wrapped nearly twice, fabric bunched |
| Limbs | thin cylinders under a heavy middle | long rope-thin cylinders, hands too big |
| Head | small, sunk into the shoulders | gaunt and long, hollow cheeks |
| Hat | railway peaked cap, sits crooked | fur ushanka, flaps tied up on top |
| Speed | **slow**: patrols at 1.05 m/s, turns like a barge | **quick**: patrols at 1.6 m/s, turns fast |
| Baton | slow windup (0.85 s) and recovery (1.0 s), hits hard (40) | fast windup (0.30 s) and recovery (0.5 s), hits softer (11) |
| Face colour | red-purple, swollen nose, broken capillaries | grey-yellow, eyes in sockets |

Both share the marks of thirty years outdoors, and these read instantly at a distance:

- **Forward head and rounded shoulders.** He never stands straight.
- **A bad knee.** One step shorter than the other, so the walk cycle is uneven — you can recognise him by
  his footsteps alone.
- **Weathered head, pale neck.** Face and hands dark, everything the collar covered still pale.
- **Thick knuckles**, hands slightly too large for the arms.

### The uniform (late-Soviet / 1990s guard kit)

**Late USSR and the Russian 1990s, not the tsarist era.** An earlier version had a tall flared cap with a
red band, an olive greatcoat with lapels, a gilt shoulder board and brass buttons, and it read like a
toy soldier from *The Nutcracker*. What we want is issued, dark, dull and worn out.

| Piece | Note |
|---|---|
| **Hat (КАБАН)** | **Railway peaked cap, 1980s pattern**: low navy crown with a slight saddle, black band, black lacquered peak pulled down over the eyes, gilt chin cord, small wings on the crown, oval cockade |
| **Hat (СУХАРЬ)** | **Fur ushanka**, fake fur, ear flaps tied up on top, a small cockade on the front. Tells the two apart by silhouette alone, even in the dark |
| **Jacket** | black-navy **quilted work jacket (бушлат) on a zip**, the kind issued to every guard and stoker. Quilting stitched all the way round, zip open at the throat |
| Collar | fake-fur collar, points falling forward |
| Collar tabs | one, with the hammer-and-wrench pin. **The other fell off years ago** — the missing piece is the whole story |
| Patch | cheap **yellow-on-black ОХРАНА** patch on the left chest |
| Pockets | two lower patch pockets, one flap torn and hanging |
| Armband | blue with a yellow stripe, on the left sleeve |
| Sweater | knitted, civilian, rolled up at the neck under the jacket |
| **Trousers** | **tracksuit bottoms** with two white side stripes, not regulation. The hem bunches over the boot |
| Belt | plain, with a dull steel buckle |
| Boots | unlaced, tongue flapping; felt slippers if he is in his hut |
| Keys | a bunch at the belt. He jingles before you ever see him |
| Whistle | on a cord round his neck. He never blows it |
| Medals | only a crooked "veteran of labour" pin. The rest are in a drawer at home |

### The face

At this polygon count nothing subtle survives, so the drinker's face is spelled out in
small flat shapes, each one set onto the curve of the head.

| Feature | 🫧 КАБАН | 🦴 СУХАРЬ |
|---|---|---|
| Eyes | yellowed whites, pupils drifting inward, heavy lids over the top half, bags with a fold under them, crow's feet | same |
| Brows | knitted **down** — angry, with two frown lines between them | lifted **inward** — sad |
| Nose | big, bulbous, red tip, nostrils | thinner and longer |
| Cheeks | burst capillaries, dark red veins | sunken hollows under a cheekbone |
| Moustache | thick walrus moustache, ends hanging past the mouth | thin |
| Mouth | slack, corners turned down, thick lower lip | hangs open, **one gold tooth** |
| Chin and neck | stubble, double chin, rolls of neck at the back | stubble |
| Hair | grey at the temples and across the back, under the hat | same |
| Ears | too big, sticking out | same |

The head is deliberately a touch large for the body: it reads better at a distance and
leaves room for a face you can actually see. His head also lolls a beat behind the body
when he sways, because he is not entirely in command of it.

The half-uniform is the most important visual idea in this document. It tells the player the whole story of
this place — the state is gone, the man is still standing at his post — without a single line of text.

**Props:** a long metal **flashlight held in his left fist**, pointed ahead (the beam comes out of its lens),
a black rubber **baton in his right fist**, a bottle in the pocket, a whistle he never blows, a huge bunch
of keys that jingle as he walks (free audio telegraph), and the dog's lead **tied to a ring on his belt**,
because both hands are busy.

**Which way is forward:** the guard model faces **+z** (face, toes, torch, baton, line of sight); the dog
model faces −z. An earlier build mixed these up and the guards walked backwards with the beam out of their
backs, which is why from up close you only ever saw the back of a bare head.

### Flat colours to start from

```
jacket        #262a31      jacket, dark   #1a1c21
fur collar    #4a4038      ushanka fur    #6a6054
cap crown     #1d2129      cap band       #111214
patch text    #c9a93a      armband        #2c3a63
tracksuit     #1f2433      boots          #1a1816
skin, swollen #a8604c      skin, dried    #8d7059
baton         #1b1b1d      flashlight     #ffe3a8  (warm beam)
dog           #6d5a42      bottle glass   #42603c
```

## The dog

The dog is not decoration — **it fixes his weakness**. He is slow and half-blind; the dog has the nose and
the ears. Together they are a real threat; alone, neither is.

- **Smell does not need line of sight.** Hiding behind a crate stops the man but **not** the dog. This is
  the whole reason the dog exists: it forces the player to keep moving instead of camping in a corner.
  **Godot balance (#545, `godot/data/dog.json` "smell"):** the flat 22 m was too sharp in the first playtest. The nose now reaches
  **6 m** when you are crouched and still, **9 m** creeping crouched, **14 m** standing or walking, **18 m** running or sliding; every
  wall between you thins it to **x0.6** (two walls at most). The dog must keep the scent for **1.2 s** before it whines (was 0.6). Hearing
  is unchanged. The dog has a small body (0.3 x 0.6 x 0.8 m, physics layer 3) that the player's body cannot walk through; the guard,
  his path and every ray ignore it. It is **no step up** (#1267): you can land on its back, but a jump or a climb from there reaches no
  higher than from the ground (`player_dog_step.gd`).
- **On the lead** (default) the dog pulls toward anything it smells and drags him off his patrol route. You
  hear the dog whine and growl *before* the man notices anything. He swears at it and gets yanked around.
- **Off the lead** the dog is **faster than a sprinting player** and **bites** (about every second,
  −12 health a bite) until it tires, you pay the man, or a sausage lands. He only lets it go if he has
  **seen you and you ignored him for 15 s** (see *Summon* below), so the dog is the punishment for
  hiding from him, not for being spotted. At zero health: **POGRYZIONY**, the raid ends.
  Still no shooting, still no killing: a bitten player limps home.
- **Godot, off the lead (#769, `godot/data/dog.json` "loose"):** after **3 s** of chase with you in sight without a break
  (`guard_brain.json` `releaseDogAfter`; no summon in Godot yet, a staggered guard cannot do it) the dog runs after you at **6.6 m/s**,
  barking (other guards hear it and come). It follows by sight, then your trail for **4 s**, then goes to where the trail ends; with no
  contact for **8 s**, or after **16 s** (tired), or when you are cuffed or its man gives up, it trots back. **1.1 m** from you it stops and
  snarls and bites (below). A shut door, a ladder, a wagon or a ledge stops it: it waits there barking while it
  still smells you. A sausage pulls it off the chase (12 s), then it goes back to its man, and is not sent again for **20 s**.
- **Godot, the bite (#770, `dog.json` "bite"):** **10 leg HP** a bite, then every **2.5 s** while you are within **1.7 m**; while it has
  hold you move at **half speed**, so you cannot run clear of it (sprint 3.25 m/s against 6.6). The hold ends at once with a sausage,
  a ladder or a ledge being climbed, a thrown stone, can or bottle that hits it (it keeps off **4 s**; look down at it to hit it at
  your feet), the cuffs, or its tiring (up to **6 bites** in one release if you do nothing). No bites while you are cuffed or
  knocked out. 0 HP in legs and arms is the usual knock-out.
- **Godot, the legs:** on the lead the dog animates from the ground speed it really covers (a running guard drags it), and it trots back to him at **6.0 m/s** (`dog.json` `returnSpeed`).
- **Sausage beats the dog.** Throw колбаса, the dog goes for it, loses your scent — and on the lead, drags
  the man with it. One throw buys you about twelve seconds.
- The dog is old too. It tires after about sixteen seconds off the lead.
- **Rare variant:** sometimes he walks with **an empty lead** and talks to the dog anyway. Say nothing about
  it, explain nothing. Players will work it out and it will stay with them.
- **No dog at all (50/50, rolled every raid for each guard, `dogChance` in `src/data/guards.js`).** Then
  there is no nose: crates and bushes really hide you, and a sausage does nothing. He never mentions a dog
  (lines about Шарик are skipped), the summon prompt says *«inaczej sam po ciebie przyjdzie za N s»*, and when
  the time runs out he shouts «Я тебя предупреждал!» and comes after you himself. His kennel by the hut
  stays empty. For testing: `?debug&scene=depot&dogs=all|none|one`.

## Starting numbers (these belong in `src/data/`)

Guesses, not gospel — balance them by playing.

```
GUARD
  hearingRadius      18 m (walking)  /  30 m (running or cutting)
  viewDistance       20 m — the torch reaches further (beamLength 12 m of visible cone, light 34 m)
  summonTime         15 s — after he sees you, to walk up and pay. After that it is too late to deal: the dog comes off the lead and paying stops working for this encounter (HUD: «Za późno na układy»)
  coneAngle          70°   — wide, because he is not aiming it
  coneSway           ±25° over 4 s
  reactionDelay      1.8 s — a sober guard would be 0.4
  chaseSpeed         2.6 m/s — slower than a sprinting player
  chaseMaxTime       7 s
  giveUpTime         5 s after losing sight
  memoryTime         20 s, then back to patrol
  drinkBreak         every 25–40 s, lasts 4 s, beam drops to the ground

HUT (HUT_TUNING, rolled once per raid)
  vodkaChance        10% — both guards at the table with a bottle, TV and radio on
  asleepChance       20% — one guard asleep on the sofa, his dog asleep at his feet
  wakeWalking        2 m walking / 9 m running wakes the sleeper; his dog wakes at 1.6 m
  vodkaHear          4 m walking / 12 m running; walking in through the door = seen
  vodkaDogSmell      3.5 m — the dogs on the floor still have noses
  noiseOnShout       +30 — this is how he really hurts you
  bribePrice         40 money, or 1 bottle of vodka
  beatPrice          60 — if you stood in front of him and didn't pay, the price goes up (not payable at all once the 15 s are over)
  hitReach           1.5 m — how close he must be to land the baton
  windup             0.5 s with the baton raised: the cue to step back (swingTime / recoverTime can be set per body too)
  recoverTime        0.7 s before the next swing
  hitDamage          22 per blow; you have 100 health in the depot

  per body (overrides the numbers above)
    КАБАН            walk 1.05 · chase 4.6  · windup 0.85 s · recover 1.0 s · hit 40
    СУХАРЬ           walk 1.6  · chase 5.4  · windup 0.30 s · recover 0.5 s · hit 11
    (the player walks at 4.0 and sprints at 6.5: walking loses to both, sprinting beats both)

DOG
  smellRadius        22 m — ignores walls
  hearingRadius      35 m
  unleashedSpeed     4.2 m/s — faster than the player
  barkNoise          +25
  sausageDistract    12 s
  tireTime           16 s
  biteDamage         12 per bite, one bite every 1.1 s
```

## How he behaves

| State | What he does | What the player hears | How to get out of it |
|---|---|---|---|
| **Patrol** | Walks his route, sways, light wanders, dog pulls | Muttering, keys, dog panting | Stay out of the beam; listen for the keys |
| **Drink break** | Stops, beam drops to the ground | A sigh, a swallow | **Free window** — move now |
| **Smoke break** | Every 35–60 s of patrol he stops, **switches his torch off** and lights a papirosa: a drag every few seconds, the tip glows, smoke drifts up. Sees only about a third as far. About 10 s | A match struck, a long exhale, «Так... перекур.» | **Free window**, like the drink break: slip past in the dark. Come close or make noise and he's suspicious at once |
| **Suspicious** | Stops, shouts into the dark, sets the dog sniffing | Shouted questions | Freeze, or feed the dog. He gives up on his own |
| **Summon** | He has seen you. Stops, keeps the torch on you and calls you over; **noise jumps**. A **15 s countdown** shows on screen; the dog strains at the lead | «Иди сюда!», barking | **Walk up to him and pay 40 (E).** Ignore him for 15 s and it is **too late**: «Поздно!», the dog comes off the lead and bites, and paying no longer works (the prompt turns into «Za późno na układy») |
| **Shakedown** | You came to him. Blocks your way and names his price. The countdown is paused | The negotiation, below | Pay. Walk off and the countdown carries on. Stand there and don't pay and he reaches for the baton |
| **Chase** | Only after the countdown ran out. Short heavy run behind his biting dog; when he reaches you there is no more talking, he goes straight for the baton | Wheezing, swearing at his knee | Keep running; throw sausage |
| **Staggered** (Godot, #758) | A glass bottle on the head, never anything else: he stops 2.5 s, sways with a hand to his head, sees, hears and catches nobody; then runs to where it was thrown from and searches, jumpy. Not again for 10 s, and a bottle that breaks on him in that time does not call him off the search (others still hear it). Numbers: `stagger` in `godot/data/guard_brain.json` | Glass smashing | Your window: get away. If he sees you on the way he gives chase again |
| **Beating** | Raises the baton slowly over his head, brings it down fast. **Only** when you stand in front of him in the shakedown and don't pay. Spotting you is never enough | «Получай!», the dog barking | **Step back while the baton is up** and he hits air. Or pay 60 (E) — unless the 15 s already ran out. Or walk off: the countdown carries on. At zero health: **POBITY**, the raid ends |
| **Gives up** | Stops, wheezes, drinks, wanders back | Self-pity | Over — but he stays alert for a while |
| **Asleep** | 20% of raids: one of them sits asleep on the sofa in the hut, chin on his chest, torch in his lap, his dog asleep at his feet | Snoring, mumbling in his sleep, the radio | Don't walk right up to him and don't run nearby. The confiscated coil by the TV is yours if you're quiet. Woken: «А?! Кто здесь?!» and he comes out after you |
| **Vodka** | 10% of raids: both guards at the table in the hut with a bottle, the TV on, dogs lying by the stove | Toasts, arguments, glasses clinking, the TV, the radio | They're busy and loud: walk past the hut. Run near it, come close or step in through the door and both get up at once |
| **Bribed** | Turns his back, looks away | Grateful mumbling | Walk past. He does not follow |

**Hearing round a corner** (Godot, #1024): a noise behind a wall or a shut door reaches him at about a third (x0.35).
If one open doorway or gate lets it round, it reaches him at x0.63 (-4 dB, what the player hears there): a run is heard
about 19 m instead of 10 m (30 m in the open). The dog's ears follow the same rule, its nose does not. Numbers:
`cornerHearing` in `godot/data/guard_brain.json`; the test for "round a corner" is the player's (`docs/ACOUSTICS.md`).

**Half noticed** (Godot, #1092): a shape or sound he is not sure of gets a short look (2.5 s), then he walks over, eyes and torch
on the spot: he finds you, or looks round for 4 s and returns. No endless stare. Staying still is no longer safe; creep away
as he starts. Numbers: `checkAfter`, `suspiciousMaxSeconds` in `godot/data/guard_brain.json`.

**Arm's reach** (Godot, #1085): within 0.8 m (flat, any direction, any light, nothing solid between) he feels and hears you:
after 0.6 s of game time like that he goes for you (at that range: cuffs); out of reach sooner, nothing. Meanwhile the bars go red.
So he cannot walk into you unnoticed. Not for a cuffed man. Numbers: `touchDistance`, `touchTime` in `godot/data/guard_brain.json`.

**The scrap cart** (Godot, #851): he hears it rattle like your steps (louder when loaded), and a loaded cart left standing within 8 m in his eye makes him walk up and look, once per spot. Numbers: `godot/data/cart.json`.

**Torch and cigarette.** Whenever he is at rest (a smoke break, asleep, drinking in the hut) his torch is off. He smokes on a smoke break, at the vodka table and once he's been paid.

**His beat.** Kaban walks the open yard by the hut and the front of the siding; Suchar walks round the goods shed, the train and the dead lorry behind it, inside the yard's concrete fence. Guards only use the two gates; the holes in the fence and the fallen slab are the player's way in. Both walk round the big things instead of through them, and neither can see you through the shed, the wagons, the locomotive or the lorry. The goods shed can be entered through its back door (it hangs ajar): chasing you in there, a guard and his dog go in and out through that door, never through the walls, and walk round the crates inside. Thick groves of scrub block his eyes too (not the dog's nose). His torch beam stops at walls: its light doesn't go through brick, and the visible cone ends where it hits something.

**Moonlit hall (Godot, #582).** A man in a moonlight patch of depot 6 is easier to see by the usual rule (no special case for guards):
standing still a guard with a 20 m view picks him out from about 8.5 m, against 3 m in the dark hall and 12 m in a lamp pool
(crouched and still: 5, 2 and 7.5 m); with only his boots in the light, 6 m (3.5 m crouched). Glass bars, wagons and the roof shade.

## Closing in and surrounding (#240)
Browser version only. In Godot a guard just chases and catches; bribes: "Places and bribes in Godot" below.

After the one shout (`summonStart`) he no longer calls you over from afar: he **walks up** to baton reach (state `close`,
0.75 x chase speed, quiet talk every ~3 s with the line key `close`). Numbers: `SURROUND_TUNING` in `src/data/guards.js`.
- **Alone:** straight at you. At baton reach he goes to `shakedown` (or `beat` if the alarm is up or you already ignored him).
- **With mates:** every guard closing in on the same player takes a slot on a circle round you (`src/raid/guardSurround.js`):
  two stand opposite each other, slot 0 points at your car so somebody always blocks the way out. They first stop on a 4 m ring,
  wait for each other (at most 3 s), then all step in together.
- **Paying:** from 3 m away you can already pay. In `shakedown` you get **5 s** (`bribeWindow`); the clock holds while a mate is still walking in.
- **Running:** sprint away, or get farther than `escapeRange`, and the deal is off (`overdue`): the dog comes off the lead at once, then chase.
  A chasing guard within 8 m of a player who is *not* sprinting slows down and goes back to `close` (so after the alarm the guards still surround you, then `beat`).
- The old 15 s `summon` clock is gone; `summonTime` in the data is no longer used.

### Places and bribes in Godot (#1117, depot 6)

- **Random places.** Every raid each guard draws one of eight places (works yard, behind the halls, foundry, warehouse,
  garages, wagon graveyard, station, loco shed), never two on one; Musor goes with Kapiszon. Nobody starts within 13 m of
  where you come in. `pois` and `places` in `godot/data/depot6/guards.json`, `scripts/depot6/depot6_guard_places.gd`.
- **Bribes.** Only КАБАН and СУХАРЬ, and only when you stand outside the works, the warehouse yard and the wagon graveyard
  (`bribe.noBribe`): caught there they ask for 40 rub. and give you 5 s (E). Paid: they and their dogs ignore you for 30 s
  (stepping into one of the three ends it). Not paid or no money: cuffs. Over 3 m away: chase, and no second offer from him
  until he is back on his beat. КАПИШОН and МУСОР always cuff; so do the farm and car park watchmen.
  Code `scripts/npc/guard_bribe.gd`, new brain state `shakedown`; test `godot/test/guard_bribe_test.gd`.

## What he says

The document is in English like the rest of `docs/`, but he speaks **Russian**, so his lines stay in
Russian. Polish translations are for us, not for the game.

**The rule for every line:** it must tell the player which state he is in. The player is listening in the
dark and cannot see him. A line that carries no information is wasted, no matter how funny it is.

### Patrol — bored, cold, sorry for himself. Quiet, so distance is readable.

| Russian | Po polsku |
|---|---|
| «Тридцать лет на этих рельсах... тридцать.» | Trzydzieści lat na tych szynach... trzydzieści. |
| «Зарплату не платят, а я ходи.» | Pensji nie płacą, a ja mam chodzić. |
| «Холодно, как в собачьей будке.» | Zimno jak w psiej budzie. |
| «Порядок был. При Союзе был порядок.» | Był porządek. Za Związku był porządek. |
| «Шарик, не тяни! Шарик!» | Szarik, nie ciągnij! Szarik! |
| «Ну, за здоровье.» | No to zdrowie. *(przy butelce)* |

### Suspicious — heard something, has not found you. Louder, still searching.

| Russian | Po polsku |
|---|---|
| «Кто там? Ну кто?!» | Kto tam? No kto?! |
| «Я всё слышу. У меня собака.» | Ja wszystko słyszę. Mam psa. |
| «Выходи, хуже будет!» | Wychodź, bo gorzej będzie! |
| «Шарик, нюхай. Нюхай!» | Szarik, węsz. Węsz! |
| «Думаешь, я дурак?» | Myślisz, że ja głupi? |

### Summon — he has seen you and calls you over. Shouted. This is the one that wakes everything.

In the game (`summonStart`, `summon`, and `summonLate` for the last five seconds):
«Эй, ты! Я тебя вижу. Иди сюда!» · «Сюда иди, я сказал!» · «Подойди — договоримся по-хорошему.» ·
«Ну всё... Шарик уже нервничает.» · «Считаю до трёх... Раз...». More ideas:

| Russian | Po polsku |
|---|---|
| «Стой! Стоять, я сказал!» | Stój! Stać, powiedziałem! |
| «Документы! Где документы?!» | Dokumenty! Gdzie dokumenty?! |
| «Это железнодорожная собственность! Государственная!» | To własność kolei! Państwowa! |
| «Ты знаешь, кто я такой?!» | Ty wiesz, kim ja jestem?! |
| «Для тебя — Пётр Савельевич!» | Dla ciebie — Piotr Sawieljewicz! |

### The shakedown — the heart of the character. He would rather be paid than do paperwork.

| Russian | Po polsku |
|---|---|
| «Ну что, будем оформлять? Или договоримся?» | No co, będziemy spisywać? Czy się dogadamy? |
| «Протокол — это бумага. Бумага — это время.» | Protokół to papier. Papier to czas. |
| «Я человек не злой. Я человек бедный.» | Ja nie jestem zły człowiek. Ja jestem biedny człowiek. |
| «Половину. И я тебя не видел.» | Połowę. I ja cię nie widziałem. |
| «Что у тебя в сумке? Покажи... ай, не надо. Сколько?» | Co masz w torbie? Pokaż... a nie, nie trzeba. Ile? |

### Chase — breaking up, out of air. Short lines only.

| Russian | Po polsku |
|---|---|
| «Стой... ты... стой!» | Stój... ty... stój! |
| «Я... тебя... догоню...» | Ja... cię... dogonię... |
| «Чёрт... нога...» | Cholera... noga... |
| «Шарик! Взять!» | Szarik! Bierz! *(spuszcza psa)* |

### Beating — short, angry, and only when you are in reach.

| Russian | Po polsku |
|---|---|
| «Ах ты так?!» | A, ty tak?! |
| «Получай!» | Masz! |
| «Вот тебе протокол!» | Masz tu protokół! |
| «Я тебя научу порядку!» | Ja cię nauczę porządku! |
| «Сопротивление при задержании!» | Opór przy zatrzymaniu! |

When you go down: «Вот так. Порядок.» (*No. I porządek.*) · «Будешь знать, как по путям лазить.»
(*Będziesz wiedział, jak łazić po torach.*)

### Gives up — the saddest ones. The player should feel the release.

| Russian | Po polsku |
|---|---|
| «А иди ты...» | A idź ty... |
| «Всё равно поймаю. Когда-нибудь.» | I tak złapię. Kiedyś. |
| «Мне за бег не платят.» | Za bieganie mi nie płacą. |
| «Пусть берёт. Все берут.» | Niech bierze. Wszyscy biorą. |

### Bribed

| Russian | Po polsku |
|---|---|
| «Вот это другой разговор.» | O, to inna rozmowa. |
| «Я ничего не видел. Ничего.» | Nic nie widziałem. Nic. |
| «Только не у будки, ладно?» | Tylko nie przy budce, dobra? |
| «Иди. И больше не попадайся... на этой неделе.» | Idź. I więcej się nie daj złapać... w tym tygodniu. |

Profanity is kept light. If you want him coarser, that is a dial, not a redesign — swap the words, keep one
line per state so the information still comes through.

## How he connects to consumables

He is the reason the consumables system has a job to do. He is unpaid and thirsty; the dog is hungry.

| Item | Buys you |
|---|---|
| **Водка** (bottle) | The man. Cheap at the scrapyard, but it takes bag space the copper wanted |
| **Колбаса** (sausage) | The dog. About twelve seconds, and it drags him along with it |
| Money | Both, instantly, straight out of your profit |

Four ways through one encounter: avoid them, outrun them, feed the dog, or buy the man. That weight-versus-
copper trade is exactly the decision the raid is built around.

## Who builds what

| Role | Part |
|---|---|
| 🔦 Raider | The guard and the dog: models, patrol route, cone, smell, states, chase (`src/raid/`) |
| 💰 Trader | Vodka and sausage on sale, bribe prices (`src/market/`, `src/data/`) |
| 🔥 Boss of the Cellar | Storing bottles and sausage between raids; Heat if he reports you (`src/cellar/`) |

Shared files touched: `src/data/` (his numbers, the two consumables) and `state.js` (what is in your
pockets). Agree on those in **#4** before anyone starts, or you will be merging by hand.

## The second crew: КАПИШОН and МУСОР

Two more guards walk their own beat in the north of the depot (east of the turnouts, up to the far end
and back past the water tower), **at the same time** as КАБАН and СУХАРЬ: four guards in all. No dogs,
no hut. All numbers: `GUARD_VARIANT_TUNING.kapiszon / musor` and `DUO_TUNING` in `src/data/guards.js`.

| | КАПИШОН (the young stickler) | МУСОР (the old ex-militiaman) |
|---|---|---|
| Look | thin, pressed dark-blue kit, straight cap, clean face, revolver in a holster on the right hip | wide and heavy but with a smaller belly than КАБАН, a pale unshaven face (three days of grey stubble), **small narrow cunning eyes**, grey-blue militia coat and cap, **white rubber PR-73 baton**, **handcuffs** on the left hip |
| Pace | quick, sharp eyes and ears (26 m), chases long (15 s); waits when the old one is more than 7 m behind | slow, lazy: trails the young one at about 4-6 m and takes a smoke break every 10-20 s |
| Bribe | never (by the book) | browser: yes, 60 (90 once he hits), same 15 s window; never after the alarm. Godot (#1117): never |
| Noise | walks to check it himself | does not go at first: "Капишон, проверь!" and rests, but after about 2 s of the young one checking he gets up and follows (JOIN) at 0.8 x his walk speed, stopping 3.5 m short of the spot |
| Blow | fast and light (10) | slow windup (0.7 s), hits hard (33) |

**The alarm.** КАПИШОН never shoots at once. When he sees you he walks up (APPROACH) and only from
**8 m with a clear line** does he raise the revolver (AIM, 0.8 s, the player's cue) and fire a blank into
the air: a loud bang and muzzle flash, no damage. Every guard in the depot then comes for you and **nobody
takes money until the raid ends** ("ALARM! ... żadnych układów"). If you slip out of sight while the revolver
goes up, he lowers it and keeps looking. Reload: 12 s.

**Out of reach.** A guard can only hit you with the baton or a dog bite if your eyes are less than 3 m above his feet (`reachUp`). Up a wagon or on the shed roof you are out of reach: they stand underneath and give up after a while. КАПИШОН still sees you from the yard (the roof is outdoors) and fires; a guard inside the shed can't see you through the roof.

**Handcuffs.** If you go down under МУСОР's baton, or down to anyone while МУСОР is hostile within 3 m,
he cuffs you: the "ZAKUTY" screen, the raid ends as caught, and you get a **summons to the militia**
(`state.summons`). While it is unpaid, Heat counts **+20** (`effectiveHeat()` in `src/cellar/heat.js`, shown on the
Heat meter as "wezwanie: +20"). Pay **150** at the **Komisariat** panel on the cellar's map screen to clear it.
Avoidable: his windup is slow and readable; step back while the white baton is up.

Multiplayer: the host runs all four; the snapshot carries the alarm flag, the raised revolver and the flash.

**Calling each other (#232).** When a guard shouts (summon, chase, beat, "stać!", the revolver going up), every
other guard within 20 m who is calm (rounds, smoking, drinking, checking a noise, following) answers, runs to the
spot (state `assist`, 0.85 x chase speed, up to 20 s) and looks round. If he sees you on the way he takes up the chase
like on any sighting. A guard asleep, at the vodka table or already after you does not answer. The cap gun still calls
everybody, from anywhere. Guards chasing you at the same time come from **two sides** (4 m to the side, fading out
between 8 m and 3 m from you); МУСОР no longer stands behind while КАПИШОН closes in, he comes at 0.75 x chase speed
and stops at cuffing range. КАПИШОН now closes to 5 m before he aims. No drinking or smoking while a mate within 20 m
is after you, for 45 s after any pursuit, or at all after the cap gun. Numbers: `CALL_TUNING` in `src/data/guards.js`.

### In Godot (#1105)

The pair walks the east side of depot 6 next to КАБАН and СУХАРЬ (no dogs). Code: `godot/scripts/npc/guard_duo.gd` (everything
that needs both men, host only) on top of the usual `guard_brain.gd`, which got one new state, `join`. Men and route:
`godot/data/depot6/guards.json` (`"brain"` = a man's own numbers, `"follows"` = whom he trails, `"dog": false`). Pair numbers and
lines: `DUO_TUNING` / `DUO_LINES` in `godot/data/guards.json`. Test: `godot/test/guard_duo_test.gd`.

- Ported: trailing and waiting, "Капишон, проверь!", join, smoke breaks (every 25-45 s, rarer than in the browser), idle and
  chase lines, different eyes and ears, the same in a joint raid.
- **Not ported:** the pair's bribes (in Godot neither takes money, #1117), baton blows, the revolver and the alarm shot, guards calling each other, flanking, drinking,
  resting against something while the young one checks. Catching is the usual cuffing for both.

## Cuffed: left alone (Godot, #957)
A player in handcuffs is left alone until he frees himself, alone and in a joint raid (per player):
- No chase and no second cuffing. A guard who sees or hears him turns and looks for 4 s, says «Спадай» (`Spadaj.`) and goes back
  to his beat; then not again for **30 s** (`guard_brain.json` `cuffedLookEvery`). A noise within **2 m** of him (rubbing the
  cuffs on an edge, shouldering a door) only turns a head, nobody walks over (`cuffedNoiseNear`).
- The dog is never let go at him and does not bite him. It may smell him and bark, without calling the guards to him, and it
  turns to a free man first.
- Off with the cuffs: **3 s** of grace (`freeGrace`), then the usual rules, including the usual time to be sure it is you.
- Cuffed hands pick up no scrap and tear no cable, so there is nothing to catch him at.
- The 30 s of peace after a catch stays; it only matters if he frees himself inside it.

## Two players (Godot, joint raid, #911-#913)
Only the host's guards think. They sense the guest by the same eye and ear rules as the host:
- The guest's own computer says how visible, loud and lit he is, 10 times a second (`godot/data/net.json`, `GUEST_SENSE`);
  the host takes its word. Silent for 1 s: the guest is unseen and unheard, and the guard loses him as usual.
- A guard stays with the one he started on: in a chase he never switches to a nearer player until he has lost the first.
- **Catching the guest (#912):** the same as alone. The guest sees the cuffing scene, his own bag is taken on his
  own game (gone for good, #1117), he wears the cuffs and stays in the raid; the host sees the guard walk up, cuff and say "Spadaj.". The host's
  bag, health and cuffs are untouched. The 30 s of peace is for the caught player only: the guard may still chase the other.
  A cuffed guest is left alone like a lone cuffed player (below), and only he. A guest who leaves mid-scene: the guard walks off.
- **The dog (#913):** the same nose, ears and sight for the guest, with the same numbers. A guard who chases him in sight lets
  the dog go at him, and the dog keeps the one it started on. The host's game decides each bite and the hold; the guest's own
  game takes the leg HP, the caption and the slow. A ladder or ledge, a paused screen, the cuffs, a knock-out, a sausage or a
  thrown thing that hits the dog end the hold as alone, whoever threw. With lag his game has the last word: a bite that arrives
  after he is already up the ladder does nothing. A guest who leaves or is silent for 1 s: the dog goes back.
- **What the guest hears and sees (#914):** every bark, whine, growl and yelp and the guard's "Spadaj." come from his copy of the dog and guard; his eye and noise bar have the guard's and the dog's ticks, worked out by the host's brains for him (`GUARDS.hudPerSecond`, 10 a second).

## The depot wakes up (Godot, depot 6, #1131)
The whole crew shares one hidden meter, 0-100, and three levels. Nothing on the screen says which: the world does.
Code: `godot/scripts/depot6/depot6_alertness.gd` and `depot6_alert_sound.gd`; every number: `godot/data/depot6/alertness.json`.

| Level | From | What you notice | What the guards do (4 s after the sign) |
|---|---|---|---|
| 1 Quiet | 0 | as before | as before |
| 2 Wary | 35 | 6-8 barks far off, a lamp comes on, every guard stops, swings his torch to both sides and mutters | hear x1.3, see x1.2, chases 1.2x longer, Musor smokes half as often |
| 3 Searching | 70 | a hammer on a hanging rail far off, answered from another side; all look round again, one calls, one answers; more lamps | hear x1.6, see x1.35, walk 1.3x faster, no smoking, chases 1.75x longer, two change their rounds |

- **Points:** each minute +2 (time alone stops at 45, level 2 at 17.5 minutes); a guard goes to check something +8, starts a
  chase +25 (the same guard scores the same thing once in 20 s); a guard sees that scrap is gone +3 (1 kg) to +10 (20 kg).
- **Missing scrap:** what counts is that somebody sees the empty place, not that you took it. He must be on his round, within
  8 m, looking that way, nothing solid between. He stands 3 s, says a line, goes on. Once for the whole crew. Things you threw
  out of your bag do not count. It tells him nothing about where you are.
- **On the way** to the new round the two searchers walk briskly (`routes.hurrySpeed`, 1.8 m/s). From the far end of the map
  it takes up to about 2 minutes, mostly 5 to 70 s, so the farthest may be called off before he gets there. Test in the real depot: `depot6_search_routes_test.gd`.
- **Relief:** 90 s with no new trace drops 3 back to 2 (meter 55). Never back to 1. A new raid starts at zero.
- **Level 3 rounds:** of Kaban, Suchar and Kapiszon (Musor follows him), the two nearest the last trace take the two rounds
  (`pois`) nearest to it. They walk there, and get their own rounds back at level 2.
- **Together with being jumpy** (after a search or a check) the hearing stops at x1.8 and the view at x1.5. The dog is unchanged.
- **Joint raid:** only the host counts. The guest gets the level, hears the signs and sees the lamps; one who comes late sees
  the lamps with no sound.
- **Testing (debug build, host):** F3 goes to the next level (1, 2, 3, 1) and prints the meter.
- **To plug in later:** `raise_to(level, pos)` (a shot, #1106), `trace(points, pos)` (a worker's report, #1109).
- Not counted yet: things taken out of a fuse box and catalytic converters. Test: `godot/test/depot6_alertness_test.gd`.

## Car park watchman (Godot, #863)
The night car park has **one watchman and one dog**: the depot's guard and dog (same brain, model, sounds, cuffing, bite).
Numbers: `godot/data/carpark/guards.json`, all **provisional until played**. Code: `godot/scripts/carpark/carpark_watch.gd`.

- **In the booth.** He sits inside (not drawn, window lit). He makes out only what is in front of the window, to **7 m**
  (the gate). Walking in upright by the bulb gets you seen and chased; creep in crouched along the far gatepost.
- **Out.** **1.5 s** after he has something to look into, the window goes dark and he steps out with his torch, checks,
  searches and goes back in. Every **150-240 s** he also walks one short round along the lit front row (about 50 s).
- **The saw.** He hears cutting from a point **2 m above the car**, as if it carried over the roofs. Heard at `estate_3`,
  `lot_f`, `lot_g`, `lot_i`. **`lot_l` and `lot_n` are safe**: 39-42 m away, deeper in the dark. That is a property of the place.
- **Time from the first spark until he is at the car:** estate_3 **15 s**, lot_g **20 s**, lot_i **25 s**, lot_f **27 s**.
  A cut is 14 s.
- **Under the car** your torch is on, so he sees you as far as **19 m** (24 m with his torch on you) on the free side.
  Staying put at estate_3 he grabs you after 11 s, before the cut is done.
- **The dog** lies on a **5 m** chain pegged east of the booth, away from the gate. Creeping past the gate is 10 m from it
  (it smells a creeping man at 9 m). It barks, which brings him out; in a chase he lets it off, as on the depot, and it
  goes back to its chain after.
- **Joint raid:** the host thinks for him; a friend's saw counts too. A friend sees the same man, dog, torch and window.
- **Cuffed here (#1005):** as on the depot, but you are left beside the booth (away from the dog). The bag is taken, gone for good
  (#1117). The only sharp edge stands at the forced garage door (no 16), 19 m west; no wire here.
  Spots: `godot/data/carpark/caught.json`.

## The farm, PGR (Godot, #858)
Three **stray dogs** with no handler and, later, **one watchman**: the depot's dog and guard (same brains, models, sounds,
cuffing, bite). Numbers: `godot/data/pgr/guards.json`, **provisional until played**. Code: `godot/scripts/pgr/pgr_watch.gd`.

- **Lairs:** the fallen east end of cowshed B, the north-east corner behind the workshop, beside the transformer. Cowshed A is
  the quiet building.
- A stray lies until it smells or hears you, barks **2 s**, comes, bites and gives up as the depot's loose dog, then goes home.
  A bark does not set off the other dogs.
- **A thrown stone, can or bottle** takes a lying dog to where it landed (deaf to you unless you are within **3 m**); then
  **30 s** in which pebbles do not move it. The sausage works as on the depot.
- **Watchman:** walks in from the road after **6-9 minutes**, goes a round past every door (about 4.5 min), stands in the
  workshop's office and goes out again every **3-5 min**. A dog barking for **6 s** brings him from anywhere on the farm.
- **Caught:** left inside the gate; the bag is gone for good (#1117); the edge to rub on is on the wreck in the shed.

## Still to decide

1. Bribe with money, with a bottle, or both?
2. Being caught: instant fail, or does it just drop part of the bag like **#28**?
3. Does he report you, so Heat goes up in the cellar even after a successful raid?
4. Does the dog remember a player who fed it, and bark less next time?
