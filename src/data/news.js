// Market news events heard on the cellar radio (see src/market/events.js).
// Each event moves prices for a few days, then fades away.
//
// effects: { metalOrGroup: percent }, e.g. { copper: +30 }. Groups are listed in NEWS.groups.
// days:    [min, max]: how long it lasts (it fades a little every day).
// weight:  how often it is picked compared to the others.
// truth:   (optional) chance that the news is really true. Rumours are < 1;
//          a false rumour is announced but moves nothing, so the radio is a gamble.
// detail:  the funny second line the radio adds.

export const NEWS = {
  chancePerDay: 0.55,   // chance that a new event starts on a new day
  maxActive: 2,         // never more events at once than this
  flavourChance: 0.5,   // on a day with no event, chance of a flavour-only line (else "nothing new")
  groups: {
    copper: { label: 'Miedź', metals: ['copper_burnt', 'copper_bright'] },
    all: { label: 'Wszystkie metale', metals: null }, // null = every metal
    precious: { label: 'Metale szlachetne', metals: ['silver', 'gold', 'palladium', 'platinum'] },
  },
};

export const EVENTS = [
  {
    id: 'chile_strike', weight: 3, days: [3, 5], effects: { copper: +30 },
    headline: 'Strajk w kopalniach w Chile!',
    detail: 'Górnicy odłożyli kilofy, a my mamy miedź w cenie.',
  },
  {
    id: 'militia_crackdown', weight: 2, days: [2, 4], effects: { all: -15 },
    headline: 'Milicja robi nalot na skupy złomu.',
    detail: 'Skupujący liczą na palcach i płacą mniej, żeby nie wpaść.',
  },
  {
    id: 'tram_line', weight: 2, days: [4, 6], effects: { copper: +15 },
    headline: 'W mieście budują nową linię tramwajową.',
    detail: 'Tramwaj jeździ na miedzi, a budowa jeszcze dłużej.',
  },
  {
    id: 'ukraine_aluminium', weight: 2, days: [3, 5], effects: { aluminium: -25 },
    headline: 'Zalew ukraińskiego aluminium na rynku.',
    detail: 'Cała Ukraina wyniosła łyżki z piwnic. Cena łyżki spada.',
  },
  {
    id: 'battery_plant', weight: 2, days: [3, 5], effects: { lead: +25 },
    headline: 'Fabryka akumulatorów wznawia produkcję.',
    detail: 'Ołów znowu będzie w modzie, przynajmniej do piątku.',
  },
  {
    id: 'old_bridge', weight: 2, days: [3, 4], effects: { steel: -30 },
    headline: 'Rozbiórka starego mostu nad rzeką.',
    detail: 'Pół kraju sprzedaje stal z jednego mostu. Ktoś ma teraz wolne dojście do rzeki.',
  },
  {
    id: 'samovars', weight: 1, days: [2, 4], effects: { brass: +25 },
    headline: 'Moda na mosiężne samowary w stolicy!',
    detail: 'Ktoś w telewizji pił z samowaru i teraz wszyscy chcą.',
  },
  {
    id: 'frost', weight: 2, days: [3, 5], effects: { all: +10 },
    headline: 'Siarczyste mrozy, złomiarze siedzą w domach.',
    detail: 'Mniej złomu na rynku, więc skup płaci więcej. Ty też możesz zmarznąć.',
  },
  {
    id: 'weak_rouble', weight: 1, days: [2, 3], effects: { all: +12 },
    headline: 'Rubel słabnie po raz kolejny.',
    detail: 'Metal drożeje, bo rubel wart jest tyle, co tramwajowy bilet z zeszłego roku.',
  },
  {
    id: 'lost_wagon', weight: 1, days: [2, 4], effects: { steel: +20 }, truth: 0.6,
    headline: 'Podobno na bocznicy zgubiono cały wagon stali.',
    detail: 'Plotka od kolejarza. Może prawda, może po prostu pogubił się z rozkładem.',
  },
  {
    id: 'rumour_copper_cable', weight: 2, days: [3, 5], effects: { copper: +20 }, truth: 0.45,
    headline: 'Plotka: huta ma kupić każdy kabel, jaki ktoś przyniesie.',
    detail: 'Znajomy szwagra brygadzisty słyszał to od drugiego szwagra.',
  },
  {
    id: 'rumour_aluminium', weight: 2, days: [2, 4], effects: { aluminium: +30 }, truth: 0.4,
    headline: 'Podobno ruszają fabryki puszek. Aluminium w górę?',
    detail: 'Nikt nic nie potwierdza, ale wszyscy już kupują. Sprawdź, zanim uwierzysz.',
  },
  {
    id: 'rumour_brass', weight: 1, days: [2, 3], effects: { brass: -20 }, truth: 0.5,
    headline: 'Plotka: skup ma pełne magazyny mosiądzu.',
    detail: 'Mówi się tak od lat, ale czasem akurat jest prawdą.',
  },
  // Precious metals (#36): big swings, they only matter once you bring electronics home.
  {
    id: 'asia_crisis', weight: 2, days: [3, 5], effects: { gold: +25, silver: +10 },
    headline: 'Kryzys w Azji: złoto w górę.',
    detail: 'Jak ludzie się boją, kupują złoto. Jak się nie boją, też kupują. Skup się cieszy.',
  },
  {
    id: 'catalyst_factory', weight: 2, days: [3, 5], effects: { palladium: +30, platinum: +15 },
    headline: 'Fabryka katalizatorów kupuje pallad.',
    detail: 'Każdy samochód w kraju ma w rurze kilka gramów bogactwa. Twoja piwnica też coś ma.',
  },
  {
    id: 'jewellers_stock', weight: 1, days: [2, 4], effects: { silver: -20, gold: -10 },
    headline: 'Jubilerzy wyprzedają zapasy po zamknięciu zakładu.',
    detail: 'Cała ulica Złotników sprzedaje łyżeczki na wagę. Ceny srebra mówią: dziękujemy.',
  },
];

