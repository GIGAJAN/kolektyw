// All tunable numbers and text for the OKT railway guards live here, so they can be
// balanced by playing without touching any logic. See docs/NPC_RAILWAY_GUARD.md.

export const GUARD_TUNING = {
  walkSpeed: 1.25,          // m/s on patrol — slow, he is in no hurry
  chaseSpeed: 2.6,          // m/s — deliberately slower than a sprinting player
  turnSpeed: 2.2,           // radians/s
  roughSlow: 0.55,          // speed share on the worst going (steps, wading the ditch, rails); flat = 1
  roughSlope: 0.35,         // rise per metre walked that counts as fully rough
  navMargin: 0.8,           // m — how far out from a wall the walkable-points map puts its corner points (src/raid/navGraph.js)
  repathDist: 1,            // m — the target moves this far and he plans his route round the obstacles again
  repathTime: 0.75,         // s — ...or this long since he last planned it
  officeMargin: 0.45,       // m — the same for the office's ground floor (corridor 2 m, doorways 1.3 m: tighter than the yard)
  doorReach: 1.0,           // m — a guard this close to a shut door on his way stops and opens it
  doorWait: 0.6,            // s he stands there after opening it, before walking through

  viewDistance: 20,         // m — the bigger torch reaches further, so does he
  coneAngle: 70,            // degrees, total. Wide, because he is not aiming it
  coneSway: 25,             // degrees he sweeps the beam either side while drunk
  coneSwayPeriod: 4,        // seconds for one full sway
  reactionDelay: 1.8,       // s before he reacts to seeing you. Sober would be 0.4

  arrivalGrace: 8,          // s after the raid starts in which he cannot notice you at all
  hearRunning: 30,          // m — how far a drunk man hears you running on a quiet night (walking is heard at half of it, a slow crouch ~4 m; see HEARING in data/stealth.js)

  drinkEvery: [25, 40],     // s, random in range. Beam drops to the ground: free window
  drinkFor: 4,              // s
  smokeEvery: [35, 60],     // s between smoke breaks on patrol (torch off, papirosa lit)
  smokeFor: 10,             // s
  smokeSight: 0.35,         // with the torch off he sees only this share of viewDistance

  suspiciousFor: 4,         // s of shouting into the dark before he lets it go
  shakedownRange: 3,        // m — how close he gets before he blocks your way
  shakedownPatience: 6,     // s he waits for your money before he loses his temper
  escapeRange: 8,           // m — walk this far from him mid-shakedown and he calls after you again
  summonTime: 15,           // s you have to walk up and pay once he has seen you; after that it is too late to deal (dog off the lead, no paying)
  chaseMaxTime: 7,          // s before his knee and his lungs give out
  giveUpFor: 5,             // s of wheezing
  bribedFor: 10,            // s of looking the other way
  // After a bribe (#248): this guard AND his pair mate ignore that one player for protectFor seconds (they keep walking their route).
  protectFor: 30,           // s of protection, counted from the payment
  protectWarnGrace: 4,      // s after it runs out: he first shouts a warning and gives you this long to get away, before the shakedown starts again
  protectBreakNoise: 0.9,   // 0..1 noise level (a landing, a sprint, see NOISE in data/stealth.js) that breaks the deal...
  protectBreakDist: 5,      // m ...if you make it this close to one of the two
  protectLoudKinds: ['grinder', 'gate', 'breaker', 'gunshot'],   // raid:noise events that break it as well when they go off within protectBreakDist of him

  bribePrice: 40,           // money
  dogChance: 0.5,           // chance, rolled each raid per guard, that he has a dog with him at all
  noiseOnShout: 30,         // this is how he really hurts you: it wakes everything else

  hitReach: 1.5,            // m — how close he has to be to land the baton
  reachUp: 3.0,             // m — your eyes this far above his feet (up a wagon or on a roof) and neither baton nor dog can reach you
  windup: 0.5,              // s with the baton raised: the player's cue to step back (per variant below)
  swingTime: 0.15,          // s of the blow itself (a variant may set its own swingTime / recoverTime)
  recoverTime: 0.7,         // s before he can swing again
  hitDamage: 22,            // health per blow
  beatPrice: 60,            // once he has started hitting you (or you ignored him), the price goes up

  // The torch. Bigger and brighter than before, so you can see him seeing you from afar.
  beamLength: 12,           // m of visible cone
  beamRange: 34,            // m the light itself reaches
  beamIntensity: 40,
  // How the visible cone and its light pool look (src/raid/torchBeam.js).
  beamOpacity: 0.12,        // brightness of the cone at the lens, in its bright core
  beamFade: 1.3,            // how fast it dims along its length (higher = dies sooner)
  beamEdge: 1.6,            // how soft the rim is (higher = thinner bright core)
  beamSteps: 5,             // brightness levels (the PS1 banding)
  beamShimmer: 0.25,        // 0..1, how much the drifting dust dims it
  beamShimmerSpeed: 0.6,    // how fast the dust drifts
  beamPoolRadius: 1.6,      // m, size of the light patch where the beam lands (far away)
  beamPoolOpacity: 0.2,     // brightness of that patch
};

