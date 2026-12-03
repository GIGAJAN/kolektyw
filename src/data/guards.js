// All tunable numbers and text for the OKT railway guards live here, so they can be
// balanced by playing without touching any logic. See docs/NPC_RAILWAY_GUARD.md.

export const GUARD_TUNING = {
  walkSpeed: 1.25,          // m/s on patrol — slow, he is in no hurry
  chaseSpeed: 2.6,          // m/s — deliberately slower than a sprinting player
  turnSpeed: 2.2,           // radians/s

  viewDistance: 14,         // m
  coneAngle: 70,            // degrees, total. Wide, because he is not aiming it
  coneSway: 25,             // degrees he sweeps the beam either side while drunk
  coneSwayPeriod: 4,        // seconds for one full sway
  reactionDelay: 1.8,       // s before he reacts to seeing you. Sober would be 0.4

  arrivalGrace: 8,          // s after the raid starts in which he cannot notice you at all
  hearWalking: 18,          // m
  hearRunning: 30,          // m

  drinkEvery: [25, 40],     // s, random in range. Beam drops to the ground: free window
  drinkFor: 4,              // s

  suspiciousFor: 4,         // s of shouting into the dark before he lets it go
  shakedownRange: 3,        // m — how close he gets before he blocks your way
  shakedownPatience: 6,     // s he waits for your money before he loses his temper
  escapeRange: 8,           // m — walk away during the shakedown and he releases the dog
  chaseMaxTime: 7,          // s before his knee and his lungs give out
  giveUpFor: 5,             // s of wheezing
  bribedFor: 10,            // s of looking the other way

  bribePrice: 40,           // money
  noiseOnShout: 30,         // this is how he really hurts you: it wakes everything else
  asleepChance: 0.2,        // chance per raid that he is passed out in his hut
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

export const DOG_TUNING = {
  followDistance: 1.6,      // m behind the guard while leashed
  smellRadius: 22,          // m — IGNORES WALLS. This is the whole point of the dog
  hearRadius: 35,           // m
  leashedSpeed: 1.25,       // keeps up with the guard
  unleashedSpeed: 4.2,      // m/s — faster than a sprinting player. You cannot outrun it
  catchRange: 1.0,          // m
  tireTime: 10,             // s before the old dog has to stop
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
  drink: [
    { ru: 'Ну, за здоровье.', pl: 'No to zdrowie.' },
  ],
  suspicious: [
    { ru: 'Кто там? Ну кто?!', pl: 'Kto tam? No kto?!' },
    { ru: 'Я всё слышу. У меня собака.', pl: 'Ja wszystko słyszę. Mam psa.' },
    { ru: 'Выходи, хуже будет!', pl: 'Wychodź, bo gorzej będzie!' },
    { ru: 'Думаешь, я дурак?', pl: 'Myślisz, że ja głupi?' },
  ],
  approach: [
    { ru: 'Стой! Стоять, я сказал!', pl: 'Stój! Stać, powiedziałem!' },
    { ru: 'Документы! Где документы?!', pl: 'Dokumenty! Gdzie dokumenty?!' },
    { ru: 'Это железнодорожная собственность! Государственная!', pl: 'To własność kolei! Państwowa!' },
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
  bribed: [
    { ru: 'Вот это другой разговор.', pl: 'O, to inna rozmowa.' },
    { ru: 'Я ничего не видел. Ничего.', pl: 'Nic nie widziałem. Nic.' },
    { ru: 'Иди. И больше не попадайся... на этой неделе.', pl: 'Idź. I więcej się nie daj złapać... w tym tygodniu.' },
  ],
};

export const GUARD_COLORS = {
  coat: 0x4a4f3f,
  coatDark: 0x383c2f,
  brass: 0x9a8a4e,
  tracksuit: 0x2e3340,
  stripe: 0x9aa0a8,
  boots: 0x1a1816,
  bootTongue: 0x4a4238,
  sweater: 0x6e6a5c,
  belt: 0x241f1a,
  cuff: 0x3f4435,
  armband: 0x6b2f2a,
  tie: 0x2a2b31,
  tieKnot: 0x34363d,
  ribbon: 0x8a3a30,
  bottle: 0x42603c,
  torch: 0x74786b,
  beam: 0xffe3a8,

  // The cap: Soviet militsiya pattern, which is why none of it matches the coat.
  capCrown: 0x3a4150,
  capCrownTop: 0x454d5c,
  capBand: 0x5e2724,
  capPeak: 0x141210,
  cockade: 0xa8302a,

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
