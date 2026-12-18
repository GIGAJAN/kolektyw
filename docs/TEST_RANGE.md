# Poligon testowy (projekt, jeszcze nie zbudowany)

Napisane 2026-12-18. **To jest tylko projekt.** Nic z tego nie ma jeszcze w grze; budujemy to później, zadaniami z sekcji „Podział na zadania” na końcu.

## Po co
Dziś każdą zmianę ruchu, światła albo podnoszenia sprawdzamy w zajezdni albo w depo 6: trzeba tam dojść, coś znaleźć, a strażnik przeszkadza. Poligon to **jedno miejsce, gdzie wszystko, czego dotyka gracz, stoi obok siebie z podpisanymi wymiarami**:
- **Ludzie** wchodzą jednym klawiszem i w 5 minut sprawdzają, czy wspinanie, schody, światło i drzwi dalej działają po czyimś PR-ze.
- **Testy headless** (`godot/test/*.gd`) mogą ładować gotowe przeszkody z poligonu zamiast budować za każdym razem własny świat z kodu.
- **Granice są widoczne.** Przy każdej liczbie z gry (krok 0,4 m, chwyt 1,8 m, murek 0,15–0,45 m) stoją przeszkody **tuż pod i tuż nad** granicą (kilka cm, tyle, ile gra mierzy pewnie). Jeśli ktoś zmieni liczbę w `player.json`, od razu widać, która przeszkoda „przeskoczyła” na drugą stronę.

## Liczby, na których stoi projekt
Wszystko z `godot/data/player.json` (PLAYER), `godot/scripts/player_ledge.gd`, `godot/scripts/player.gd` i `godot/data/stealth.json`. **Jeśli któraś zmieni się w danych, wymiary przeszkód poligonu idą za nią** (patrz zadanie TR-1: wymiary liczone z danych, nie wpisane na sztywno).

| Co | Wartość | Skąd |
|---|---|---|
| Promień gracza | 0,35 m (szerokość 0,70 m) | `radius` |
| Wysokość ciała stojąc | 1,82 m (oczy 1,70 + zapas 0,12) | `eyeHeight` + `headroom`, `player.gd` `_apply_capsule` |
| Wysokość ciała kucając (i w ślizgu) | 1,17 m (oczy 1,05 + 0,12) | `crouchEyeHeight` + `headroom` |
| Krok bez skakania (stopień, krawężnik) | do 0,40 m | `stepHeight` |
| Najbardziej stroma rampa do wejścia | 40° | `stepMaxSlopeDeg` |
| Skok w górę | ok. 0,70 m (4,27² / (2 × 13)) | `jumpSpeed`, `gravity` |
| Czas w powietrzu na płaskim | ok. 0,66 s | jw. |
| Skok w dal (płasko) | ok. 2,0 m idąc (3 m/s), ok. 3,6 m w biegu (5,5 m/s) | `walkSpeed`, `runSpeed` × czas w powietrzu |
| Najniższa krawędź do wspinania | 0,40 m nad stopami | `ledgeMinRise` |
| Najwyższa krawędź do wspinania | 1,80 m nad miejscem, z którego się odbiłeś | `ledgeReach` |
| Szybki przeskok (bez zawiśnięcia) | krawędź niżej niż 1,0 m | `ledgeQuickBelow` |
| Murek do przeskoczenia | grubość 0,15–0,45 m | `MIN_WALL`, `DEEP` w `player_ledge.gd` |
| Cieńsze niż 0,15 m (rura, poręcz, szyna) | nie łapie się | `MIN_WALL` |
| Grubsze niż 0,45 m (skrzynia, platforma) | stajesz na górze | `DEEP` |
| Spadek za murkiem (od góry murka) | najwyżej 1,6 m, inaczej nie przeskakujesz | `MAX_DROP` |
| Ślizg | 1 s, 7 m/s na starcie, oczy 0,5 m | `slideTime`, `slideSpeed`, `slideEyeHeight` |
| Drabina | 1,3 m/s | `climbSpeed` |
| „Na tle nieba” (widać cię 1,6× lepiej) | od 2,2 m nad ziemią | `skylineFrom`, LIGHT `skyline` |
| Zasięg ręki (podnoszenie, drzwi) | 2,2 m | `pickupRange` |
| Torba | 20 kg | `bagCapacityKg` |
| Hałas lądowania | od upadku 0,8 m | FALL `loudFrom` |