// The two silhouettes play differently, not just look different. The dried one is light
// on his feet and quick with the baton but hits softer; the swollen one is slow, turns
// like a barge, and every blow counts (slow windup and recovery, hard hit; the dried one is the reverse). Sprinting (3.4 m/s) still outruns both;
// walking (1.9 m/s) outruns neither once they chase.
export const GUARD_VARIANT_TUNING = {
  kaban:  { walkSpeed: 1.05, chaseSpeed: 2.25, turnSpeed: 1.7, chaseMaxTime: 6, windup: 0.85, swingTime: 0.18, recoverTime: 1.0, hitDamage: 40, hitReach: 1.6 },
  suchar: { walkSpeed: 1.6,  chaseSpeed: 3.05, turnSpeed: 2.9, chaseMaxTime: 9, windup: 0.30, swingTime: 0.12, recoverTime: 0.5, hitDamage: 11, hitReach: 1.45 },
  // The second crew (see DUO_TUNING below). КАПИШОН: young, quick, sharp eyes and ears, never gets
  // tired of it. МУСОР: old, heavy, slow to react, hits like a door. Neither drinks; neither has a dog.
  kapiszon: { walkSpeed: 1.55, chaseSpeed: 3.3, turnSpeed: 3.6, viewDistance: 26, coneAngle: 85, coneSway: 10, coneSwayPeriod: 3,
    reactionDelay: 0.6, hearRunning: 36, chaseMaxTime: 15, windup: 0.35, swingTime: 0.12, recoverTime: 0.5,
    hitDamage: 10, hitReach: 1.45, drinkEvery: [9999, 9999], smokeEvery: [9999, 9999] },
  musor:    { walkSpeed: 1.0, chaseSpeed: 2.3, turnSpeed: 1.6, viewDistance: 18, coneAngle: 65, reactionDelay: 2.2, chaseMaxTime: 6,
    windup: 0.7, swingTime: 0.15, recoverTime: 1.1, hitDamage: 33, hitReach: 1.7, drinkEvery: [9999, 9999],
    smokeEvery: [10, 20], smokeFor: 12, bribePrice: 60, beatPrice: 90 },
};

// The second guard crew in the depot (src/raid/guardAI.js, roles 'young' and 'old'). They walk
// their own route in the north at the same time as КАБАН and СУХАРЬ.
export const DUO_TUNING = {
  young: {
    leadMax: 7,             // m: if the old one falls this far behind, the young one waits for him
    investigateFor: 10,     // s he walks towards a noise before he gives up looking for its source
    lookFor: 3,             // s he stands and looks round once he got there
    investigateSpeed: 1.2,  // x walk speed
    confirmRange: 5,        // m: he closes in to this distance, clear line of sight, before he believes his eyes
    approachSpeed: 1.0,     // x chase speed while he closes in
    loseSightFor: 3.5,      // s without seeing you before he drops back to investigating
    approachMax: 14,        // s of closing in before he gives it up
    aimTime: 0.8,           // s the revolver is up and he calls out before the shot: the player's cue
    shotRecover: 0.6,       // s after the shot before he runs at you
    fireCooldown: 12,       // s to reload; also: a second shot (to re-alarm) is possible only after this
  },
  old: {
    followGap: 4,           // m he keeps behind the young one (he stops when closer than this)
    followSlack: 2,         // m of slack before he starts walking again
    delegateCooldown: 8,    // s between sending the young one to check a noise
    restFor: 7,             // s he leans on something while the young one checks
    joinAfter: 2,           // s the young one has been checking something before the old one gets up and follows
    joinSpeed: 0.8,         // x his walk speed on the way: slower than the young one, but he comes
    joinStop: 3.5,          // m from the spot he stops and watches
    joinMax: 25,            // s he follows at most before he goes back to the rounds
    joinPursuit: 0.75,      // x chase speed when the young one is closing in on you: he comes at you, not just near the spot
    cuffRange: 3,           // m: if you go down with him this close, he cuffs you instead of walking away
  },
  alarm: {
    noise: 100,             // noise meter jump from the bang (everything within earshot wakes)
    chaseMult: 1.7,         // every guard's chase lasts this much longer after the alarm
    flashFor: 0.25,         // s of muzzle flash
    text: 'ALARM! Żadnych układów do końca wyprawy.',
  },
};

// Guards remember where they last saw you and search there (src/raid/guardSearch.js, guardAI.js 'search').
export const SEARCH_TUNING = {
  trackFor: 1.0,       // s after losing sight he still runs where you were heading (he saw which way you ran)
  arrive: 1.5,         // m from the last-known spot: he stops running and starts looking
  searchFor: 25,       // s of searching at most (x DUO.alarm.chaseMult after the alarm) before he gives up
  points: 3,           // how many places he checks one after another
  radius: 12,          // m around the last-known spot that he checks
  spotReach: 12,       // m: a wagon / hiding place this close to the spot counts as a place to look
  randomMin: 4,        // m: a random look point is at least this far from the spot...
  randomMax: 8,        // ...and at most this far
  speed: 1.3,          // x walk speed between look points (a brisk, suspicious walk)
  lookFor: 2.5,        // s he stands at each point turning his head left and right
  officeSearchFor: 55, // s he searches the office's rooms at most (the walk in, doors, the stairs, a look in each room)
  alarmSearchFor: 40,  // s the one guard sent into the office by the burglar alarm searches its rooms at most (then he walks back to his ring point)
  officeLookFor: 3,    // s he looks round in each room of the office (instead of lookFor)
  lookSwing: 70,       // degrees he turns to each side while looking round
  sayEvery: 4,         // s between his mutterings
  watchFaster: 1.5,    // x faster spotting while he searches (he is straining his eyes)
  rehearCd: 2,         // s between re-aiming the search at a new sound
  openRange: 1.6,      // m from a hiding place's door he must be to pull it open
  findChance: 0.6,     // chance he finds you in a hiding place he opens (always when you are breathing hard)
  hideNear: 1.2,       // m: you count as hiding in a spot when your eyes are this close to its peephole
};

