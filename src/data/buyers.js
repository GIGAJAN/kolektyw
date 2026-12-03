// Tunable numbers for the alternative buyers (src/market/lombard.js, garage.js).
export const LOMBARD = {
  owner: 'Pan Zdzisław',
  conditionRange: [0.6, 1.1], // how worn the thing is today (rolled once per item per day)
  wobble: 0.1,                // daily mood of the market: +-10%
  haggleWin: 0.5,             // chance that haggling works
  haggleBonus: 0.15,          // +15% when it works
  haggleOffence: 0.1,         // -10% when the owner is offended
  lines: [
    'Wszystko jest używane. Wszystko. Pan też.',
    'Złoto sprawdzam zębem. Tak, to moje własne zęby.',
    'Pamiątka? Dla mnie to towar. Ale współczuję.',
    'Proszę nie dotykać wagi. Waga ma uczucia.',
    'Zegarek chodzi? Ładnie. Szkoda, że nie o tej porze.',
  ],
  win: ['No dobrze, dla pana dołożę. Żona mnie zabije.', 'Ma pan gadane. Niech będzie.'],
  offended: ['Targuje się pan ze mną? W MOIM lombardzie?', 'Teraz to ja się obraziłem. Mniej.'],
};

export const GARAGE = {
  owner: 'Wiktor',
  markup: [0.1, 0.25],       // pays this much over the board price (rolled once per day)
  crackdownBonus: 0.2,       // extra markup while the milicja crackdown news is running
  hotBonus: 0.1,             // extra markup for "hot" items
  hotItems: ['catenary_wire', 'lead_sheathed_cable'], // bought directly, no stripping needed
  hotCopperKg: 15,           // selling this much bright copper at once counts as hot
  ripoffChance: 0.25,
  ripoffPays: [0.55, 0.8],   // share of the promised money you really get
  heatPerDeal: 4,
  heatPerHotDeal: 8,
  lines: [
    'Papierów nie trzeba. Pytań też nie.',
    'Waga? Waga jest, tylko trochę nieśmiała.',
    'Nic nie widziałem, nic nie słyszałem, nic nie kupiłem.',
    'Pan od kabli? Proszę wjeżdżać, drzwi zamykam.',
  ],
  ripoff: [
    'Waga pokazała mniej niż myślałeś. Wiktor wzrusza ramionami: "Ścisnęło."',
    'Ten drut jakoś zszedł z wagą. Wiktor: "Wilgoć, szefie."',
    'Wiktor liczy banknoty szybciej, niż zdążysz mrugnąć. Wychodzi mniej.',
  ],
};

// Sounds (flat, via playUI). Quiet on purpose.
export const BUYER_SOUNDS = { bell: 0.5, coins: 0.6, grumble: 0.7 };