**Jeszcze nie przeniesione do Godota** (strefy na nie projektujemy już teraz, ale oznaczamy je jako „czeka”): leżenie i czołganie (`proneEyeHeight` 0,35 jest w danych, ale `player.gd` go nie używa), kontuzje od upadku (FALL `hurtFrom` 2,5 m), krótszy zasięg chwytu z ciężką torbą (`ledgeReachLoad`), chowanie się w szafie.

## Jak się tam wchodzi
- **Klawisz F9 w wersji debug** (jak F8 do galerii tekstur PS1, `places.gd:41`): F9 przenosi na poligon, drugi F9 wraca do piwnicy. W paczce dla graczy klawisz nie działa.
- Nowe miejsce `test_range` w `PLACES` w `godot/scripts/places.gd` (**plik wspólny**: jedna linia) i scena `godot/scenes/places/test_range.tscn`, budowana z kodu (`godot/scripts/test_range/*.gd`), jak depo 6. Bez rajdu: nie ma zegara rajdu, strażników ani utraty torby.
- Na poligonie zegar świata stoi (zawsze noc, 23:00), żeby światło było zawsze takie samo.

## Wygląd (moodboard)
Poligon wygląda jak **opuszczony plac ćwiczeń straży kolejowej / ośrodek szkolenia OSP z lat 70.**: betonowe płyty, mur z cegły, skrzynie z desek, stare szyny. Nie jak szary „deweloperski” poziom z siatką.
- Kolory tylko z palety moodboardu (`MOODBOARD.md` §2), przez `palette.gd`: beton `#8f8d84` i ciemny beton `#5f5d56`, ziemia `#5b5443`, cegła `#8a4a35`, rdza `#5a3a26`, deski `#5a3a26`/`#5a4632`, mgła `#2b2d27`, niebo nocne `#0e1220`, lampy sodowe `#ffb86a`, rtęciowe `#bcd0cc`.
- **Podpisy wymiarów** jako farba na ścianie albo tabliczka z blachy, kolor jak tekst UI `#e8dfc8`, krzywo, wyblakłe (np. „0,45 m”, „1,80”). To jedyna nowa rzecz w stylu: **dopisać do moodboardu** w §3 (miejsca) linijkę o poligonie i jego tabliczkach.
- „What we avoid” (§9): **żadnych tekstur powtarzanych jak kafelki** (brud i zacieki na całym obiekcie, jak ściany depo 6 #501), żadnych jaskrawych kolorów (żadnej żółto-czarnej taśmy z gier testowych: oznaczenia granic to wyblakła biel i rdza), żadnych prawdziwych logo, żadnej broni (to nie strzelnica, mimo nazwy).
- Mgła jak na rajdzie, ale słabsza (`#2b2d27`, widać ok. 25 m), żeby cały poligon dało się ogarnąć wzrokiem.

## Układ: szkic
Plac 64 × 44 m otoczony murem z cegły 2,5 m. Oś X na wschód, Z na południe, (0, 0) w lewym górnym rogu. Gracz pojawia się przy bramie (S) na dole.

```
 X→ 0        8        16       24       32       40       48       56     64
Z  +--------------------------------------------------------------------+
0  | [A] STOPNIE    | [B] RAMPY      | [C] MURKI (siatka 7 × 4)          |
   |  8 × 10 m      |  8 × 10 m      |  24 × 10 m                        |
   |  ▁▂▃▄ schody   |  ◢ 15° 30°     |  ▌▌▌▌▌▌▌  grubość →               |
   |                |  ◢ 39° 41° 50° |  ▌▌▌▌▌▌▌  wysokość ↓              |
10 +----------------+----------------+-----------+-----------------------+
   | [D] SKRZYNIE i PLATFORMY        | [E] DRABINY| [F] WĄSKIE i NISKIE  |
   |  16 × 10 m                      |  8 × 10 m  |  16 × 10 m           |
   |  □ ▣ ■ █ stosy, "wentylacja"    |  ‖ 3 m     |  ║ ║ szerokości      |
   |                                 |  ‖ 6 m→dach|  ═══ niskie stropy   |
20 +--------------------------------+------------+-----------------------+
   | [G] PRZEPAŚCIE i DOŁY                     | [H] SZYNY i ŚLIZG       |
   |  rozbieg 10 m → szczeliny 1,0 … 4,0 m     |  tor 1520 mm, 20 m      |
   |  doły 1,0 / 1,6 / 1,8 / 2,0 m, parapet    |  pas do ślizgu 14 m     |
30 +---------------------------+---------------+-------------------------+
   | [L] HALA ŚWIATŁA          | [P] POWIERZCHNIE  | [I] INTERAKCJE       |
   |  20 × 12 m, dach, okna    |  10 pasów 2 × 6 m | półki, kable, drzwi, |
   |  ciemno ← lampy → jasno   |  beton…trawa      | ciężkie, pojemniki   |
   |                           |                   |                      |
44 +---------------------------+------[S] brama----+----------------------+
```

Strefy rozdziela 2 m przejścia z betonowych płyt, żeby z każdej strefy było widać jej tabliczkę.

## Strefy

### [A] Stopnie i schody (8 × 10 m)
| Element | Wymiary | Co sprawdza |
|---|---|---|
| Rząd pojedynczych stopni | wysokości 0,10 / 0,20 / 0,30 / **0,38** / **0,42** / 0,50 m, każdy 1,2 m szeroki, 1 m głęboki | Do 0,40 wchodzisz bez skoku, kamera wygładza (`player_stairs.gd`). 0,42 i 0,50: już się nie wchodzi, łapie wspinanie (`ledgeMinRise` 0,40) |
| Schody zwykłe | 10 stopni po 0,17 m wysokości, 0,28 m głębokości, szerokość 1,5 m, do podestu 1,7 m | Płynne wejście i zejście, bez „podskakiwania” w dół (test 1b w `movement_test.gd`) |
| Schody strome | 8 stopni po 0,25 × 0,20 m (jak w piwnicy / na nastawni) | Krótki stopień: nie zahacza, nie gubi podłogi |
| Krawężnik + rynna | 0,15 m krawężnik, za nim 0,3 m rowek | Chodzenie w biegu przez drobne nierówności |

### [B] Rampy (8 × 10 m)
Pięć ramp 1,5 m szerokich, każda wznosi się na 1,5 m: **15°, 30°, 39°, 41°, 50°**. Do 40° (`stepMaxSlopeDeg`) wchodzisz, 41° i 50° ześlizgujesz się w dół. Na górze wspólny podest 1,5 m, z którego schodzi się schodami z [A]. Sprawdza też zjazd ślizgiem w dół rampy.

### [C] Murki (24 × 10 m): najważniejsza strefa wspinania
Siatka **7 grubości × 4 wysokości** = 28 murków, każdy 1,2 m szeroki, z 1,5 m odstępu. Za murkami 0,6 / 1,0 / 1,4 m płaski grunt na wysokości startu. Spadek liczy się **od góry murka**, a może mieć najwyżej 1,6 m (`MAX_DROP`), więc za rzędem 1,76 m grunt jest na podeście 0,4 m (spadek 1,36 m).

| | 0,10 | **0,12** | **0,22** | 0,30 | **0,38** | **0,52** | 0,80 |
|---|---|---|---|---|---|---|---|
| **0,6 m** | nie łapie | nie łapie | przeskok | przeskok | przeskok | staje na górze | staje |
| **1,0 m** | nie łapie | nie łapie | przeskok | przeskok | przeskok | staje | staje |
| **1,4 m** | nie łapie | nie łapie | przeskok | przeskok | przeskok | staje | staje |
| **1,76 m** | nie łapie | nie łapie | przeskok | przeskok | przeskok | staje | staje |

**Dlaczego nie 0,14 / 0,16 i 0,44 / 0,46:** `player_ledge.gd` szuka krawędzi krokami co 6 cm i mierzy głębokość co 5 cm, więc murek w odległości do ~6 cm od granicy raz się łapie, a raz nie. Takie przypadki pokazują błąd tam, gdzie go nie ma. Kolumny są więc o ~7 cm od granic (0,15 i 0,45), a **dodatkowy rząd „pas niepewności”** (0,14 / 0,16 / 0,44 / 0,46 na 1,0 m, z tabliczką „może tak, może nie”) stoi osobno, tylko do oglądania, bez testu.

„Nie łapie” = rura / poręcz: najwyżej skok. „Przeskok” = podciąga się i spada po drugiej stronie (#451). „Staje” = zostaje na górze. Wiersz 0,6 m sprawdza szybki przeskok (poniżej `ledgeQuickBelow` 1,0), 1,76 m sam koniec zasięgu (z zapasem kilku cm, jak niżej).

Do tego trzy murki specjalne obok siatki:
- **Murek nad dołem**: 0,30 × 1,0 m, za nim ziemia **1,5 m poniżej góry murka** (0,5 m poniżej startu: przeskakujesz) i drugi taki sam z ziemią **1,7 m** poniżej góry (nie przeskakujesz: `MAX_DROP` 1,6).
- **Murek 1,85 m**: tuż ponad zasięgiem; nie da się bez podsadzki. Obok skrzynia 0,4 m: z niej już się da (zasięg liczy się od miejsca odbicia).
- **Poręcz wzdłuż patrzenia**: rura 0,05 m leżąca wzdłuż osi, na której gracz nie może „stanąć bokiem” (test „wąska w bok” w `player_ledge.gd`).

### [D] Skrzynie i platformy (16 × 10 m)
| Element | Wymiary | Co sprawdza |
|---|---|---|
| Skrzynie pojedyncze | 1,0 × 1,0 m, wysokości 0,4 / 0,8 / 1,2 / 1,6 / **1,76** / **1,84** m | Wejście na skrzynię; 1,84 nie da się z ziemi |
| Schodki ze skrzyń | 0,8 → 1,6 → 2,4 m | Łańcuch wspinania; z 1,6 na 2,4 zasięg od nowego miejsca |
| Skrzynia 2,2 m + skrzynia 0,8 m obok | | Wspinanie piętrami |
| „Wentylacja” | skrzynia 1,2 m, nad nią strop na 2,6 m (1,4 m prześwitu) | Wspinasz się i zostajesz w kucki (`finished_stand = false`) |
| Za niski prześwit | jak wyżej, strop na 2,3 m (1,1 m < 1,17) | Brak chwytu, nie wciska w sufit |
| Skrzynia przy ścianie z daszkiem | daszek 0,5 m nad krawędzią | Szyb nad głową zajęty: brak chwytu (`_blocked_tall`) |
| Paleta 0,15 m | | Zwykły krok, bez wspinania |

### [E] Drabiny (8 × 10 m)
- Drabina 3 m na pomost 3 m (z barierką 1,0 m z rury 0,05 m: nie łapie się).
- Drabina 6 m na płaski dach budki 6 × 4 m. Na dachu jesteś „na tle nieba” (od 2,2 m), pasek WIDOCZNOŚĆ rośnie 1,6×. Krawędź dachu bez barierki: zejście = upadek 6 m (głośne lądowanie; kontuzja, gdy zostanie przeniesiona).
- Testy: `ladder_test.gd` (wchodzenie, zejście, zeskok z drabiny).

### [F] Wąskie przejścia i niskie stropy (16 × 10 m)
| Element | Wymiary | Co sprawdza |
|---|---|---|
| Szczeliny między ścianami | szerokości 0,60 / **0,68** / **0,72** / 0,80 / 1,00 m, długość 3 m | 0,70 to szerokość gracza: 0,68 nie przejdzie, 0,72 przejdzie |
| Niski strop | prześwity 2,00 / **1,84** / **1,80** / 1,40 / **1,19** / **1,15** m, każdy tunel 4 m | 1,84 przejdzie stojąc, 1,80 tylko w kucki; 1,19 w kucki, 1,15 nie (czeka na czołganie) |
| Wstawanie pod stropem | tunel 1,40 m kończy się w środku | Puszczasz kucanie: nie wstajesz, dopóki jesteś pod stropem |
| Rura nad przejściem | rura Ø 0,1 m na wysokości 1,75 m | Uderzenie głową: trzeba kucnąć |
| Pod wagonem (czeka) | podwozie 0,6 m nad ziemią | Tylko leżąc (gdy przyjdzie czołganie) |

### [G] Przepaście i doły (32 × 10 m)
- **Rozbieg 10 m** (wystarczy do pełnej prędkości biegu), potem szczeliny po 1,5 m szerokości o długości **1,0 / 1,5 / 2,0 / 2,5 / 3,0 / 3,5 / 4,0 m**. Głębokość 1,6 m (da się wyjść). Z chodu przeskakujesz do ~2,0 m, z biegu do ~3,5 m; 4,0 m nie. Z kucania przy krawędzi chwytasz drugi brzeg, jeśli jest w zasięgu.
- **Doły do wyjścia** 2 × 2 m o głębokości **1,0 / 1,6 / 1,76 / 1,84 / 2,0 m**: z 1,76 wychodzisz wspinaniem, z 1,84 nie (do dołów 1,84 i 2,0 dokładamy drabinę, żeby nikt nie utknął).
- **Parapet nad przepaścią**: murek 0,30 × 1,0 m na krawędzi spadku 3 m: nie wolno przeskoczyć (spadek > 1,6 m).
- **Lądowanie z wysokości**: pomost 0,8 / 1,5 / 2,5 m nad ziemią, z którego się zeskakuje: hałas od 0,8 m (pasek HAŁAS), ugięcie kamery (`landDip` od 0,3 m).

### [H] Szyny i ślizg (16 × 10 m)
- **Tor 20 m**: rozstaw 1520 mm (szeroki, jak w depo), szyny 0,18 m nad podkładami, na podsypce (`surface` = `gravel`). Sprawdza: szyna **nie jest łapana** do wspinania (#451), przechodzi się przez nią krokiem (0,18 < 0,40), bieg wzdłuż toru nie podskakuje.
- **Rozjazd i kozioł oporowy** na końcu toru: kozioł 1,1 m wysoki, 0,5 m gruby: staje się na nim (> 0,45).
- **Pas do ślizgu 14 m** z betonu, w połowie belka na wysokości 1,3 m (wyższa niż ciało w kucki 1,17, niższa niż stojąc 1,82): przejeżdżasz pod nią tylko ślizgiem albo w kucki. Linie co 1 m na ziemi pokazują, jak daleko dojeżdża ślizg (ok. 4–5 m przy 7 m/s, zwalniając).

### [L] Hala światła (20 × 12 m)
Zamknięta hala z cegły z dachem (żadnego księżyca w środku), brama 4 m od strony placu. Podzielona na **5 pól po 4 m**, na podłodze wymalowane numery:

| Pole | Światło | Co powinien pokazać pasek WIDOCZNOŚĆ / oko |
|---|---|---|
| L1 Ciemność | nic | Najniżej (LIGHT `base` 0,08); w kucki jeszcze mniej (×0,6), w bezruchu ×0,8 |
| L2 Jedna lampa | żarówka `#ffd98a` na kablu, 3 m nad podłogą | Rośnie bliżej lampy, spada w cieniu filaru 0,6 × 0,6 m pod nią |
| L3 Dwie lampy | dwie jak wyżej, 3 m od siebie | Więcej niż L2 (`perLamp` 0,12, `LAMP gain` 2,5) |
| L4 Rtęciówka | zimna lampa hali `#bcd0cc`, jak w depo 6 | Porównanie z L2 |
| L5 Okna | dwa wybite okna z sodową lampą `#ffb86a` na zewnątrz | Paski światła przez okno, ściana zasłania (`stealth_test.gd` „ściana odcina lampę”) |

Do tego:
- **Latarka**: tablica na ścianie końcowej z trzema podpisanymi kółkami na 2 / 5 / 10 m: oświetlasz i widzisz zasięg; włączona latarka podnosi pasek (`beam` 0,95), a z 8 m wycieka światło widoczne z boku (TORCH_LEAK).
- **Latarka na ziemi** (G): położona w L1 świeci jak lampa i zdradza gracza, który w niej stoi.
- **Wskaźnik**: na ścianie przy wyjściu z hali duża tablica z aktualną liczbą WIDOCZNOŚĆ i HAŁAS (tylko w wersji debug), żeby porównywać pola bez zgadywania z oka.
- **Pole „nieba”**: zewnętrzne schody na dach hali (4 m): na dachu `skyline` 1,6×.
- **Manekin strażnika** (zadanie TR-6): nieruchoma figura strażnika w bramie hali, patrząca do środka; tablica pokazuje, jak szybko by cię zauważył (SPOT `rate`) z tego miejsca. Bez chodzenia i bez gonienia.

### [P] Powierzchnie (10 pasów 2 × 6 m)
Pasy podłogi z metą `surface` (`player_stealth.gd`): **beton, żwir, blacha, szkło, kałuża, woda, deski, ziemia, piasek, trawa**, z tabliczką i liczbą hałasu z `stealth.json` SURFACES (np. „szkło 1,7”). Przejście w poprzek: słychać inny krok i pasek HAŁAS zmienia się jak w tabeli. Rzut kamieniem (Q) na każdy pas: inne uderzenie (`throwing_test.gd`).

### [I] Interakcje (16 × 14 m)
| Element | Co sprawdza |
|---|---|
| Regał z rzeczami lekkimi (medal, zegarek, przedłużacz) | `[E]` z 2,2 m, nie przez ścianę (`interact_test.gd`), hałas podnoszenia lekki (PICKUP_NOISE) |
| Rzeczy ciężkie na ziemi: kabel w ołowianym płaszczu 15 kg, drut trakcyjny 15 kg, silnik trakcyjny 26 kg | 15 kg wchodzi do torby, drugi już nie (20 kg), 26 kg odmowa od razu (`bag_test.gd`), głośniejsze podnoszenie |
| Ściana z kablami: 3 kable różnej grubości | Trzymanie `[E]`, czas zrywania, hałas (TEAR_NOISE 0,85), kabel znika i nie wraca po wczytaniu (`cable_test.gd`) |
| Drzwi: zwykłe, uchylone, przy ścianie | Otwieranie, wolne otwieranie w kucki (DOORS `slowSpeed`), podglądanie przez szparę (`peekHold`), ręka sięga do klamki |
| Drzwi „do piwnicy” | Drzwi miejsca (`place_door.gd`): wyjście z poligonu (`door_test.gd`) |
| Pojemniki (czeka): skrzynka, szafka, beczka | Otwierasz i wyjmujesz z niej łup. W Godocie jeszcze nie ma pojemników: strefa ma na nie miejsce, budujemy je osobnym zadaniem |
| Kamienie do rzucania (sterta) | Q: krótki i daleki rzut, ląduje do 15 m |
| Kolega do podsadzki (multiplayer) | Murek 2,3 m z tabliczką „podsadzka”: sam nie wejdziesz, z pleców kucającego kolegi tak (#568). Do testu we dwóch |

## Które testy mogą z niego korzystać
Dziś każdy test buduje swój mały świat w kodzie. Po zbudowaniu poligonu mogą **wczytać jedną strefę** (funkcja `build_zone("C")` z TR-1) zamiast budować swoją, a nowe przypadki graniczne dochodzą same.

| Test | Strefy | Co by zyskał |
|---|---|---|
| `movement_test.gd` | A, B, C, D, F, G, H | Pełna siatka murków 7 × 4 i wszystkie granice (krok, rampa, prześwit, szczelina, dół 1,76/1,84) zamiast 6 przeszkód |
| `ladder_test.gd` | E | Drabina na dach i z barierką |
| `railing_test.gd` | E, H | Barierka i szyna nie są łapane |
| `stealth_test.gd` | L, P | Prawdziwe lampy, cień filaru, okno, wszystkie powierzchnie naraz |
| `interact_test.gd` | I | Regał, ściana, drzwi |
| `bag_test.gd` | I | Lekkie, ciężkie, za ciężkie |
| `cable_test.gd` | I | Kable o różnych czasach |
| `throwing_test.gd` | P, I | Kamień na każdej powierzchni |
| `arms_wall_test.gd` | F | Ręce cofają się przy ścianie w wąskich szczelinach |
| `door_test.gd` | I | Drzwi miejsca: poligon ↔ piwnica |
| `net_loot_test.gd` | I | Wspólny łup na regale, podsadzka przy murku 2,3 m |
| nowy `test_range_test.gd` | wszystkie | Poligon się wczytuje, każda strefa ma tabliczkę, gracz z każdej strefy może wyjść, nic nie wisi w powietrzu |

## Podział na zadania (do zbudowania później)
Każde zadanie to jedno zgłoszenie (issue) i jeden PR, etykieta **🔦 raider**. Kolejność: TR-1 sam, potem TR-2…TR-5 równolegle (różne pliki: każda strefa w swoim pliku), TR-6 i TR-7 na końcu.

| # | Zadanie | Co gracz zobaczy | Pliki | Ile pracy |
|---|---|---|---|---|
| **TR-1** | Szkielet poligonu | F9 (debug) przenosi na pusty plac 64 × 44 m z murem, bramą, drzwiami do piwnicy i tabliczkami stref. Wymiary przeszkód liczone z `player.json`, nie wpisane ręcznie. | `places.gd` (**wspólny**, 1 linia + F9), nowe `scenes/places/test_range.tscn`, `scripts/test_range/test_range.gd`, `data/test_range.json`, `test/test_range_test.gd` | średnie |
| **TR-2** | Strefy A, B, C | Stopnie, rampy, siatka 28 murków z podpisami | `scripts/test_range/zone_steps.gd`, `zone_walls.gd` | średnie |
| **TR-3** | Strefy D, E, F | Skrzynie, wentylacja, drabiny, wąskie i niskie przejścia | `zone_crates.gd`, `zone_tight.gd` | średnie |
| **TR-4** | Strefy G, H | Przepaście, doły z drabinami, tor, pas do ślizgu | `zone_gaps.gd`, `zone_rails.gd` | średnie |
| **TR-5** | Strefy L, P | Hala światła z 5 polami, pasy powierzchni, tablica WIDOCZNOŚĆ / HAŁAS | `zone_light.gd`, `zone_surfaces.gd` (worker `zlomiarz-stealth`) | średnie |
| **TR-6** | Strefa I + manekin | Regał, ciężkie rzeczy, kable, drzwi, kamienie, murek do podsadzki; nieruchomy strażnik w bramie hali | `zone_interact.gd`, `zone_dummy.gd` | średnie |
| **TR-7** | Testy na poligonie | `movement_test.gd` i `stealth_test.gd` dostają przypadki graniczne ze stref C, F, G, L | `test/movement_test.gd`, `test/stealth_test.gd` | małe–średnie |

Później, gdy powstaną: czołganie (strefa F „pod wagonem”), kontuzje (G, „lądowanie”), pojemniki (I), ciężka torba skracająca chwyt (C, drugi rząd z 0,15 m mniej).

**Każdy PR poligonu** ma sekcję 🎨 Moodboard i dopisuje do `MOODBOARD.md` §3 linijkę o poligonie i jego tabliczkach (TR-1).