// Two guards on your trail work as a team (src/raid/guardTactics.js): one watches the door while the other searches
// inside, and the one farther from you cuts you off from your car.
export const TACTICS_TUNING = {
  doorWatchDist: 2.5,       // m out from the door's outer point (away from the building) where the door-watcher stands
  doorWatchFor: 60,         // s he watches the door at most (x DUO.alarm.chaseMult after the alarm), then gives up
  doorWatchGrace: 10,       // s after he arrives that he waits for his mate to start searching inside before leaving
  doorWatchSeeBoost: 2,     // x faster spotting while he watches the door (all his attention is on it)
  cutAhead: 12,             // m ahead of you, on the line to the car, where the cutting-off guard stands
  cutMinDist: 8,            // m: you must be farther than this from the car for him to cut you off
  carClear: 2,              // m: he never stands closer to the car than this
};

// Guards calling each other (src/raid/guardAI.js): a shout makes calm guards within earshot run to
// the spot, and guards chasing you come at you from two sides (the cap gun still summons everybody).
export const CALL_TUNING = {
  callRange: 20,            // m, straight line through walls: a shout carries this far (keep equal to SPEECH.shoutRange below)
  callCooldown: 8,          // s before the same guard can call again
  assistSpeed: 0.85,        // x chase speed on the way to the shout
  assistMax: 20,            // s he runs towards the spot at most
  assistArrive: 2,          // m from the spot: he stops running and looks round
  lookFor: 3,               // s he looks round at the spot before going back to the rounds
  assistWatch: 2,           // x faster spotting while he runs to a shout (sharper)
  flankOffset: 4,           // m to the side of you a pursuer aims at, so two guards come from two sides
  flankFarFrom: 8,          // m from you: full offset beyond this
  flankNearTo: 3,           // m from you: no offset at all closer than this (both go straight at you)
  flankPartnerRange: 25,    // m: a mate this close in a pursuit counts as a partner to flank with
  calmAfterChase: 45,       // s after a pursuit in which no guard starts a drink or a smoke
};

// Closing in (src/raid/guardSurround.js, guardAI.js 'close'): after one shout a guard walks up to baton reach
// instead of calling you over from afar; two or more surround you first, then step in together.
export const SURROUND_TUNING = {
  closeSpeed: 0.75,         // x chase speed while he walks up to you (a brisk march, not a run)
  ringRadius: 4,            // m: with mates, each first stops on a circle this far from you...
  ringArrive: 1,            // m: ...counts as there within this much of his point
  ringWait: 3,              // s the first on the ring waits for the rest before they all step in anyway
  stopShare: 0.85,          // x his hitReach: where he stops for the last step (just inside baton reach)
  partnerRange: 25,         // m from you: a guard closing in on you this close takes a slot in the circle
  closeFrom: 8,             // m: a chasing guard this close, you not sprinting, slows down and closes in instead
  walkOffGap: 4,            // m: walk this much farther from him than the nearest he got while closing in, and it counts as running off
  bribeWindow: 5,           // s to pay once he stands at baton reach (with mates: once the circle has closed)
};

// Radar base soldiers (src/raid/patrolAI.js): sober, silent, no shooting and no bribe.
// Seen for reactionDelay seconds in the cone = caught (failRaid('caught')).
export const PATROL_TUNING = {
  soldiers: 2,
  walkSpeed: 1.5,
  turnSpeed: 3,             // radians/s
  viewDistance: 13,         // m
  coneAngle: 50,            // degrees, total: narrower than the drunk guard's 70, and no swaying
  reactionDelay: 0.7,       // s in view before you are caught (the drunk guard needs 1.8)
  forgetRate: 1.5,          // how fast the "spotted" timer runs down when you leave the cone
  arrivalGrace: 6,          // s after you arrive in which they cannot notice you
  hearRunning: 34,          // m: a sober, sharp-eared soldier hears you RUNNING this far in the open (walking half; walls muffle it)
  runSpeed: 4.2,            // m/s: faster than this counts as running
  maxJump: 1.5,             // a bigger jump in one frame is a teleport, not running
  investigateFor: 4,        // s spent looking at a sound before going back to the route
  investigateSpeed: 2.1,
  // Radius in which each kind of 'raid:noise' event is heard.
  noiseRadius: { gate: 24, grinder: 50 /* an angle grinder on steel screams: ~50 m (#339) */, cut: 8, tear: 26, breaker: 40, door: 12, hide: 5, pickup: 12 }, // pickup: scaled by the piece's weight (a light one ~5 m, a heavy one 12 m; stealth.js reportPickup) // hide: stepping out of a locker (#152) // door: a creaking hinge (#151)
  stepEvery: 0.72,          // s between boot sounds
  stepVolume: 0.5,
};

// How far a guard's voice carries (src/raid/guardBubble.js, and the subtitles in depot.js).
// You learn what the bots say only by standing close enough to see the bubble over their heads.
export const SPEECH = {
  talkRange: 10,            // m — normal talk, muttering, a line to himself
  shoutRange: 20,           // m — a SHOUT (summon, chase, beat, release): carries twice as far
  fadeShare: 0.8,           // the bubble starts fading out at this share of the range, gone at the range
};

// Where the two pairs start each raid (#248, src/raid/guardSpawn.js). Each pair draws one of the places, never the same for both.
// A pair appears on open ground a few metres from the place's anchor, then walks to the nearest waypoint of its route.
// Coordinates are the depot's own (x across, z along the tracks, north = +z). `arc` is the compass range to look in, in degrees
// (0 = east / +x, 90 = north / +z, -90 = south); `ring` how far from the anchor, in metres.
export const GUARD_SPAWN = {
  togetherChance: 0.5,      // КАБАН + СУХАРЬ: chance they walk one route together today (one leads, the other trails). КАПИШОН + МУСОР always do
  minFromStart: 25,         // m — a place whose spot is closer than this to where you arrive is skipped in the draw
  gap: [1.5, 3],            // m between the two men of a pair at the start
  clearance: 1.2,           // m of free ground round the first man (walls, crates, trees); the second one needs 0.8
  tries: 60,                // random spots tried per place before it is skipped
  places: {
    shed:   { label: 'magazyn',  at: [27, -24], ring: [10, 14], arc: [0, 360] },    // the goods shed
    hut:    { label: 'budka',    at: [-17, -6], ring: [4, 7],   arc: [0, 360] },    // the guards' hut
    tower:  { label: 'wieża',    at: [48, 18],  ring: [6, 10],  arc: [-100, -10] }, // the water tower: its far (south-east) side, the near side is too close to the car
    switch: { label: 'rozjazd',  at: [0, 0],    ring: [5, 9],   arc: [-40, 40] },   // the main line's turnout: east of the line (the anchor's z is the turnout's toe, set in depot.js)
  },
};

