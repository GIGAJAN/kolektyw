// All tunable numbers and text for the OKT railway guards live here, so they can be
// balanced by playing without touching any logic. See docs/NPC_RAILWAY_GUARD.md.

export const GUARD_TUNING = {
  walkSpeed: 1.25,          // m/s on patrol — slow, he is in no hurry
  chaseSpeed: 2.6,          // m/s — deliberately slower than a sprinting player
  turnSpeed: 2.2,           // radians/s
  roughSlow: 0.55,          // speed share on the worst going (steps, wading the ditch, rails); flat = 1
  roughSlope: 0.35,         // rise per metre walked that counts as fully rough

  viewDistance: 20,         // m — the bigger torch reaches further, so does he
  coneAngle: 70,            // degrees, total. Wide, because he is not aiming it
  coneSway: 25,             // degrees he sweeps the beam either side while drunk
  coneSwayPeriod: 4,        // seconds for one full sway
  reactionDelay: 1.8,       // s before he reacts to seeing you. Sober would be 0.4

  arrivalGrace: 8,          // s after the raid starts in which he cannot notice you at all
  hearWalking: 18,          // m
  hearRunning: 30,          // m

  drinkEvery: [25, 40],     // s, random in range. Beam drops to the ground: free window
  drinkFor: 4,              // s
  smokeEvery: [35, 60],     // s between smoke breaks on patrol (torch off, papirosa lit)
  smokeFor: 10,             // s
  smokeSight: 0.35,         // with the torch off he sees only this share of viewDistance

  suspiciousFor: 4,         // s of shouting into the dark before he lets it go
  shakedownRange: 3,        // m — how close he gets before he blocks your way
  shakedownPatience: 6,     // s he waits for your money before he loses his temper
  escapeRange: 8,           // m — walk this far from him mid-shakedown and he calls after you again
  summonTime: 30,           // s you have to walk up and pay once he has seen you, before he lets the dog go
  chaseMaxTime: 7,          // s before his knee and his lungs give out
  giveUpFor: 5,             // s of wheezing
  bribedFor: 10,            // s of looking the other way

  bribePrice: 40,           // money
  dogChance: 0.5,           // chance, rolled each raid per guard, that he has a dog with him at all
  noiseOnShout: 30,         // this is how he really hurts you: it wakes everything else

  hitReach: 1.5,            // m — how close he has to be to land the baton
  windup: 0.5,              // s with the baton raised: the player's cue to step back
  swingTime: 0.15,          // s of the blow itself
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
// like a barge, and every blow counts. Sprinting (3.4 m/s) still outruns both;
// walking (1.9 m/s) outruns neither once they chase.
export const GUARD_VARIANT_TUNING = {
  kaban:  { walkSpeed: 1.05, chaseSpeed: 2.25, turnSpeed: 1.7, chaseMaxTime: 6, windup: 0.62, hitDamage: 30, hitReach: 1.6 },
  suchar: { walkSpeed: 1.6,  chaseSpeed: 3.05, turnSpeed: 2.9, chaseMaxTime: 9, windup: 0.40, hitDamage: 16, hitReach: 1.45 },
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
  hearRunning: 10,          // m: a running player is heard this close, even behind a wall
  runSpeed: 4.2,            // m/s: faster than this counts as running
  maxJump: 1.5,             // a bigger jump in one frame is a teleport, not running
  investigateFor: 4,        // s spent looking at a sound before going back to the route
  investigateSpeed: 2.1,
  // Radius in which each kind of 'raid:noise' event is heard.
  noiseRadius: { gate: 24, grinder: 30, cut: 8, breaker: 40, door: 12, hide: 5 }, // hide: stepping out of a locker (#152) // door: a creaking hinge (#151)
  stepEvery: 0.72,          // s between boot sounds
  stepVolume: 0.5,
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
  shakedown: [
    { ru: 'Ну что, будем оформлять? Или договоримся?', pl: 'No co, będziemy spisywać? Czy się dogadamy?' },
    { ru: 'Протокол — это бумага. Бумага — это время.', pl: 'Protokół to papier. Papier to czas.' },
    { ru: 'Я человек не злой. Я человек бедный.', pl: 'Ja nie jestem zły człowiek. Ja jestem biedny człowiek.' },
    { ru: 'Что у тебя в сумке? Покажи... ай, не надо. Сколько?', pl: 'Co masz w torbie? Pokaż... a nie, nie trzeba. Ile?' },
  ],
  release: [
    { ru: 'Шарик! Взять!', pl: 'Szarik! Bierz!' },
  ],
  // Same moment for a guard with no dog: he comes for you himself.
  releaseSolo: [
    { ru: 'Ну всё. Сам приду — пеняй на себя!', pl: 'No to koniec. Sam przyjdę — miej pretensje do siebie!' },
    { ru: 'Я тебя предупреждал!', pl: 'Ostrzegałem cię!' },
  ],
  chase: [
    { ru: 'Стой... ты... стой!', pl: 'Stój... ty... stój!' },
    { ru: 'Я... тебя... догоню...', pl: 'Ja... cię... dogonię...' },
    { ru: 'Чёрт... нога...', pl: 'Cholera... noga...' },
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
  bribed: [
    { ru: 'Вот это другой разговор.', pl: 'O, to inna rozmowa.' },
    { ru: 'Я ничего не видел. Ничего.', pl: 'Nic nie widziałem. Nic.' },
    { ru: 'Иди. И больше не попадайся... на этой неделе.', pl: 'Idź. I więcej się nie daj złapać... w tym tygodniu.' },
  ],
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
