# godot/data

Te pliki JSON są **wygenerowane** ze `src/data/` przez stronę `tools/export_data.html`. Nie edytuj ich ręcznie.

Po zmianie czegokolwiek w `src/data/`: uruchom grę lokalnie (`python -m http.server 8123`), otwórz `/tools/export_data.html`, zapisz wynik (`window.exportResult`) ponownie do tego folderu. Nowy plik w `src/data/` trzeba dopisać do listy `FILES` na stronie.

Jeden plik `.js` = jeden `.json` (o tej samej nazwie), `src/data/depot6/` trafia do `godot/data/depot6/`. Klucze to nazwane eksporty modułu. Obiekty Three.js (kolor, wektor) są zamienione na tablice liczb, a `Infinity`/`NaN` na `null` (strona ostrzega, jeśli takie wystąpią; teraz nie ma żadnych).

**Wyjątek: `wear_materials.json` jest pisany ręcznie** (brudne, powtarzalne tekstury wspólnych materiałów miejsc; czyta je `tools/bake_wear_materials.gd`, który zapisuje `materials/tex/*.png` i przepisuje `materials/*.tres`, oraz `tools/place_post_import.gd`).

**Wyjątek: `sfx.json` jest pisany ręcznie** (lista plików `.wav` dla `scripts/sfx.gd`, jitter wysokości, głośność skrzypienia drzwi z `src/raid/doors.js`). Głośności reszty dźwięków idą z wygenerowanych plików (`raidSounds.json`, `cellarSounds.json`, `buyers.json`, `orders.json`).

**Wyjątek: `guard_model.json` jest pisany ręcznie** (światło latarki strażnika kolejowego i tempo jego animacji, #534; czyta je `scripts/npc/railway_guard.gd`). Wygląd i proporcje strażników są w `scripts/npc/guard_variants.gd`.

**Wyjątek: `depot6/shells.json` jest pisany ręcznie** (wysokości ścian, dachy, drzwi, strefy i komórki hal Depo 6, etap 3, #376; odpowiednik JS `shells.js` żyje tylko w niezmergowanym PR #377). Kolory to nazwy stałych z `scripts/palette.gd`.

**Wyjątek: `depot6/guards.json` jest pisany ręcznie** (strażnicy patrolujący Depo 6, #538: trasy w metrach planu, prędkości, `enabled` / `count` wyłączają lub zmniejszają liczbę strażników; czyta go `scripts/depot6/depot6_guards.gd`).

**Wyjątek: `stealth.json` ma ręczne dodatki dla Godota (#526)**: `SURFACES.grass`, sekcje `LAMP` i `SENSE`, klucze `calm*`, `torchBeam`, `offPlaces` w `EYE_HUD`. Ponowny eksport z `src/data/stealth.js` je skasuje, więc po eksporcie trzeba je przywrócić (są w historii gita).

**Wyjątek: `overlap_audit.json` jest pisany ręcznie** (progi i wykluczenia narzędzia `tools/overlap_audit.gd`, które wypisuje przenikające się bryły, #653; każda reguła ma pole `_why`).

**Wyjątek: `stove_fire.json` jest pisany ręcznie** (co widać na piecu podczas palenia kabli, #682: światło, płomienie i żar na beczce na kolejnych etapach, migotanie, stygnięcie; czyta go `scripts/stove_fire.gd`).

**Wyjątek: `heat_signs.json` jest pisany ręcznie** (co widać w piwnicy na kolejnych poziomach Heat i protokół po nalocie, #683: jak często ktoś staje przy okienku, latarka, niebieskie światło, kartki, rzut i kamera protokołu; czytają go `scripts/heat_signs.gd` i `scripts/raid_protocol.gd`. Progi Heat są w kodzie `heat_logic.gd`, nie tutaj).

**Wyjątek: `night.json` jest pisany ręcznie** (czytelność nocy, #1083: wyłącznik `readability` i liczby próbki: światło obok stożka latarki, latarka pod autem, chłód plam księżyca; czyta go `scripts/night.gd`). Nie zmienia niczego, co widzą strażnicy.

**Wyjątek: `health.json` jest pisany ręcznie** (zdrowie, #762: HP nóg i rąk, progi stanów, obrażenia od upadku, spowolnienie i ślizg, napisy; czyta go `scripts/player_health.gd`).

## Funkcje pominięte (trzeba je napisać jako kod w Godocie)

| Plik | Funkcje |
|---|---|
| guards.js | rollDogName, rollGuardName |
| inventory.js | sizeOf |
| railWorker.js | rollWorkerLook, rollWorkerName |
| scrap.js | extractSeconds, rawScrapValue |
| stealth.js | pickupNoiseLevel |
| depot6/geometry.js | line, walk |
| depot6/tracks.js | gt |

Pozostałe pliki zawierają same dane.

`godot_tuning.json` i `place_setup.json` są **pisane ręcznie** (nie z `src/data/`): przeliczniki świateł three.js → Godot oraz dodatki do miejsc (drzwi, dźwięki, pył, szczegóły nieba), oba czyta `godot/tools/bake_place.gd`.

**Wyjątek: `dog.json` jest pisany ręcznie** (pies strażnika kolejowego, #542: węch i słuch, smycz, szczekanie, zasięg `reachUp`; liczby startowe z `DOG_TUNING` w `src/data/guards.js`; czyta go `scripts/npc/dog_brain.gd`, `dog_model.gd`, `depot6/depot6_guards.gd`). Szansa na psa przy strażniku (`chance`) to ta sama liczba co `dogChance` w `guards.json`; w `depot6/guards.json` można ją nadpisać kluczem `dogChance`.