// The guards' hut (src/raid/guardHut.js). Rolled once per raid, before you arrive.
export const HUT_TUNING = {
  asleepChance: 0.2,        // one of them is asleep on the sofa all raid (his dog asleep at his feet)
  vodkaChance: 0.1,         // both are sitting at the table with a bottle (the TV and radio on)
  // Asleep: he only wakes if you come right up to him, or run nearby.
  wakeWalking: 2.0,         // m — walking closer than this wakes him
  wakeRunning: 9,           // m — running closer than this wakes him
  dogWakes: 1.6,            // m — the sleeping dog wakes, barks, and wakes him too
  sleepTalkEvery: [10, 18], // s between mumbles in his sleep
  // Drinking: awake, but busy, loud and looking at the table.
  vodkaHearWalking: 4,      // m — the radio and their talking cover your steps beyond this
  vodkaHearRunning: 12,     // m
  vodkaDogSmell: 3.5,       // m — the dogs lying by the stove still have noses
  toastEvery: [7, 12],      // s between lines at the table
  sipEvery: [4, 8],         // s between glasses
};

export const DOG_TUNING = {
  followDistance: 0.7,      // m behind the guard while leashed (the lead is short)
  leashMax: 1.0,            // m — the lead never stretches beyond this, belt ring to collar
  smellRadius: 22,          // m — IGNORES WALLS. This is the whole point of the dog
  hearRadius: 35,           // m
  leashedSpeed: 1.25,       // keeps up with the guard
  unleashedSpeed: 4.2,      // m/s — faster than a sprinting player. You cannot outrun it
  catchRange: 1.0,          // m — close enough to bite
  tireTime: 16,             // s before the old dog has to stop
  biteDamage: 12,           // health per bite
  biteEvery: 1.1,           // s between bites while he's on you
  sausageDistract: 12,      // s it forgets about you for a sausage
  barkNoise: 25,
};

// Rolled per raid: same man, new nameplate. The players will start telling stories
// about which one caught them.
export const GUARD_NAMES = {
  first: ['Виктор', 'Аркадий', 'Геннадий', 'Николай', 'Семён', 'Валерий', 'Пётр', 'Михаил', 'Леонид', 'Анатолий'],
  // "Палыч" is the spoken short form of Павлович — a man nobody has addressed formally in 20 years
  patronymic: ['Степанович', 'Палыч', 'Фёдорович', 'Трофимович', 'Игнатьевич', 'Петрович', 'Савельевич', 'Остапович', 'Кузьмич', 'Егорович'],
  last: ['Кабанов', 'Сухарев', 'Щукин', 'Бурый', 'Кривошеев', 'Дроздов', 'Тулупов', 'Зябликов', 'Пахомов', 'Шишкин'],
};

export const DOG_NAMES = ['Шарик', 'Бим', 'Полкан', 'Тузик', 'Найда', 'Дружок', 'Жулька', 'Пальма', 'Байкал', 'Гром'];

