// The railway worker (pracownik kolei): numbers, colours and the random look.
// DRAFT: nothing in the raid uses this yet. See docs/NPC_RAILWAY_WORKER.md.
// Everything is in metres and seconds, like src/data/guards.js.

export const WORKER_COLORS = {
  // Navy quilted work jacket (kufajka): bluer and darker than the guards' black one.
  coat: 0x222b3d,
  quilt: 0x171e2d,
  trousers: 0x1f2636,
  boots: 0x171514,
  bootSole: 0x0e0d0c,
  // Hi-vis vest, washed out and dirty. Never neon.
  vest: 0xa8623a,
  vestDark: 0x8a4e2f,
  reflect: 0x9a9890,
  // Hard hats, faded.
  hatWhite: 0xc9c6b8,
  hatOrange: 0xb0703f,
  hatBand: 0x5a5850,
  // Work gloves and the notebook in the vest pocket.
  glove: 0x7a7260,
  notebook: 0x8f8a78,
  pen: 0x2c3a63,
  // Face bits.
  eyeWhite: 0xcbbd9c,
  eye: 0x24201c,
  mouth: 0x5a3228,
  nostril: 0x2a1c16,
  stubble: 0x4a4238,
};

// Skin tones, dull and weathered: each with its shade (bags, hollows, neck).
export const WORKER_SKINS = [
  { skin: 0xc4906c, shade: 0x9f6f52 },
  { skin: 0xb98a68, shade: 0x956a4f },
  { skin: 0xa9795a, shade: 0x865c44 },
  { skin: 0xd0aa88, shade: 0xa9866a },
  { skin: 0x9c7254, shade: 0x7c5842 },
];

export const WORKER_HAIRS = [0x8c877c, 0x6e665a, 0x5b5148, 0x7a6c50, 0x3a332c];

export const WORKER_LOOK = {
  height: [1.70, 1.82],
  age: [40, 55],
  builds: ['thin', 'average', 'belly'],
  faceHair: ['clean', 'stubble', 'moustache', 'moustache'],   // moustache twice: the most common
  browThick: [0.07, 0.13],
  noseScale: [0.8, 1.3],
  headWidth: [0.95, 1.1],
  hatChance: { white: 0.55, orange: 0.45 },
  gloveChance: 0.5,
  notebookChance: 0.5,
};

export const WORKER_TUNING = {
  amble: 1.1,          // m/s, strolling between the wagons
  hurry: 1.6,          // m/s, going to report a theft
  peeFirst: [60, 140], // s until the first break of a raid (so it is not at second 0)
  peeEvery: [180, 300],// s between breaks: every 3-5 minutes of game time
  peeLasts: [25, 40],  // s at the bush
  inspectLasts: [10, 25],
  noticeRange: 6,      // m, placeholder "can see the theft" distance (the real check is the stealth agent's)
  alarmPause: 1.2,     // s of pointing before he runs off
};

export function rollWorkerLook(rng = Math.random) {
  const r = (a) => a[0] + rng() * (a[1] - a[0]);
  const pick = (a) => a[Math.floor(rng() * a.length)];
  const age = Math.round(r(WORKER_LOOK.age));
  const skin = pick(WORKER_SKINS);
  const hatKind = rng() < WORKER_LOOK.hatChance.white ? 'white' : 'orange';
  return {
    height: r(WORKER_LOOK.height),
    age,
    old: (age - WORKER_LOOK.age[0]) / (WORKER_LOOK.age[1] - WORKER_LOOK.age[0]),  // 0..1: how worn he is
    build: pick(WORKER_LOOK.builds),
    faceHair: pick(WORKER_LOOK.faceHair),
    thickMoustache: rng() < 0.4,
    browThick: r(WORKER_LOOK.browThick),
    browTilt: (rng() - 0.5) * 0.3,
    noseScale: r(WORKER_LOOK.noseScale),
    headWidth: r(WORKER_LOOK.headWidth),
    earScale: 0.8 + rng() * 0.6,
    skin: skin.skin,
    skinShade: skin.shade,
    hair: pick(WORKER_HAIRS),
    bald: rng() < 0.15,          // little hair under the hat; shows at the temples only
    hatKind,
    gloves: rng() < WORKER_LOOK.gloveChance,
    notebook: rng() < WORKER_LOOK.notebookChance,
    hatTilt: (rng() - 0.5) * 0.12,
  };
}

// Plain everyday names, never mocking (see docs/NPC_RAILWAY_GUARD.md for the guards' style).
const FIRST = [
  ['Сергей', 'Серёга'], ['Алексей', 'Лёха'], ['Владимир', 'Вова'], ['Николай', 'Коля'],
  ['Андрей', 'Андрюха'], ['Юрий', 'Юра'], ['Олег', 'Олежа'], ['Василий', 'Вася'],
  ['Дмитрий', 'Дима'], ['Игорь', 'Игорёк'],
];
const PATRONYMIC = ['Иванович', 'Петрович', 'Сергеевич', 'Николаевич', 'Алексеевич', 'Михайлович', 'Васильевич', 'Андреевич'];
const LAST = ['Лебедев', 'Смирнов', 'Кузнецов', 'Попов', 'Соколов', 'Морозов', 'Новиков', 'Фёдоров', 'Волков', 'Зайцев'];

export function rollWorkerName(rng = Math.random) {
  const pick = (a) => a[Math.floor(rng() * a.length)];
  const [first, nick] = pick(FIRST);
  const patronymic = pick(PATRONYMIC);
  const last = pick(LAST);
  return { first, nick, patronymic, last, full: `${first} ${patronymic} ${last}`, formal: `${first} ${patronymic}` };
}
