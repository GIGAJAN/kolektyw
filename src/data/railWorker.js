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
  greyHair: 0x8c877c,    // grey brows, beards and moustaches
  darkHair: 0x24201c,
  glassesFrame: 0x1c1a18,
  ruddy: 0xa4503e,       // cheeks and drinker's nose, mixed into the skin
};

// Skin tones, dull and weathered: each with its shade (bags, hollows, neck).
export const WORKER_SKINS = [
  { skin: 0xc4906c, shade: 0x9f6f52 },
  { skin: 0xb98a68, shade: 0x956a4f },
  { skin: 0xa9795a, shade: 0x865c44 },
  { skin: 0xd0aa88, shade: 0xa9866a },
  { skin: 0x9c7254, shade: 0x7c5842 },
  { skin: 0xd8bea0, shade: 0xb09478 },   // pale
  { skin: 0xbf8466, shade: 0x9a6248 },   // weathered red-brown
];

// Hair under the hard hat: dark, grey, salt-and-pepper, dull ginger.
export const WORKER_HAIRS = [
  { id: 'dark', color: 0x2e2924, grey: false },
  { id: 'brown', color: 0x4a3f34, grey: false },
  { id: 'grey', color: 0x8c877c, grey: true },
  { id: 'saltPepper', color: 0x6b665e, grey: true },
  { id: 'ginger', color: 0x8a5a38, grey: false },
];

export const WORKER_LOOK = {
  height: [1.70, 1.82],
  age: [40, 55],
  builds: ['thin', 'average', 'belly'],
  // Faces are rolled from these lists, so the five men in a line are told apart at 5-10 m.
  faceHair: ['clean', 'stubble', 'moustache', 'walrus', 'beard', 'greyStubble'],
  jaws: ['narrow', 'square', 'round'],
  noses: ['small', 'long', 'wide', 'red'],
  brows: ['thin', 'bushy', 'grey', 'dark', 'joined'],
  headWidth: [0.85, 1.15],
  headLength: [0.95, 1.10],
  earScale: [0.8, 1.6],
  earStickChance: 0.4,
  glassesChance: 0.3,
  ruddyChance: 0.35,
  baldBackChance: 0.18,
  hatChance: { white: 0.55, orange: 0.45 },
  gloveChance: 0.5,
  notebookChance: 0.5,
};

export const WORKER_TUNING = {
  amble: 1.35,         // m/s, strolling between the wagons
  hurry: 3.4,          // m/s, RUNNING to report a theft
  peeFirst: [60, 140], // s until the first break of a raid (so it is not at second 0)
  peeEvery: [180, 300],// s between breaks: every 3-5 minutes of game time
  peeLasts: [25, 40],  // s at the bush
  inspectLasts: [5, 12],
  noticeRange: 6,      // m, placeholder "can see the theft" distance (the real check is the stealth agent's)
  alarmPause: 1.2,     // s of pointing before he runs off
  // In the depot raid (src/raid/workerAI.js):
  alarmFor: 1.5,       // s he points and shouts before he hurries to the guards
  tellFor: 2.2,        // s he stays by the guard telling him, before going back to work
  reportRange: 3,      // m from a guard at which he tells him
  noGuardWait: 10,     // s he waits when no guard at all can be told, before he goes back to work
  reportMax: 30,       // s: safety net, after this long on the way he shouts to the nearest guard and goes back to work
  stuckFor: 1.5,       // s without moving on the way to a guard (the path ends short of him) before he calls out
  callRange: 6,        // m: within this he can shout to a guard he cannot walk up to
  spotsPerRaid: 6,     // work spots picked from the 8 beside the wagons' bogies
  spotX: 1.9,          // m from the track's middle (the wagon is 2.8 m wide)
  spotDZ: 3.6,         // m from a wagon's middle, level with its bogies
  bushStand: { x: -7.3, z: 6, yaw: -Math.PI / 2 },   // ~1 m outside the grove at (-11, 6, rad 3.5), facing it
  walkTimeout: 60,     // s: a walk that takes longer than this counts as arrived (never stuck for ever)
};

// Sounds (src/raid/sounds/workerSounds.js). All quiet on purpose: you hear him from 15-20 m
// (refDistance is where he is at full volume; the audio system fades him from there).
export const WORKER_SOUNDS = {
  pitch: [90, 130],          // Hz, the voice of each man
  refDistance: 5,            // m, where his small sounds are at full volume
  shoutRefDistance: 12,      // m, a shout carries further
  stepVolume: 0.45,          // boots on gravel
  whistleVolume: 0.16,
  whistleEvery: [20, 40],    // s between a little tune, only while he works at the wagons
  grumbleVolume: 0.3,        // cough, throat-clear, sigh
  grumbleEvery: [14, 30],
  tapVolume: 0.6,           // a knuckle on the axle box
  tapEvery: [2.5, 5],        // s between taps while he inspects
  peeVolume: 0.3,            // zip, trickle, sigh
  trickleVolume: 0.3,       // the quiet trickle on leaves
  shoutVolume: 0.9,          // "Hej!"
  callVolume: 0.8,           // "Ochrona!"
  callDelay: 0.9,            // s after the shout
  secondsPerLetter: 0.08,    // length of a spoken line
};

export function rollWorkerLook(rng = Math.random) {
  const r = (a) => a[0] + rng() * (a[1] - a[0]);
  const pick = (a) => a[Math.floor(rng() * a.length)];
  const age = Math.round(r(WORKER_LOOK.age));
  const skin = pick(WORKER_SKINS);
  const hair = pick(WORKER_HAIRS);
  const hatKind = rng() < WORKER_LOOK.hatChance.white ? 'white' : 'orange';
  const build = pick(WORKER_LOOK.builds);
  const nose = pick(WORKER_LOOK.noses);
  const ruddy = nose === 'red' || rng() < WORKER_LOOK.ruddyChance;
  return {
    height: r(WORKER_LOOK.height),
    age,
    old: (age - WORKER_LOOK.age[0]) / (WORKER_LOOK.age[1] - WORKER_LOOK.age[0]),  // 0..1: how worn he is
    build,
    faceHair: pick(WORKER_LOOK.faceHair),
    jaw: pick(WORKER_LOOK.jaws),
    nose,
    brows: pick(WORKER_LOOK.brows),
    browThick: r([0.07, 0.13]),
    browTilt: (rng() - 0.5) * 0.3,
    headWidth: r(WORKER_LOOK.headWidth),
    headLength: r(WORKER_LOOK.headLength),
    earScale: r(WORKER_LOOK.earScale),
    earsStick: rng() < WORKER_LOOK.earStickChance,
    glasses: rng() < WORKER_LOOK.glassesChance,
    ruddy,
    skin: skin.skin,
    skinShade: skin.shade,
    hairKind: hair.id,
    hair: hair.color,
    hairGrey: hair.grey,
    bald: rng() < WORKER_LOOK.baldBackChance,   // bald back of the head: only tufts at the sides under the hat
    hatKind,
    gloves: rng() < WORKER_LOOK.gloveChance,
    notebook: rng() < WORKER_LOOK.notebookChance,
    hatTilt: (rng() - 0.5) * 0.12,
    voicePitch: r(WORKER_SOUNDS.pitch),            // Hz: his own throat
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