// Every line must tell the player which state he is in — the player is listening in the
// dark and cannot see him. pl is for us, it never shows in the game.
export const GUARD_LINES = {
    theftReport: [   // the railway worker ran up and told him someone is stealing scrap
      { ru: 'Что? Где?! Иду.', pl: 'Co? Gdzie?! Idę.' },
      { ru: 'Воруют? Сейчас гляну.', pl: 'Kradną? Zaraz zobaczę.' },
      { ru: 'Показывай где. Иду!', pl: 'Pokaż gdzie. Idę!' },
    ],
    phoneCheck: [    // the signalman rang the hut: someone is walking about on the tracks (depot2/signalman.js)
      { ru: 'Дежурный звонил: кто-то на путях. Иду.', pl: 'Dyżurny dzwonił: ktoś na torach. Idę.' },
      { ru: 'На путях кто-то шляется? Гляну.', pl: 'Ktoś łazi po torach? Zerknę.' },
      { ru: 'Со стрелочной звонят. Пойду проверю.', pl: 'Dzwonią z nastawni. Pójdę sprawdzić.' },
    ],
    dogCheck: [      // the dog on the graveyard wire is going mad: he goes to see (depot2/yardDog.js)
      { ru: 'Пёс на цепи надрывается. Схожу гляну.', pl: 'Pies na łańcuchu szaleje. Pójdę zobaczyć.' },
      { ru: 'Чего он лает? Проверю.', pl: 'Czego on szczeka? Sprawdzę.' },
      { ru: 'Кладбище вагонов лает. Иду.', pl: 'Cmentarzysko wagonów szczeka. Idę.' },
    ],
    heardCall: [
      { ru: 'Что там?! Иду!', pl: 'Co tam?! Idę!' },
      { ru: 'Кто кричал? Бегу!', pl: 'Kto krzyczał? Biegnę!' },
      { ru: 'Слышу! Держись, я иду!', pl: 'Słyszę! Trzymaj się, idę!' },
      { ru: 'Где?! Сейчас буду!', pl: 'Gdzie?! Zaraz tam będę!' },
    ],
  cordon: [   // the office alarm rings: the order to surround it
    { ru: 'Окружай здание!', pl: 'Otaczać budynek!' },
    { ru: 'Тревога в конторе! Все к зданию!', pl: 'Alarm w kantorze! Wszyscy do budynku!' },
  ],
  patrol: [
    { ru: 'Тридцать лет на этих рельсах... тридцать.', pl: 'Trzydzieści lat na tych szynach... trzydzieści.' },
    { ru: 'Зарплату не платят, а я ходи.', pl: 'Pensji nie płacą, a ja mam chodzić.' },
    { ru: 'Холодно, как в собачьей будке.', pl: 'Zimno jak w psiej budzie.' },
    { ru: 'Порядок был. При Союзе был порядок.', pl: 'Był porządek. Za Związku był porządek.' },
  ],
  smoke: [
    { ru: 'Так... перекур.', pl: 'No... przerwa na dymka.' },
    { ru: 'Спички... где спички опять?', pl: 'Zapałki... gdzie znowu zapałki?' },
    { ru: 'Курить вредно. Жить вообще вредно.', pl: 'Palenie szkodzi. Życie w ogóle szkodzi.' },
  ],
  drink: [
    { ru: 'Ну, за здоровье.', pl: 'No to zdrowie.' },
  ],
  suspicious: [
    { ru: 'Кто там? Ну кто?!', pl: 'Kto tam? No kto?!' },
    { ru: 'Я всё слышу. У меня собака.', pl: 'Ja wszystko słyszę. Mam psa.' },
    { ru: 'Выходи, хуже будет!', pl: 'Wychodź, bo gorzej będzie!' },
    { ru: 'Думаешь, я дурак?', pl: 'Myślisz, że ja głupi?' },
  ],
  // He has seen you and calls you over. You have summonTime seconds to come and pay.
  summonStart: [
    { ru: 'Эй, ты! Я тебя вижу. Иди сюда!', pl: 'Ej, ty! Widzę cię. Chodź tu!' },
    { ru: 'Стоять! Сюда иди, поговорим.', pl: 'Stać! Chodź tu, pogadamy.' },
  ],
  summon: [
    { ru: 'Сюда иди, я сказал!', pl: 'Chodź tu, powiedziałem!' },
    { ru: 'Не прячься, хуже будет!', pl: 'Nie chowaj się, bo będzie gorzej!' },
    { ru: 'Подойди — договоримся по-хорошему.', pl: 'Podejdź — dogadamy się po dobroci.' },
    { ru: 'Документы! Где документы?!', pl: 'Dokumenty! Gdzie dokumenty?!' },
  ],
  // The last ten seconds: the dog is about to come off the lead.
  summonLate: [
    { ru: 'Ну всё... Шарик уже нервничает.', pl: 'No i już... Szarik się denerwuje.' },
    { ru: 'Последний раз говорю!', pl: 'Ostatni raz mówię!' },
    { ru: 'Считаю до трёх... Раз...', pl: 'Liczę do trzech... Raz...' },
  ],
  // Asleep on the sofa in the hut: mumbling in his sleep, never clear.
  asleep: [
    { ru: 'Мама... ещё пять минут...', pl: 'Mamo... jeszcze pięć minut...' },
    { ru: 'Не брал я... не брал...', pl: 'Nie brałem... nie brałem...' },
    { ru: 'М-м... Шарик... фу...', pl: 'Mhm... Szarik... fe...' },
  ],
  // Woken up, or noticed you from the table. Half dressed, furious.
  wake: [
    { ru: 'А?! Кто здесь?!', pl: 'Co?! Kto tu jest?!' },
    { ru: 'Что за... Кто пустил?!', pl: 'Co jest... Kto wpuścił?!' },
    { ru: 'Тихо! Там кто-то есть!', pl: 'Cicho! Tam ktoś jest!' },
  ],
  // The two of them at the table with a bottle.
  vodka: [
    { ru: 'Ну, будем!', pl: 'No, to bądźmy!' },
    { ru: 'Третий — молча.', pl: 'Trzeci — w milczeniu.' },
    { ru: 'Наливай, пока начальство спит.', pl: 'Polewaj, póki szefostwo śpi.' },
    { ru: 'Вот раньше была водка... А это что?', pl: 'Kiedyś to była wódka... A to co?' },
    { ru: 'Ты меня уважаешь?', pl: 'Szanujesz ty mnie?' },
    { ru: 'Сделай погромче, это моя песня.', pl: 'Daj głośniej, to moja piosenka.' },
  ],
  // Quiet talk while he walks up to you (not a shout).
  close: [
    { ru: 'Стой где стоишь.', pl: 'Stój, gdzie stoisz.' },
    { ru: 'Не дёргайся. Я иду.', pl: 'Nie szarp się. Idę.' },
  ],
  shakedown: [
    { ru: 'Ну что, будем оформлять? Или договоримся?', pl: 'No co, będziemy spisywać? Czy się dogadamy?' },
    { ru: 'Протокол — это бумага. Бумага — это время.', pl: 'Protokół to papier. Papier to czas.' },
    { ru: 'Я человек не злой. Я человек бедный.', pl: 'Ja nie jestem zły człowiek. Ja jestem biedny człowiek.' },
    { ru: 'Что у тебя в сумке? Покажи... ай, не надо. Сколько?', pl: 'Co masz w torbie? Pokaż... a nie, nie trzeba. Ile?' },
  ],
  release: [
    { ru: 'Поздно! Шарик, взять!', pl: 'Za późno! Szarik, bierz!' },
  ],
  // Same moment for a guard with no dog: he comes for you himself.
  releaseSolo: [
    { ru: 'Поздно! Сам приду — пеняй на себя!', pl: 'Za późno! Sam przyjdę — miej pretensje do siebie!' },
    { ru: 'Поздно! Я тебя предупреждал!', pl: 'Za późno! Ostrzegałem cię!' },
  ],
  chase: [
    { ru: 'Стой... ты... стой!', pl: 'Stój... ty... stój!' },
    { ru: 'Я... тебя... догоню...', pl: 'Ja... cię... dogonię...' },
    { ru: 'Чёрт... нога...', pl: 'Cholera... noga...' },
  ],
  search: [   // he lost you and is looking round the place where he last saw you
    { ru: 'Где ты, падла? Выходи!', pl: 'Gdzie jesteś, gnido? Wyłaź!' },
    { ru: 'Я знаю, что ты тут.', pl: 'Wiem, że tu jesteś.' },
    { ru: 'Далеко не ушёл. Я тебя найду.', pl: 'Daleko nie uciekłeś. Znajdę cię.' },
    { ru: 'Хуже будет, если сам не выйдешь.', pl: 'Gorzej będzie, jak sam nie wyjdziesz.' },
    { ru: 'Под вагонами посмотрю... всё равно найду.', pl: 'Zajrzę pod wagony... i tak znajdę.' },
  ],
  giveup: [
    { ru: 'А иди ты...', pl: 'A idź ty...' },
    { ru: 'Всё равно поймаю. Когда-нибудь.', pl: 'I tak złapię. Kiedyś.' },
    { ru: 'Мне за бег не платят.', pl: 'Za bieganie mi nie płacą.' },
    { ru: 'Пусть берёт. Все берут.', pl: 'Niech bierze. Wszyscy biorą.' },
  ],
  beat: [
    { ru: 'Ах ты так?!', pl: 'A, ty tak?!' },
    { ru: 'Получай!', pl: 'Masz!' },
    { ru: 'Вот тебе протокол!', pl: 'Masz tu protokół!' },
    { ru: 'Я тебя научу порядку!', pl: 'Ja cię nauczę porządku!' },
    { ru: 'Сопротивление при задержании!', pl: 'Opór przy zatrzymaniu!' },
  ],
  beaten: [
    { ru: 'Вот так. Порядок.', pl: 'No. I porządek.' },
    { ru: 'Будешь знать, как по путям лазить.', pl: 'Będziesz wiedział, jak łazić po torach.' },
  ],
  doorwatch: [
    { ru: 'Я на двери, давай внутрь!', pl: 'Pilnuję drzwi, wchodź!' },
    { ru: 'Никуда он не денется, дверь одна.', pl: 'Nie ucieknie, drzwi są jedne.' },
  ],
  cutoff: [
    { ru: 'Отрежь его от машины!', pl: 'Odetnij go od auta!' },
    { ru: 'К машине не пускай!', pl: 'Nie dopuść go do auta!' },
  ],
  bribed: [
    { ru: 'Вот это другой разговор.', pl: 'O, to inna rozmowa.' },
    { ru: 'Я ничего не видел. Ничего.', pl: 'Nic nie widziałem. Nic.' },
    { ru: 'Иди. И больше не попадайся... на этой неделе.', pl: 'Idź. I więcej się nie daj złapać... w tym tygodniu.' },
  ],
  // The paid-for peace is over (#248): he warns you first, then the shakedown starts again.
  warn: [
    { ru: 'Я же сказал — проваливай отсюда!', pl: 'Mówiłem, spadaj stąd!' },
    { ru: 'Хватит, погулял. Пшёл вон, пока я добрый.', pl: 'Dość tego chodzenia. Zmykaj, póki jestem dobry.' },
  ],
};

