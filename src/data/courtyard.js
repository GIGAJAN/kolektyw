// Tunable numbers and texts for the courtyard, the elevator build site and the ending (#88).
// (Stage needs and Heat live in data/elevator.js; the Trader tunes those.)

// Where the build site stands in the courtyard (metres; the cellar door is at z = +12).
export const SITE = { x: 0, z: -3, slab: 6, towerHeight: 22, tetherHeight: 140 };

// Donate buttons on the panel: a fixed step (kg for metal, roubles for money) plus "all you can".
export const DONATE_STEP = { metal: 10, money: 1000 };

// How long a freshly finished part takes to grow out of the ground (seconds).
export const GROW_SECONDS = 2.2;

// The ending: seconds from "yes, I'm leaving" until the credits start.
export const ENDING = {
  rideSeconds: 26,      // the ride up the tether
  riseHeight: 260,      // metres the capsule climbs
  fadeStart: 20,        // the screen starts fading to the night sky
  creditsSeconds: 40,   // how long the credits scroll
};

// Credits (Polish). Roles only, no personal names. Photos: same list as the README.
export const CREDITS = [
  { big: 'ZŁOMIARZ' },
  { line: 'Winda kosmiczna ze złomu. Dlaczego nie?' },
  { gap: true },
  { head: 'Zespół' },
  { line: '🔦 Raider: wyprawy, ciemne budynki i strażnicy' },
  { line: '🔥 Boss of the Cellar: piwnica i podwórko' },
  { line: '💰 Trader: złomowisko, rynek i ceny' },
  { gap: true },
  { head: 'Zrobione z' },
  { line: 'Claude Code' },
  { gap: true },
  { head: 'Zdjęcia (Wikimedia Commons)' },
  { small: 'Malaya Vishera abandoned railway depot: Artem Svetlov, CC BY 2.0' },
  { small: 'Former Karosta Boiler House: ---=XEON=---, CC BY 3.0' },
  { small: 'St. Petersburg. The old abandoned factory 6: Sergei F, CC BY 2.0' },
  { small: 'Khrushchyovka in Kyiv: Dio vinogradoff, CC BY-SA 4.0' },
  { small: 'Duga radar system, wreckage of electronic devices: Jorge Franganillo, CC BY 2.0' },
  { small: 'DUGA Radar Array near Chernobyl: Ingmar Runge, CC BY 3.0' },
  { small: 'Zdjęcia posłużyły tylko za wzór nastroju. Wszystkie miejsca w grze są zmyślone.' },
  { gap: true },
  { line: 'Strażnik został na dole i jeszcze długo macha butelką.' },
  { gap: true },
];
