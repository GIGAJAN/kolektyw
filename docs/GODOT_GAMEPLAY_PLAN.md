# Plan: gameplay w Godocie (po mapach)

Napisane 2026-12-12. Ciąg dalszy `GODOT_MIGRATION_PLAN.md`: tamten plan przeniósł **wygląd** (piwnica, podwórko, winda, budynek testowy, zajezdnia, mapa na ścianie, podróż, zapis). Ten plan przenosi **grę**: to, co gracz robi.

## Gdzie jesteśmy
| Jest w Godocie | Brakuje (jest tylko w JS) |
|---|---|
| gracz FPP, kucanie, skok, latarka (`player.gd`) | celowanie w rzeczy i podpowiedź „[E] …” |
| drzwi, przejścia między miejscami, wygaszenie (`places.gd`, `place_door.gd`) | łupy, kable do cięcia, torba z wagą |
| mapa na ścianie + podróż z czasem (`location_map.gd`, `travel.gd`) | czas rajdu, ewakuacja do pojazdu, utrata łupu |
| zapis `user://save.json` (`save_state.gd`), wszystkie liczby w `godot/data/*.json` | strażnicy, pies, hałas/widoczność, zakucie |
| zajezdnia, piwnica, podwórko, budynek testowy jako sceny | stanowiska w piwnicy, skup, ceny, zlecenia, winda |

Dane są już w JSON, więc **żadnej liczby nie przepisujemy ręcznie**: każdy krok czyta istniejący plik z `godot/data/`.

## Zasada: najpierw jedna pełna pętla, potem szerokość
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

### A. Fundament interakcji (~150–250 tys. tokenów, 2 PR-y)
1. **Celowanie i podpowiedź.** Promień z kamery, węzeł `Interactable` (nazwa, czas trzymania E, co się dzieje). Kółko postępu przy trzymaniu. Drzwi przechodzą na ten sam system. *(port: `interact.js`, `inspect.js`)*
2. **Ekwipunek i torba.** Przedmioty z `items.json`, waga i limit z `inventory.json`, okno torby pod Tab, ikonki. Zapis w `GameState.inventory`. *(port: `raid/inventory.js`, `bag.js`, `inventoryIcons.js`)*

Test: w budynku testowym leżą 3 przedmioty, podnosisz je, widać je w torbie, torba się zapełnia, po wyjściu i wejściu do gry dalej tam są.

### B. Pierwsza pełna pętla (~350–500 tys., 4 PR-y)
3. **Łup w zajezdni.** Punkty łupu i kable z `depot2Loot.json` / `cableSpots.json` rozstawione na mapie zajezdni, cięcie kabla trzymaniem E (czas z danych). *(port: `pickup.js`, `cableRuns.js`, `cableSpots.js`, `depot2/loot.js`)*
4. **Rajd: zegar i ewakuacja.** Pojazd przy wjeździe, licznik czasu rajdu, wyjście do pojazdu zabiera torbę do domu; koniec czasu = tracisz część łupu (liczby z `extraction.json`, `raid.json`). *(port: `raidTimer.js`, `extraction.js`, `exits.js`, `car.js`)*
5. **Piwnica: jedno stanowisko.** Piec: opalanie kabla → metal w kg (`metals.json`, `scrap.json`). Schowek w piwnicy (torba → półka). *(port: `stoveStation.js`, `processing.js`, `stash.js`)*
6. **Skup i winda.** Skup z cenami dnia (`market.json`, `prices.js`), sprzedaż metali, pieniądze; panel windy z wpłatą (`elevator.json`). Skup na razie jako ekran z mapy (jak w JS). *(port: `market/scrapyard.js`, `selling.js`, `prices.js`, `cellar/elevatorPanel.js`)*

**Tu zatrzymujemy się na playtest całej trójki.** Jeśli pętla nie bawi bez strażników, to jest najtańszy moment, żeby to zauważyć.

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
| A. Interakcja + torba | 150–250 tys. | zbieranie rzeczy |
| B. Pierwsza pętla | 350–500 tys. | **cała gra w wersji „bez wrogów”** |
| C. Strażnicy | 600–900 tys. | prawdziwy rajd w zajezdni |
| D. Piwnica | 400–600 tys. | pełna obróbka |
| E. Handel i świat | 300–450 tys. | pełna ekonomia |
| F. Dźwięk | 150–250 tys. | klimat |
| **Razem** | **~2–3 mln** | |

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
