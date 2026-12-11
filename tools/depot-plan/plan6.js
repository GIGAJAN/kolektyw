// Depot plan no. 6 (#367): the works rebuilt around a transfer table, as plain data in metres.
// Same axes as the game (src/data/depot2.js): x grows east, z grows north, main line at z 0.
// The station tracks come from the game's own layout, so the plan and the game agree.
// tools/depot-plan.html draws this and runs the checks in checks.js on it.
// The data lives in src/data/depot6/ (the game reads it too); this file adds the side-panel text.
export * from '../../src/data/depot6/tracks.js';
export * from '../../src/data/depot6/buildings.js';
export * from '../../src/data/depot6/levels.js';
export * from '../../src/data/depot6/areas.js';

// How things move through the map (shown in the side panel).
export const LOGISTICS = [
  'Wagony: ze stacji na tor ładunkowy, za rozjazd Z5 i z powrotem (zmiana kierunku, jak na każdej bocznicy), przez bramę przesuwną na przesuwnicę, z niej na tory 1–6: lakiernia, hala wagonowa, hala lokomotyw.',
  'Lakiernia to część zespołu hal: własny tor z tej samej przesuwnicy, oddzielona ścianą ogniową; magazyn farb naprzeciw jej ściany ppoż.',
  'Wózki i zestawy kołowe: z hali krótkimi torami wózków za przesuwnicą i torem do toczenia zestawów do wiaty kół.',
  'Szyny: rozładunek z wagonu na torze dojazdowym prosto na stojaki obok.',
  'Ciężarówki: brama północna, droga wokół zakładu, do każdego budynku; brama wschodnia do magazynu, waga zaraz za bramą placu.',
  'Odlewnia: piasek, blachy i złom dowozi droga od bramy północnej wzdłuż płotu, dalej przez plac przy zbiornikach do drogi wokół zakładu.',
  'Węgiel obok kotłowni; olej: cysterna, pompownia, zbiorniki, dystrybutor, plac do zawracania.',
  'Ludzie: pociąg, peron, kładka, portiernia przy bramie wschodniej. Interesanci: brama północna, biuro zakładu tuż za nią, parking osobowy naprzeciw.',
  'Między halami: korytarz zaplecza, trzy przejścia i tunel pod torami (z kanałów rewizyjnych do warsztatów).',
];
export const GAME_NOTES = [
  'Dwie węglarki stoją dziś na torze ładunkowym przy x 84–95, tuż za Z5 (x ≈ 82): w planie stoją na bocznicy magazynu, przy rampie.',
  'Manewr za Z5 i wjazd na bocznicę magazynu dalej kończą się w mgle: na mapie 200 m nie zmieści się łuk R150 (poszerzenie mapy to osobna decyzja).',
  'Biuro zakładu stoi 3 m od bramy: przy cennym łupie strażnik w portierni (okno na bramę) albo zamknięte drzwi.',
  'Wejścia do hal: bramy rolowane od przesuwnicy, drzwi od drogi pożarowej, przejścia przez zaplecze i tunel: kilka dróg do każdej hali.',
  'Tunel pod halami to cicha droga między halami i do warsztatów: strażnicy na górze mogą go przeoczyć.',
  'Przesuwnica 26 m mieści wagon osobowy (24,5 m), towarowy i lokomotywę manewrową; dłuższe wagony (26,4 m) już nie.',
  'Hale skrócone do 54 m: na tor wchodzą 2 wagony osobowe albo 3 towarowe.',
];

// What changed against the hand-edited draft in PR #367 (shown in the side panel).
export const CHANGES = [
  'Malarnia w osobnym budynku bez toru zniknęła: lakiernia to południowa nawa hali (tor 1 z przesuwnicy).',
  'Tor dojazdowy liczony, nie rysowany: łuki R150 (było ok. R55 i R72, podpis R190), 10 m prostej między łukami, rozjazd Z5 1:9 i wykolejnica. Wjeżdża przez wschodni płot prawie prostopadle, więc ścięty narożnik i brama pod 45° nie są potrzebne.',
  'Brama torowa przesuwna: słupki 3,4 i 4 m od osi toru (było 2,3–2,5 m), skrzydło nie wjeżdża na tor.',
  'Przesuwnica 26 m na wagony osobowe (była 11,7 m), kosztem hal: są o 10 m krótsze. Krótkie tory za nią służą wózkom, nie wagonom.',
  'Kładka: schody północne 5 m od toru, kończą się przy drodze; południowe biegną wzdłuż peronu.',
  'Magazyn: rampa przy bocznicy (1,9 m od osi), waga zaraz za bramą placu, droga do wagi nie kończy się na ścianie.',
  'Alejka garaży łączy się z drogą zwykłym skrzyżowaniem, bez wystającego półkola.',
  'Pompownia poza obwałowaniem, przy końcu drogi; ciężarówka na parkingu, nie przodem do płotu.',
  'Plac zestawów kołowych przy warsztatach (z torem do toczenia), plac wózków przy przesuwnicy, złom przy odlewni, skład szyn przy torze dojazdowym.',
  'Nowe: dojazd do kuźni, portiernia przy bramie wschodniej, magazyn farb, garaż zakładowy przy drodze.',
  'Odlewnia dwa razy większa (hala formierni, niższa oczyszczalnia, topialnia z kominem żeliwiaka), skład blach węższy (22 × 10 m) przy płocie.',
  'Hala wagonowa i hala lokomotyw z dachem szedowym (jak warsztaty), świetliki od północy.',
  'Budynki nie są już same prostokąty: odlewnia, kantor (przedsionek od drogi), kuźnia (L), biuro zakładu, garaż z biurem, stołówka z łaźnią, magazyny z biurami, lokomotywownia z dobudowanym warsztatem.',
  'Po audycie: peron przy kładce 5,5 m (3,55 m przejścia przy schodach), magazyn farb 9 m od trafo i naprzeciw ściany ppoż., kuźnia 2,5 m od kanału przesuwnicy.',
  'Po audycie: węglarki na bocznicy magazynu, plac do zawracania cysterny, dłuższy plac manewrowy (27,5 m) i plac na końcu drogi do lokomotywowni.',
  'Po audycie: duże biuro zakładu (ok. 1000 m²) przy bramie północnej, stary kantor to biuro kierownika wydziału; zasieki piasku i droga odlewni.',
  'Po audycie: zaplecze techniczne między halami (7 pomieszczeń, korytarz, 3 przejścia), kantor mistrza na antresoli +4 m, tunel pod torami.',
  'Po audycie końcowym: hala lokomotyw znów 16 m jak w grze (warsztaty i kuźnia 1,2 m na północ); bramy rolowane na 6 torach, drzwi hal od drogi pożarowej; portiernia przy bramie północnej.',
];