// Flavour-only lines: no price effect, just the radio being the radio.
// Optional: stage [from, to] = only while that elevator stage is being built (index into
// data/elevator.js, 6 = finished); orders: n / missed: n = after n delivered / missed special
// orders. Lines that fit your progress are picked more often (src/market/flavour.js).
export const FLAVOUR = [
  { id: 'elevator_ladder', headline: 'Sąsiad z trzeciej klatki dalej buduje drabinę do nieba.',
    detail: 'Podobno już sięga drugiego piętra. Spółdzielnia pyta o zezwolenie.' },
  { id: 'elevator_fog', headline: 'Prognoza: mgła, a nad blokiem rdzawa wieża.',
    detail: 'Sąsiad twierdzi, że to winda kosmiczna. Dozorca twierdzi, że to anteny.' },
  { id: 'elevator_laundry', headline: 'Prosimy nie wieszać prania na linie windy kosmicznej sąsiada.',
    detail: 'Lina jest miedziana i cieńsza, niż się wydaje. Komunikat spółdzielni.' },
  { id: 'tomatoes', headline: 'Audycja dla działkowców: pomidory w tym roku wyjątkowo zielone.',
    detail: 'Spokojnie, to nie ma związku z cenami złomu.' },
  { id: 'trains', headline: 'Pociąg do stolicy odjedzie z opóźnieniem. Z którego roku, nie podano.',
    detail: 'Dalej cicho i wilgotno, tak jak lubimy.' },
  // Reacting to the elevator's progress:
  { id: 'elev_s0', stage: [0, 0], headline: 'Na podwórku ktoś mierzy sznurkiem coś bardzo dużego.',
    detail: 'Dozorca kiwa głową z niedowierzaniem. Podobno fundament, ale pod co, nie mówi.' },
  { id: 'elev_s1', stage: [1, 1], headline: 'Szyny w ziemi i ślady spawania przy trzepaku.',
    detail: 'Sąsiedzi zakładają się, czy to garaż, czy ogródek. Nikt nie stawia na kosmos.' },
  { id: 'elev_s2', stage: [2, 2], headline: 'Kratownica nad blokiem zasłania słońce na piątym piętrze.',
    detail: 'Spółdzielnia wystawiła mieszkańcom rachunek za cień.' },
  { id: 'elev_s3', stage: [3, 3], headline: 'W podstacji brakuje kabla, a w jednym oknie świeci transformator.',
    detail: 'Elektrycy rozkładają ręce. Sąsiad macha do nich z balkonu.' },
  { id: 'elev_s4', stage: [4, 4], headline: 'Miedziany warkocz znika w chmurach. Gołębie omijają go łukiem.',
    detail: 'Meteorolodzy proszą o nieużywanie liny jako piorunochronu.' },
  { id: 'elev_s5', stage: [5, 5], headline: 'Z wieży ktoś mruga do gwiazd. Gwiazdy na razie nie odpisują.',
    detail: 'Radar działa. Zostało tylko paliwo i odwaga.' },
  { id: 'elev_done', stage: [6, 6], headline: 'Komunikat: winda na podwórku rusza w górę.',
    detail: 'Prosimy zapiąć pasy i wyłączyć żelazko. Piwnica pozdrawia gwiazdy.' },
  // Reacting to special orders at the scrapyard:
  { id: 'order_kind', orders: 1, headline: 'W skupie chwalą jednego złomiarza za terminową dostawę.',
    detail: 'Nazwiska nie podają, ale kierownik patrzy w stronę twojej piwnicy.' },
  { id: 'order_regular', orders: 3, headline: 'Skup złomu: dla stałych klientów znajdzie się lepsza cena.',
    detail: 'Kto dowozi na czas, ten dostaje więcej. Stara zasada, nowy szyld.' },
  { id: 'order_missed', missed: 1, headline: 'Plotka: w skupie ktoś nie dowiózł towaru na czas.',
    detail: 'Kierownik zrobił się cichy i spokojny, a to najgorszy znak.' },
];

// What the radio says on a day with no news at all.
export const QUIET = {
  headline: 'W eterze cisza i trzaski.',
  detail: 'Dziś nic nowego na rynku. Dolej do pieca i czekaj.',
};

// Radio sound tunables (src/market/radio.js). Volumes are 0..1 on top of the master volume.
export const RADIO = {
  interactDistance: 2.4,  // how close you must stand to press E
  typeSpeed: 32,          // characters per second for the typewriter
  sweepSeconds: 1.5,      // the tuning static sweep
  jingleSeconds: 1.8,     // the station chime
  voiceMurmur: 0.45,      // the announcer's blob
  staticBed: 0.12,        // the low static under everything
  sweepVolume: 0.5,
  jingleVolume: 0.5,
  refDistance: 2,         // metres at which the radio is at full volume
};
