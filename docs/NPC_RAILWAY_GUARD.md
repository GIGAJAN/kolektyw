# The OKT guard and his dog

> Enemy design for **#27** (guard with patrol route and flashlight cone), met at the **railway depot** (#22).
> Build him in **M4**. This document is the agreed design, so nobody has to invent him twice.
>
> To look at him now, open `guard-room.html` (character viewer, needs #42 for the grey room)
> or `guard-test.html` (the depot, with the shakedown and the dog).

## Who he is

Thirty years on the same stretch of track, for an invented service: **ОКТ — Охрана Колеи и Транспорта**
(invented on purpose, so we are not putting these words in a real service's mouth). The state stopped
paying on time about two years ago, so he drinks on shift and nobody checks.

He is not a professional. He is a worn-out man with a flashlight, a dog and a uniform he half still wears.
He does not arrest people — **he negotiates with them**. That is the whole character in one sentence.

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
| Torso | barrel box, wider than the hips | narrow box, shoulders dropped |
| Belly | hangs over the belt, coat will not button | none; belt wrapped nearly twice, fabric bunched |
| Limbs | thin cylinders under a heavy middle | long rope-thin cylinders, hands too big |
| Head | small, sunk into the shoulders | gaunt and long, hollow cheeks |
| Cap | sits crooked | visibly too large, resting on the ears |
| Face colour | red-purple, swollen nose, broken capillaries | grey-yellow, eyes in sockets |

Both share the marks of thirty years outdoors, and these read instantly at a distance:

- **Forward head and rounded shoulders.** He never stands straight.
- **A bad knee.** One step shorter than the other, so the walk cycle is uneven — you can recognise him by
  his footsteps alone.
- **Weathered head, pale neck.** Face and hands dark, everything the collar covered still pale.
- **Thick knuckles**, hands slightly too large for the arms.

### The uniform (Soviet-pattern railway guard)

| Piece | Note |
|---|---|
| **Peaked cap** | **Militsiya pattern, not railway**: tall flared crown in grey-blue, maroon band, black lacquered peak, chin cord with two brass buttons, star cockade. It matches nothing else he is wearing, and that is the point — he wears whatever the stores still had |
| Greatcoat / tunic | drab olive-grey, **one shoulder board missing** |
| Collar and lapels | folded open, never straightened |
| Tie | still knotted, dragged halfway down his chest |
| Buttons | tarnished brass, one gone — leave the thread marks |
| Pocket flaps | two on the chest, one hanging open |
| Armband | service armband on the left sleeve, faded red |
| Cuffs | darker band at each wrist, frayed |
| **Trousers** | **tracksuit bottoms** with a white side stripe, not regulation. Nobody left to care. The hem bunches over the boot |
| Sweater | civilian, wrong colour, showing at the collar |
| Boots | unlaced, tongue flapping; felt slippers if he is in his hut |
| Keys | a bunch at the belt. He jingles before you ever see him |
| Whistle | on a cord round his neck. He never blows it |
| Medals | **one still pinned on, crooked.** The rest are in a drawer at home |

### The face

At this polygon count nothing subtle survives, so the drinker's face is spelled out in
small flat shapes. Both variants share it; only the cheeks differ.

| Feature | How it is built |
|---|---|
| Nose | two lumps, bulbous, redder than the rest of him |
| Eyes | narrow slits under a low, heavy brow ridge — never wide open |
| Bags | a shaded block under each eye. The clearest sign of a man who does not sleep |
| Cheeks | 🫧 burst capillaries, red and blotchy · 🦴 sunken hollows, grey-yellow |
| Stubble | several days of it across the jaw |
| Mouth | slack and turned down |
| Ears | slightly too big and sticking out. The cap rests on them |

The head is deliberately a touch large for the body: it reads better at a distance and
leaves room for a face you can actually see. His head also lolls a beat behind the body
when he sways, because he is not entirely in command of it.

The half-uniform is the most important visual idea in this document. It tells the player the whole story of
this place — the state is gone, the man is still standing at his post — without a single line of text.

**Props:** a long metal flashlight (his only weapon, used as a club), a bottle in the coat pocket, a whistle
he never blows, a huge bunch of keys that jingle as he walks (free audio telegraph), and the dog's lead.

### Flat colours to start from

```
coat          #4a4f3f      cap            #32352c
buttons       #9a8a4e      tracksuit      #2e3340
boots         #1a1816      flashlight     #ffe3a8  (warm beam)
skin, swollen #a8604c      skin, dried    #8d7059
dog           #6d5a42      bottle glass   #42603c
```

## The dog

The dog is not decoration — **it fixes his weakness**. He is slow and half-blind; the dog has the nose and
the ears. Together they are a real threat; alone, neither is.

- **Smell does not need line of sight.** Hiding behind a crate stops the man but **not** the dog. This is
  the whole reason the dog exists: it forces the player to keep moving instead of camping in a corner.
- **On the lead** (default) the dog pulls toward anything it smells and drags him off his patrol route. You
  hear the dog whine and growl *before* the man notices anything. He swears at it and gets yanked around.
- **Off the lead** (when he is fully alerted) the dog is **faster than a sprinting player**. You cannot
  outrun it. It does not maul you — it finds you, barks and pins you in place, raising noise, until he
  arrives wheezing. Failure feels like being *caught*, not killed, which keeps our "no shooting" rule.
- **Sausage beats the dog.** Throw колбаса, the dog goes for it, loses your scent — and on the lead, drags
  the man with it. One throw buys you about twelve seconds.
- The dog is old too. It tires after about ten seconds of running.
- **Rare variant:** sometimes he walks with **an empty lead** and talks to the dog anyway. Say nothing about
  it, explain nothing. Players will work it out and it will stay with them.

## Starting numbers (these belong in `src/data/`)

Guesses, not gospel — balance them by playing.

```
GUARD
  hearingRadius      18 m (walking)  /  30 m (running or cutting)
  viewDistance       14 m
  coneAngle          70°   — wide, because he is not aiming it
  coneSway           ±25° over 4 s
  reactionDelay      1.8 s — a sober guard would be 0.4
  chaseSpeed         2.6 m/s — slower than a sprinting player
  chaseMaxTime       7 s
  giveUpTime         5 s after losing sight
  memoryTime         20 s, then back to patrol
  drinkBreak         every 25–40 s, lasts 4 s, beam drops to the ground
  asleepChance       20% per raid
  noiseOnShout       +30 — this is how he really hurts you
  bribePrice         40 money, or 1 bottle of vodka

DOG
  smellRadius        22 m — ignores walls
  hearingRadius      35 m
  unleashedSpeed     4.2 m/s — faster than the player
  barkNoise          +25
  sausageDistract    12 s
  tireTime           10 s
```

## How he behaves

| State | What he does | What the player hears | How to get out of it |
|---|---|---|---|
| **Patrol** | Walks his route, sways, light wanders, dog pulls | Muttering, keys, dog panting | Stay out of the beam; listen for the keys |
| **Drink break** | Stops, beam drops to the ground | A sigh, a swallow | **Free window** — move now |
| **Suspicious** | Stops, shouts into the dark, sets the dog sniffing | Shouted questions | Freeze, or feed the dog. He gives up on his own |
| **Alerted** | Comes at you shouting; **noise jumps**; dog off the lead | Threats, barking | Break line of sight — but the dog still smells you |
| **Shakedown** | Blocks your way and names his price | The negotiation, below | Pay, or refuse and run |
| **Chase** | Short heavy run, dog ahead of him | Wheezing, swearing at his knee | Keep running; throw sausage |
| **Gives up** | Stops, wheezes, drinks, wanders back | Self-pity | Over — but he stays alert for a while |
| **Asleep** | Passed out in his hut, dog asleep too | Snoring, radio static | Chance per raid. A free depot |
| **Bribed** | Turns his back, looks away | Grateful mumbling | Walk past. He does not follow |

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

### Alerted — he has seen you. Shouted. This is the one that wakes everything.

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

## Still to decide

1. Bribe with money, with a bottle, or both?
2. Being caught: instant fail, or does it just drop part of the bag like **#28**?
3. Does he report you, so Heat goes up in the cellar even after a successful raid?
4. Does the dog remember a player who fed it, and bark less next time?