// The second crew's own voices (russian, polish for us). A key missing here falls back to GUARD_LINES.
// КАПИШОН is eager and by the book; МУСОР is an old militiaman who was thrown out for fiddles.
export const DUO_LINES = {
  kaban: {
    close: [
      { ru: 'Стой, говорю. Никуда ты не денешься.', pl: 'Stój, mówię. Nigdzie nie uciekniesz.' },
      { ru: 'Спокойно... Сейчас подойду.', pl: 'Spokojnie... Zaraz podejdę.' },
    ],
  },
  suchar: {
    close: [
      { ru: 'Руки покажи. Без глупостей.', pl: 'Pokaż ręce. Bez głupot.' },
      { ru: 'Не беги, хуже будет.', pl: 'Nie uciekaj, będzie gorzej.' },
    ],
  },
  kapiszon: {
    close: [
      { ru: 'Гражданин, стоять на месте!', pl: 'Obywatelu, stać w miejscu!' },
      { ru: 'Задержание по правилам. Не двигаться.', pl: 'Zatrzymanie według przepisów. Nie ruszać się.' },
    ],
    heardCall: [
      { ru: 'Слышу, товарищ! Выдвигаюсь!', pl: 'Słyszę, towarzyszu! Wyruszam!' },
      { ru: 'Прикрываю! Иду!', pl: 'Osłaniam! Idę!' },
      { ru: 'Держать периметр! Я с фланга!', pl: 'Trzymać obwód! Idę z flanki!' },
    ],
    patrol: [
      { ru: 'Всё чисто, товарищ старшина. Пока.', pl: 'Czysto, towarzyszu sierżancie. Na razie.' },
      { ru: 'По инструкции — обход каждый час.', pl: 'Według instrukcji — obchód co godzinę.' },
      { ru: 'Кто-нибудь да полезет. Я подожду.', pl: 'Ktoś w końcu wlezie. Poczekam.' },
      { ru: 'Устав знать надо, а не пить.', pl: 'Regulamin trzeba znać, a nie pić.' },
    ],
    suspicious: [
      { ru: 'Что-то шуршит... Проверю.', pl: 'Coś szeleści... Sprawdzę.' },
      { ru: 'Слышу! Иду проверять!', pl: 'Słyszę! Idę sprawdzić!' },
    ],
    spot: [
      { ru: 'Стоять! Документы!', pl: 'Stać! Dokumenty!' },
      { ru: 'Гражданин! Остановитесь!', pl: 'Obywatelu! Proszę się zatrzymać!' },
      { ru: 'Охрана! Не двигаться!', pl: 'Ochrona! Nie ruszać się!' },
    ],
    aim: [
      { ru: 'Предупредительный! Стреляю!', pl: 'Strzał ostrzegawczy! Strzelam!' },
      { ru: 'Это не ложная тревога!', pl: 'To nie fałszywy alarm!' },
    ],
    alarm: [
      { ru: 'ТРЕВОГА! Все сюда! Никаких договорённостей!', pl: 'ALARM! Wszyscy tutaj! Żadnych układów!' },
      { ru: 'ТРЕВОГА! Нарушитель на территории!', pl: 'ALARM! Intruz na terenie!' },
    ],
    chase: [
      { ru: 'Стоять! Я при исполнении!', pl: 'Stać! Jestem na służbie!' },
      { ru: 'Далеко не уйдёшь!', pl: 'Daleko nie uciekniesz!' },
    ],
    giveup: [
      { ru: 'Ушёл... Запишу в журнал.', pl: 'Uciekł... Wpiszę do dziennika.' },
    ],
    beat: [
      { ru: 'Сопротивление! Протокол!', pl: 'Opór! Protokół!' },
      { ru: 'Лежать! Лежать, я сказал!', pl: 'Leżeć! Leżeć, powiedziałem!' },
    ],
    beaten: [{ ru: 'Задержан. Всё по правилам.', pl: 'Zatrzymany. Wszystko według przepisów.' }],
  },
  musor: {
    close: [
      { ru: 'Тихо, тихо... Старик идёт.', pl: 'Cicho, cicho... Stary idzie.' },
      { ru: 'Стой, где стоишь, голубчик.', pl: 'Stój, gdzie stoisz, gołąbku.' },
    ],
    heardCall: [
      { ru: 'Ох... Ну что там опять?..', pl: 'Oj... No co tam znowu?...' },
      { ru: 'Иду, иду... Не торопи старика.', pl: 'Idę, idę... Nie poganiaj starego.' },
      { ru: 'Кто там шумит? Сейчас разберёмся.', pl: 'Kto tam hałasuje? Zaraz to załatwimy.' },
    ],
    patrol: [
      { ru: 'Иди-иди, Капишон, я за тобой. Догоню.', pl: 'Idź, Kapiszon, ja za tobą. Dogonię.' },
      { ru: 'Эх, раньше я в мундире ходил...', pl: 'Eh, kiedyś w mundurze chodziłem...' },
      { ru: 'Двадцать лет в органах. А теперь вот — по шпалам.', pl: 'Dwadzieścia lat w organach. A teraz po podkładach.' },
      { ru: 'Колени мои, колени...', pl: 'Moje kolana, kolana...' },
    ],
    smoke: [
      { ru: 'Стой, перекур. Молодой — подождёт.', pl: 'Stój, przerwa. Młody poczeka.' },
      { ru: 'Старый человек должен отдыхать.', pl: 'Stary człowiek musi odpoczywać.' },
    ],
    join: [
      { ru: 'Ладно, иду, иду. Не беги так, Капишон!', pl: 'Dobra, idę, idę. Nie biegnij tak, Kapiszon!' },
      { ru: 'Погоди, я с тобой. Колени...', pl: 'Czekaj, idę z tobą. Kolana...' },
    ],
    send: [
      { ru: 'Капишон, проверь!', pl: 'Kapiszon, sprawdź!' },
      { ru: 'Капишон! Сходи, посмотри. Я тут покараулю.', pl: 'Kapiszon! Idź, zobacz. Ja tu postoję.' },
      { ru: 'Молодой, твоя очередь!', pl: 'Młody, twoja kolej!' },
    ],
    suspicious: [
      { ru: 'Ну-ка, ну-ка... Кто там?', pl: 'No no... Kto tam?' },
      { ru: 'Я двадцать лет таких ловил.', pl: 'Przez dwadzieścia lat takich łapałem.' },
    ],
    summonStart: [
      { ru: 'А-а, попался. Иди сюда, голубчик.', pl: 'A-a, wpadłeś. Chodź tu, gołąbku.' },
      { ru: 'Стоять, крыса. Сюда.', pl: 'Stać, szczurze. Tutaj.' },
    ],
    summon: [
      { ru: 'Ближе, ближе. Не заставляй меня вставать.', pl: 'Bliżej, bliżej. Nie każ mi wstawać.' },
      { ru: 'Документы. Хотя какие у тебя документы...', pl: 'Dokumenty. Chociaż jakie ty masz dokumenty...' },
    ],
    summonLate: [
      { ru: 'Последний раз спрашиваю, шпана.', pl: 'Ostatni raz pytam, hołoto.' },
    ],
    shakedown: [
      { ru: 'Знаешь, сколько стоит моё терпение? Вот столько.', pl: 'Wiesz, ile kosztuje moja cierpliwość? Tyle.' },
      { ru: 'Из органов меня выперли ни за что. Теперь ты заплатишь.', pl: 'Z organów mnie wyrzucili za nic. Teraz ty zapłacisz.' },
      { ru: 'Плати, и разойдёмся. Или в наручники.', pl: 'Płać i się rozejdziemy. Albo w kajdanki.' },
    ],
    bribed: [
      { ru: 'Умный мальчик. Иди. Пока.', pl: 'Mądry chłopiec. Idź. Na razie.' },
      { ru: 'Деньги не пахнут. Проваливай.', pl: 'Pieniądze nie śmierdzą. Spadaj.' },
    ],
    warn: [
      { ru: 'Срок вышел, мальчик. Лучше исчезни.', pl: 'Termin minął, chłopcze. Lepiej zniknij.' },
      { ru: 'Я предупреждал. Второй раз дороже.', pl: 'Ostrzegałem. Drugi raz jest drożej.' },
    ],
    beat: [
      { ru: 'Вот тебе, подонок!', pl: 'Masz, szumowino!' },
      { ru: 'Я вас, гадов, насквозь вижу!', pl: 'Ja was, gadów, na wylot widzę!' },
      { ru: 'Это тебе за мою пенсию!', pl: 'To za moją emeryturę!' },
    ],
    beaten: [{ ru: 'Лежи. Теперь — браслеты.', pl: 'Leż. Teraz — bransoletki.' }],
    cuff: [
      { ru: 'Руки! Давай руки! Браслеты тебе пойдут.', pl: 'Ręce! Dawaj ręce! Bransoletki ci pasują.' },
    ],
    alarmHear: [
      { ru: 'Ага! Теперь серьёзно. Никаких денег!', pl: 'Aha! Teraz na poważnie. Żadnych pieniędzy!' },
      { ru: 'Тревога... ну, придётся встать.', pl: 'Alarm... no, trzeba będzie wstać.' },
    ],
    chase: [
      { ru: 'Стой... стой, мразь... мои колени...', pl: 'Stój... stój, ścierwo... moje kolana...' },
    ],
    giveup: [
      { ru: 'Пусть бежит. Протокол потом составлю.', pl: 'Niech biegnie. Protokół spiszę potem.' },
    ],
  },
};

