// Wall decoration (src/ui/decor/): invented propaganda posters, Cyrillic stencil signs, a calendar.
// Everything here is MADE UP: no real emblems, leaders, flags or slogans (moodboard: "What we avoid").

// Poster slogans: [Russian headline, small Polish line under it].
export const SLOGANS = [
  ['ЗА ТЁПЛЫЙ ЦЕХ!', 'Za ciepły warsztat'],
  ['КАБЕЛЬ — ЭТО СВЕТ', 'Kabel to światło'],
  ['ЗАВТРА БУДЕТ ЯСНО', 'Jutro będzie jasno'],
  ['ЛИФТ В КОСМОС К ВЕСНЕ', 'Winda w kosmos do wiosny'],
  ['СДАЙ МЕТАЛЛ — ПОЛУЧИ БУДУЩЕЕ', 'Oddaj złom, dostaniesz jutro'],
  ['НАШ ТРУД — НАШ БОРЩ', 'Nasza praca, nasz barszcz'],
  ['ТИХО! СМЕНА СПИТ', 'Cicho, zmiana śpi'],
  ['ШЕСТЬ ЛАМПОЧЕК НА ДВОР', 'Sześć żarówek na podwórko'],
];
export const POSTER_PALETTES = [
  { bg: '#cdb98a', main: '#8a4a35', ink: '#2b2d27', text: '#e8dfc8' },
  { bg: '#8a4a35', main: '#e8dfc8', ink: '#2b2d27', text: '#e8dfc8' },
  { bg: '#4a4f3f', main: '#cdb98a', ink: '#14160f', text: '#e8dfc8' },
  { bg: '#8a9174', main: '#5a3a26', ink: '#2b2d27', text: '#e8dfc8' },
];
export const POSTER_MOTIFS = ['rays', 'gear', 'factory', 'rocket'];

// Stencil signs. kind 'plate' = a metal plate, 'paint' = stencilled straight onto the wall.
export const SIGNS = {
  danger: { text: 'ОПАСНО', kind: 'plate', plate: '#cdb98a', ink: '#8a4a35', hatch: true },
  noEntry: { text: 'НЕ ВХОДИТЬ', kind: 'plate', plate: '#cdb98a', ink: '#8a4a35' },
  shop3: { text: 'ЦЕХ №3', kind: 'paint', ink: '#cdb98a' },
  boiler: { text: 'КОТЕЛЬНАЯ', kind: 'paint', ink: '#cdb98a' },
  exit: { text: 'ВЫХОД', kind: 'plate', plate: '#4a4f3f', ink: '#e8dfc8' },
  farm: { text: 'ФЕРМА №3', kind: 'plate', plate: '#4a4f3f', ink: '#e8dfc8' },
  stairs: { text: 'ПОДЪЕЗД 2', kind: 'plate', plate: '#4a4f3f', ink: '#e8dfc8' },
  phone: { text: 'ТЕЛЕФОН', kind: 'plate', plate: '#4a4f3f', ink: '#e8dfc8' },
};

// Inside generated buildings: per room type, the chance of a poster and of a sign, and which signs fit.
export const ROOM_DECOR = {
  hall: { poster: 0.7, sign: 0.4, signs: ['shop3', 'exit', 'danger'] },
  corridor: { poster: 0.25, sign: 0.5, signs: ['noEntry', 'danger', 'shop3'] },
  office: { poster: 0.8, sign: 0.15, signs: ['noEntry'] },
  storage: { poster: 0.2, sign: 0.5, signs: ['danger', 'noEntry'] },
  basement: { poster: 0, sign: 0.7, signs: ['boiler', 'danger', 'noEntry'] },
  stairwell: { poster: 0.6, sign: 0.3, signs: ['stairs', 'exit'] },
  landing: { poster: 0.5, sign: 0.1, signs: ['stairs'] },
  kitchen: { poster: 0.2, sign: 0, signs: [] },
  flat: { poster: 0.3, sign: 0, signs: [] },
  lobby: { poster: 0.7, sign: 0.4, signs: ['phone', 'exit'] },
  relayHall: { poster: 0.3, sign: 0.6, signs: ['danger', 'shop3'] },
  cableway: { poster: 0, sign: 0.5, signs: ['danger', 'noEntry'] },
  vault: { poster: 0, sign: 0.6, signs: ['noEntry', 'danger'] },
};

// Outside a generated building: the sign over the door and a lamp beside it (per location type).
export const FACADE = {
  kolkhoz: { sign: 'farm', roof: 'gable' },
  panelBlock: { sign: 'stairs', roof: 'flat' },
  phoneExchange: { sign: 'phone', roof: 'flat' },
};
export const FACADE_LAMP = { colour: 0xffb86a, intensity: 7, distance: 11 };
