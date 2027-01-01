# Plan: gameplay w Godocie (po mapach)

Napisane 2026-12-12. Ciąg dalszy `GODOT_MIGRATION_PLAN.md`: tamten plan przeniósł **wygląd** (piwnica, podwórko, winda, budynek testowy, zajezdnia, mapa na ścianie, podróż, zapis). Ten plan przenosi **grę**: to, co gracz robi.

## Gdzie jesteśmy (aktualizacja 2026-12-21)
**Etapy A, B i B2 są zrobione** (#403–#407, #416, #429–#435): pełna pętla działa, płynie czas, zajezdnia jest tylko nocą, jest łóżko, radio z wiadomościami, które ruszają ceny, telefon (skup, lombard, szemrany garaż), rower → Łada → UAZ, Ciepło i nalot milicji.

**Z dalszych etapów jest już:** hałas i widoczność z okiem, rzucanie kamieniami, rozbieranie kabla, wyjazdy z opisem (X), ekran klawiszy, multiplayer M1–M3 (`GODOT_MULTIPLAYER.md`). Strażnicy (patrol, mózg, zakucie) i pies na smyczy chodzą tylko po „Depo 6 (test)”, nowej zajezdni w budowie.

**Czego jeszcze nie ma:** innych miejsc rajdu, elektroniki, chemii, kupowania ulepszeń stanowisk, zleceń i reputacji, generatora i prądu, kiełbasy (#324), muzyki. Testów jest 75 w `godot/test/`. Pełnego grania z zapisanymi wrażeniami jeszcze nie było (szablon: nowe zgłoszenie „Test gry (playtest)”).

Dane są już w JSON, więc **żadnej liczby nie przepisujemy ręcznie**: każdy krok czyta istniejący plik z `godot/data/`.

## Zasada: najpierw jedna pełna pętla, potem szerokość
Od #836 domem są działki, nie piwnica (piwnica zostaje w plikach na później).

Nie przenosimy folderami (najpierw cały rajd, potem cała piwnica). Najpierw budujemy **najcieńszą grywalną pętlę**:

> piwnica → mapa → zajezdnia → zbierasz kable do torby → wracasz do pojazdu → piwnica → opalasz kabel → skup → pieniądze → wpłata na windę

Po etapie B da się w to **zagrać od początku do końca**. Każdy następny etap dodaje głębię do pętli, która już działa. Tak testujecie graniem od pierwszego tygodnia, a nie po dwóch miesiącach.

## Nie przepisujemy 1:1 (największa oszczędność)
Godot ma gotowe rzeczy, które w JS pisaliśmy sami. Tych plików **nie tłumaczymy**, tylko zastępujemy:
| JS (linie) | W Godocie |
|---|---|
| `navGraph`, `obstacleGrid`, `navObstacles`, `pathQueue`, `officeNav*`, `hutNav`, `shedNav` (~700) | `NavigationRegion3D` + `NavigationAgent3D` (siatka chodzenia liczona z mapy) |
| `playerBody`, `playerControls`, kolizje ręczne | już zrobione (`CharacterBody3D`) |
| linie wzroku strażników (raycasty ręczne) | `PhysicsRayQueryParameters3D` |
| `mergeStatic`, `shadowCasters`, `depotShadows`, `shadowBudget`, `perf` | niepotrzebne |
| wszystkie pliki budujące geometrię (`depot*.js`, `depot2/*`) | już wypalone do `.glb` |
| `ui/menuKit`, `uiLock` | węzły `Control` |

Z 27 tys. linii rajdu do przeniesienia zostaje realnie **~5–6 tys.** logiki.

## Etapy

### A. Fundament interakcji (~150–250 tys. tokenów, 2 PR-y) ✅
1. **Celowanie i podpowiedź.** Promień z kamery, węzeł `Interactable` (nazwa, czas trzymania E, co się dzieje). Kółko postępu przy trzymaniu. Drzwi przechodzą na ten sam system. *(port: `interact.js`, `inspect.js`)*
2. **Ekwipunek i torba.** Przedmioty z `items.json`, waga i limit z `inventory.json`, okno torby pod Tab, ikonki. Zapis w `GameState.inventory`. *(port: `raid/inventory.js`, `bag.js`, `inventoryIcons.js`)*

Test: w budynku testowym leżą 3 przedmioty, podnosisz je, widać je w torbie, torba się zapełnia, po wyjściu i wejściu do gry dalej tam są.

### B. Pierwsza pełna pętla (~350–500 tys., 4 PR-y) ✅
3. **Łup w zajezdni.** Punkty łupu i kable z `depot2Loot.json` / `cableSpots.json` rozstawione na mapie zajezdni, cięcie kabla trzymaniem E (czas z danych). *(port: `pickup.js`, `cableRuns.js`, `cableSpots.js`, `depot2/loot.js`)*
4. **Rajd: zegar i ewakuacja.** Pojazd przy wjeździe, licznik czasu rajdu, wyjście do pojazdu zabiera torbę do domu; koniec czasu = tracisz część łupu (liczby z `extraction.json`, `raid.json`). *(port: `raidTimer.js`, `extraction.js`, `exits.js`, `car.js`)*
5. **Piwnica: jedno stanowisko.** Piec: opalanie kabla → metal w kg (`metals.json`, `scrap.json`). Schowek w piwnicy (torba → półka). *(port: `stoveStation.js`, `processing.js`, `stash.js`)*
6. **Skup i winda.** Skup z cenami dnia (`market.json`, `prices.js`), sprzedaż metali, pieniądze; panel windy z wpłatą (`elevator.json`). Skup na razie jako ekran z mapy (jak w JS). *(port: `market/scrapyard.js`, `selling.js`, `prices.js`, `cellar/elevatorPanel.js`)*

**Tu zatrzymujemy się na playtest całej trójki.** Jeśli pętla nie bawi bez strażników, to jest najtańszy moment, żeby to zauważyć.

### B2. Pętla dnia jak w JS (~400–550 tys., 7 PR-ów) ✅
Pętla z JS (`GAME_DESIGN.md` §2): **rano/wieczór w piwnicy sprawdzasz radio i ceny → w nocy jedziesz na rajd → wracasz przed świtem → przerabiasz → sprzedajesz albo czekasz na lepszą cenę → śpisz → nowy dzień, nowe ceny.** Kroki w kolejności:

13. (#429) **Zegar świata** *(🔦+🔥+💰, plik wspólny `save_state.gd`, idzie pierwszy, sam)*. `state.day` / `state.minutes` płyną w grze (`time.json`: start 18:00, 0,75 min na sekundę), stoją w menu. Mały zegar i data na ekranie. Podróż przesuwa czas o drogę z `travel_places.json` podzieloną przez prędkość pojazdu, którym jedziesz (`vehicles.json` `speedKmh`, #1210), rajd o swój czas. Północ = nowy dzień → `market_logic.advance_day()` (nowe ceny). *(port: `src/world/clock.js`, `calendar.js`, `src/ui/clockHud.js`)*
   Test: graj 2 minuty, zegar idzie; podróż do zajezdni dodaje 104 min rowerem, 34 min Ładą; po północy ceny w skupie są inne.
14. (#430) **Łóżko i sen** *(🔥)*. Materac w piwnicy, [E], wybór ile spać, wygaszenie, „Obudziłeś się o 7:10”. Długi sen = mniej Ciepła. *(port: `src/cellar/bed.js`)*
15. (#431) **Zajezdnia tylko nocą** *(🔦)*. Mapa nie puszcza do zajezdni między 4:00 a 21:00 (`raid.json` → `nightOnly`). W rajdzie brzegi ekranu ciemnieją/jaśnieją ze świtem, rajd kończy się 20 min przed wschodem jak koniec czasu. *(port: `src/cellar/mapAccess.js` bramka nocna, `src/raid/raidTimer.js` linie ~40–60)*
16. (#432) **Radio** *(💰)*. Odbiornik w piwnicy, [E], szum i komunikat z dzisiejszymi wiadomościami; wiadomości ruszają ceny na kilka dni (`news.json`). Tu wraca pominięty w B6 `eventMultiplier`. *(port: `src/market/radio.js`, `events.js`, `flavour.js`)*
17. (#433) **Telefon zamiast pinezki „Skup”** *(💰)*. Telefon na ścianie: skup, lombard, szemrany garaż (jak w JS). Pinezka skupu znika z mapy. *(port: `src/cellar/phone.js`, `src/market/lombard.js`, `buyers.js`)*
18. (#434) **Pojazdy i dostęp do miejsc** *(🔦+💰)*. Rower → Łada → UAZ (`vehicles.json`): pojazd decyduje, ile kg zabierzesz z rajdu i które pinezki na mapie są otwarte. Kupno w garażu przez telefon. *(port: `src/cellar/garage.js`, `garagePanel.js`, `mapAccess.js`)*
    - (#1178) **Jazda na rowerze** *(🔦)*, krok 1 pomysłu „dom na działkach → droga → mgła”. Na działkach [E] na składaku przy bramie = wsiadasz: W pedałuje, S hamuje (z miejsca: cofa nogami), A / D skręt, Shift mocniej (zużywa oddech jak bieg), mysz obraca tylko głowę; [E] przy małej prędkości = stajesz obok, rower zostaje tam, gdzie stanął. Bez silnika fizyki: jedzie ciało gracza, jak przy wózku (`godot/scripts/ride_bike.gd`, liczby `godot/data/bike.json`, test `godot/test/bike_ride_test.gd`, zdjęcia `docs/img/bike_ride_*.png` z `godot/tools/bike_ride_shot.gd`). Jeszcze nie ma: dźwięku i hałasu, widoku u kolegi w sieci, bagażu, drogi za bramą, mgły, upadków; miejsce roweru nie jest zapisywane.
    - (#1179) **Wózek za rowerem** *(🔦)*. Naprawiony wózek na działkach jest od teraz prawdziwym wózkiem (da się go pchać po ogrodzie; ma własny ładunek i miejsce w zapisie, osobno od wózka na rajdzie). Pchając go, [E] na stojącym rowerze = „Podczep wózek”: wózek staje za rowerem rączką na haku. W siodle wózek jedzie jak przyczepa: ścina zakręty, nie przechodzi przez ściany (gdy nie może pojechać dalej, rower staje), przy cofaniu dyszel składa się najwyżej do 70°. Pusty wózek zostawia 85 % prędkości i przyspieszenia, pełny 55 %. [E] na rączce = „Odczep wózek”, trzymasz go jak zwykle. Kod `godot/scripts/bike_tow.gd`, liczby `godot/data/bike.json` → `TOW`, test `godot/test/bike_cart_test.gd`, zdjęcie `docs/img/bike_cart_turn.png`. Jeszcze nie ma: widocznego haka, widoku u kolegi w sieci, zapisu „podczepiony”.
    - (#1183) **Rower a przeszkody** *(🔦)*. Ściana na wprost zatrzymuje rower; trafiona pod ostrym kątem (do ok. 40°) odbija go tak, że jedzie dalej wzdłuż niej i traci prędkość; rower nigdy nie jedzie bokiem. Rzeczy do 13 cm (cegła, sztacheta, niski krawężnik) przejeżdża, tracąc raz 20 % prędkości, a widok podnosi się płynnie; wyższe zatrzymują przednie koło. Przechył wraca do pionu najwyżej 120°/s. Rower przy bramie stoi teraz na podwórku przodem w górę głównej ścieżki. Kod `godot/scripts/bike_ground.gd`, liczby w `godot/data/bike.json`, testy 8–14 w `godot/test/bike_ride_test.gd`; narzędzie do przejazdów próbnych `godot/tools/bike_debug_ride.gd` (`targets`, `trace`, `free`, `gate`, `movie`).
    - (#1185) **Jazda z wózkiem, poprawki** *(🔦)*. Wózek na haku jest rysowany płynnie między tikami fizyki, jak rower (powyżej 60 Hz już nie drga). Przejeżdża to, co rower (do 13 cm), i taka rzecz kosztuje parę 20 % prędkości raz. Gdy róg wózka o coś zahaczy, wózek odchyla się na haku do 8° i przeciera się obok (każdy taki tik to 8 % prędkości); dopiero gdy się nie da, rower staje, a wtedy cofanie zawsze jest wolne. Cofając z prostą kierownicą dyszel sam się prostuje (20°/s). Z wózkiem rower przechyla się najwyżej ok. 8° i skręca szerzej. W siodle klawisz kucania = spojrzenie przez ramię (165°) na wózek. Rower sam: jeździ po pochyłościach do 20° (30° to już ściana) i nie zostaje oparty na skośnej krawędzi. Kod `godot/scripts/bike_tow.gd`, `bike_tow_view.gd`, `bike_pitch.gd`, `bike_look_back.gd`; testy `bike_cart_test.gd`, `bike_cart_blend_test.gd` (144 klatki), `bike_ride_test.gd` 15–17; przejazdy próbne z wózkiem `godot/tools/bike_debug_cart.gd`.
19. (#435) **Ciepło i nalot milicji** *(🔥)*. Dym z pieca podnosi Ciepło, co dzień opada; za wysokie = milicja wchodzi i zabiera część szafy. Zamyka ryzyko „w domu”, bez niego palenie nic nie kosztuje. *(port: `src/cellar/heat.js`, `police.js`, `policeRaid.js`; dane `police.json`)*

Kolejność: **13 sam** (wszyscy na nim stoją), potem **14, 15, 16 równolegle** (różne pliki, różne osoby), potem **17 → 18** (18 używa telefonu), **19** w dowolnym momencie po 13.

**Playtest całej trójki po B2:** czy decyzja „sprzedać dziś czy czekać” i „palić czy nie, bo Ciepło” ma sens. Zlecenia i reputacja (`orders.js`) oraz sklep ulepszeń (`upgradeShop.js`) zostają w D/E, bo pętla działa bez nich.

Etap C (strażnicy) dotyka tylko plików rajdu, więc 🔦 może go zacząć **równolegle z B2**, po kroku 15.

### C. Zagrożenie: strażnicy (~600–900 tys., 5–6 PR-ów, worker `zlomiarz-stealth`)
7. **Hałas i widoczność gracza** + paski HAŁAS / WIDOCZNOŚĆ i oko (`stealth.json`, `acoustics.json`, `EYE_HUD.md`). *(port: `detection.js`, `eyeDraw.js`, `hiding.js`)*
8. **Model strażnika** wg `NPC_MODEL_PIPELINE.md` (port 1:1 kształtów i animacji, jak ustalone).
9. **Patrol** po siatce nawigacji zajezdni (`depot2Guards.json`). *(port: `patrolAI.js`)*
10. **Mózg strażnika:** zauważa → sprawdza → goni → szuka (`guards.json`, `aiLevels.json`). Rozbite na 2 PR-y, bo `guardAI.js` ma 1600 linii. *(port: `guardAI.js`, `guardSearch.js`, `guardTactics.js`)*
11. **Złapanie:** zakucie i co tracisz (`cuffing.json`). *(port: `cuffScene.js`)*
12. **Pies** (`dogModel.js`, `yardDog.js`, `dogKennel.js`).

### D. Piwnica w pełni (~400–600 tys., ~6 PR-ów)
Rozbieranie kabla (minigra), elektronika, chemia, warsztat/crafting, ulepszenia stanowisk, generator i prąd, ciepło + nalot policji. Każde stanowisko = osobny PR, kolejność jak w `GODOT_MIGRATION_PLAN.md` faza 2. *(źródło: `src/cellar/`, `src/minigames/`)*

### E. Handel i świat (~300–450 tys., ~5 PR-ów)
Zlecenia i kupcy, lombard, radio z wiadomościami, ruch cen między dniami, zegar/pogoda/kalendarz, menu tytułowe/pauza/ustawienia, garaż i pojazdy. *(źródło: `src/market/`, `src/world/`, `src/ui/`)*

### F. Dźwięk i szlif (~150–250 tys.)
Echo i wygłuszanie (`ACOUSTICS.md`) przez magistrale audio Godota, muzyka, dźwięki rajdu.

### Później (osobne decyzje)
- Inne miejsca rajdu (kołchoz, blok, centrala, baza): każde = wypalenie mapy (gotowe narzędzie) + rozstawienie łupu/strażników, czyli tanio po etapie C.
- Multiplayer (`src/net/`): ~300–500 tys., na końcu.
- Wyłączenie wersji JS.

## Szacunek
| Etap | Tokeny | Grywalne po nim |
|---|---|---|
| A. Interakcja + torba ✅ | 150–250 tys. | zbieranie rzeczy |
| B. Pierwsza pętla ✅ | 350–500 tys. | **cała gra w wersji „bez wrogów”** |
| B2. Pętla dnia | 400–550 tys. | dzień, noc, sen, ceny co dzień, pojazdy, milicja |
| C. Strażnicy | 600–900 tys. | prawdziwy rajd w zajezdni |
| D. Piwnica | 400–600 tys. | pełna obróbka |
| E. Handel i świat | 300–450 tys. | pełna ekonomia |
| F. Dźwięk | 150–250 tys. | klimat |
| **Razem** | **~2,4–3,5 mln** | |

## Jak pracujemy (żeby było tanio)
- **Jeden krok = jeden issue = jeden PR = jedna sesja.** Etap A i B to 6 issues, każdy z label obszaru.
- Brief wskazuje plik JS + plik JSON + scenę Godota; worker czyta tylko je.
- Każdy krok dodaje test do `godot/test/` (jak `door_test.gd`, `map_test.gd`): skrypt bez okna sprawdza, że np. podniesienie kabla zwiększa wagę torby. Worker czyta „OK/BŁĄD”, nie zrzuty ekranu.
- Równolegle tylko kroki w różnych plikach: np. **5 (piec) i 3 (łup w zajezdni)** mogą iść naraz, po zrobieniu 2 (torba).
- **Wersja JS: zamrożona na nowe funkcje** na czas etapów A–C, tylko poprawki błędów. Inaczej gonimy ruchomy cel.

## Decyzje (2026-12-12)
1. **Nowe funkcje w JS zamrożone** do końca etapu C (np. #323, #324, #360, #376 czekają na wersję Godot). W JS tylko poprawki błędów.
2. **Pierwsza mapa rajdu = zajezdnia** (już jest w Godocie). Budynek testowy zostaje do testów interakcji.
3. **Playtest całej trójki po etapie B** (pętla bez strażników), zanim zaczniemy etap C.
4. **Depo 6 przed strażnikami (2026-12-12).** Najpierw kończymy depo 6 w Godocie, potem etap C, żeby strażnicy od razu chodzili i uczyli się po docelowej mapie (patrole, siatka nawigacji, piętra).
5. **Generator depo 6 piszemy w Godocie (2026-12-12).** Skrypt Godota czyta `godot/data/depot6/*.json` i buduje mapę (ściany z otworami, dachy, grunt, płoty, potem tory, piętra, wnętrza). Zmiana mapy = zmiana liczby w JSON-ie, widać ją od razu w grze. Generator z JS (PR #377) **nie jest mergowany**, służy tylko jako wzór. Powód: etapy 4–6 to większość kodu mapy i nie chcemy go pisać w wersji JS, którą kiedyś wyłączymy; piętra, schody i kolizje i tak muszą powstać w Godocie. Do zrobienia przy etapie 3: części starej zajezdni (teren, dworzec, tory, cmentarzysko) wypalić osobno albo zbudować w generatorze; pomiar płynności jako skrypt Godota.
6. **(propozycja)** Przed strażnikami etap **B2**: pętla dnia jak w JS (zegar, sen, noc w zajezdni, radio, telefon, pojazdy, milicja). Kroki 13–19 = issues #429–#435.