export const GUARD_COLORS = {
  // Late-Soviet / 1990s kit: a black quilted work jacket, navy railway cap or a fur
  // ushanka, tracksuit bottoms with side stripes. Dark, dull, issued, worn out.
  coat: 0x262a31,
  coatDark: 0x1a1c21,
  quilt: 0x14161a,
  collarFur: 0x4a4038,
  zip: 0x5a5d62,
  patch: 0x111113,
  patchText: 0xc9a93a,
  brass: 0x9a8a4e,
  tracksuit: 0x1f2433,
  stripe: 0xd2d4d6,
  boots: 0x1a1816,
  bootTongue: 0x4a4238,
  sweater: 0x59564f,
  belt: 0x241f1a,
  buckle: 0x6a6c6e,
  cuff: 0x1c1e22,
  armband: 0x2c3a63,
  armbandStripe: 0xc9a93a,
  ribbon: 0x8a3a30,
  bottle: 0x42603c,
  torch: 0x74786b,
  beam: 0xffe3a8,

  // The railway cap, 1980s pattern, and the ushanka.
  capCrown: 0x1d2129,
  capCrownTop: 0x232832,
  capBand: 0x111214,
  capPeak: 0x0d0d0e,
  cockade: 0x2f5a3a,
  fur: 0x6a6054,
  furDark: 0x4a4339,
  hatTop: 0x232427,

  // Skin, and the shade used for bags under the eyes, hollows and the neck.
  skinSwollen: 0xa8604c,
  skinSwollenShade: 0x8a4536,
  skinDried: 0x8d7059,
  skinDriedShade: 0x6e5747,
  nose: 0xbd6a50,
  noseTip: 0xc9533c,
  capillaries: 0xb4503c,
  stubble: 0x4a4238,
  eye: 0x24201c,
  mouth: 0x5a3228,
  eyeWhite: 0xcbbd9c,       // yellowed, never white
  brow: 0x4e463c,
  hair: 0x8c877c,           // grey, what is left of it
  moustache: 0x5e5244,
  nostril: 0x4a2620,
  lip: 0x8a4a3c,
  veins: 0x8e2f26,
  goldTooth: 0xd4a83a,
  lens: 0xfff1c8,
  lensOff: 0x3a3c36,
  baton: 0x1b1b1d,
  batonGrip: 0x2c2926,

  // The second crew. A neat dark-blue kit and a polished cap for the young one; a worn grey-blue
  // militia shirt-coat and a white rubber PR-73 baton for the old one.
  tidyCoat: 0x1c2638,
  tidyCoatDark: 0x141b29,
  tidyBelt: 0x0e0e10,
  tidyCapCrown: 0x1a2336,
  tidyCapTop: 0x222d44,
  tidyBadge: 0xc9a93a,
  skinYoung: 0xc08a6c,
  skinYoungShade: 0xa06f55,
  oldCoat: 0x3b4650,
  oldCoatDark: 0x2c353d,
  oldCapCrown: 0x48535c,
  oldCapTop: 0x56626b,
  oldTrousers: 0x2a2f36,
  batonWhite: 0xd9d8d0,
  batonWhiteGrip: 0xa9a89e,
  cuffSteel: 0x8f9296,
  holster: 0x2a1f16,
  revolver: 0x2e3033,
  revolverGrip: 0x4a3524,
  muzzleFlash: 0xfff1c8,

  dog: 0x6d5a42,
  dogMuzzle: 0x7d6a52,
};

export function rollGuardName(rng = Math.random) {
  const pick = (a) => a[Math.floor(rng() * a.length)];
  const first = pick(GUARD_NAMES.first);
  const patronymic = pick(GUARD_NAMES.patronymic);
  const last = pick(GUARD_NAMES.last);
  return { first, patronymic, last, full: `${first} ${patronymic} ${last}`, formal: `${first} ${patronymic}` };
}

export function rollDogName(rng = Math.random) {
  return DOG_NAMES[Math.floor(rng() * DOG_NAMES.length)];
}
