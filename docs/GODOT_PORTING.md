# Przenoszenie na Godot: ściąga

Plan: `docs/GODOT_MIGRATION_PLAN.md`. Kod JS w `src/` to archiwum do referencji (#420): czytamy go przy przenoszeniu, nie rozwijamy. Aktywny projekt to tylko Godot. Projekt Godot 4.8 leży w `godot/`.

## Three.js → Godot

| Three.js (JS) | Godot |
|---|---|
| `Mesh` | `MeshInstance3D` |
| `BoxGeometry` / `CylinderGeometry` | `BoxMesh` / `CylinderMesh` |
| `MeshStandardMaterial` (płaski kolor) | `StandardMaterial3D` z `godot/materials/*.tres` |
| `PointLight` | `OmniLight3D` (ognisko: bez cienia) |
| `SpotLight` (latarka) | `SpotLight3D` |
| nasze ręczne collidery | `StaticBody3D` + `CollisionShape3D` |
| gracz + `colliders` | `CharacterBody3D` |
| `scene.fog = Fog(...)` | `WorldEnvironment` → mgła (kolor z `Palette`) |
| `src/data/*.js` | `godot/data/*.json` (skrypt lokalny, nie AI) |
| `src/state.js` | `user://save.json` |
| `src/views.js` | przełączanie scen z wygaszeniem |

Postacie niezależne (strażnicy, kolejarz, pies) przenosimy 1:1 z kodu, nie podmieniamy na gotowe paczki: `docs/NPC_MODEL_PIPELINE.md`.

## Foldery w `godot/`
- `scenes/` sceny `.tscn` (tekst, widać w PR)
- `scripts/` GDScript `.gd`
- `materials/` materiały `.tres`
- `data/` liczby do balansu (JSON)
- `test/` testy; `test/smoke.gd` to test headless
- `*.gd.uid`, `*.gdshader.uid`: stały numer pliku, który Godot 4.4+ tworzy obok skryptu/shadera. **Zawsze commitujcie go razem z nowym skryptem** (Godot zaleca); po przeniesieniu pliku przenieście i jego `.uid`.

## Kolory
**Tylko z `Palette` (`godot/scripts/palette.gd`) i `godot/materials/`.** Nigdy surowy `Color(...)` w scenie czy skrypcie. Nowy kolor: najpierw tabela w `docs/MOODBOARD.md` (sekcja 2), potem `palette.gd` i materiał. Czego unikamy: `docs/MOODBOARD.md` sekcja 9 (żadnych jaskrawych kolorów poza ogniem i latarką).

## Smoke test lokalnie
```
godot --headless --path godot --import
godot --headless --path godot -s res://test/smoke.gd
```
Ma wypisać `SMOKE OK`. Przy błędzie: `SMOKE FAIL: <powód>`.

Wszystkie testy naraz, tak jak na GitHubie (#737): `python godot/test/run_tests.py` (po 4 naraz, każdy z własnym pustym folderem zapisu; bez okien, z niskim priorytetem). Jeden test: `python godot/test/run_tests.py stove`. Lista testów i warunek zaliczenia każdego: `godot/test/ci_tests.txt`; nowy test to nowa linijka w tej liście, nie nowy krok w `.github/workflows/godot.yml`.

## Nagranie testowe mechanik (#1074)
`python godot/tools/mechanics_reel.py <folder na filmy>` nagrywa `ruch_przed_po.mp4` (ten sam tor: ruch classic i thief) i `mechaniki.mp4` (przegląd gry). Gra idzie przez `quiet.py` (żadnych okien), z pustym folderem zapisu na każde ujęcie (twój zapis jest bezpieczny), potrzebny `ffmpeg`. Tylko jedno ujęcie: `python godot/tools/mechanics_reel.py <folder> mechaniki --only stove,phone`. Ujęcia: `godot/tools/mechanics_reel.json`, ich scenariusze: `reel_course.gd` i `reel_shots.gd`. Na Linuksie bez ekranu uruchom pod `xvfb-run` z programowym Vulkanem.

Profil ruchu do porównania w grze: `moveProfile` w `godot/data/player.json` (domyślnie `thief`, stary ruch to `classic`) albo start `zlomiarz.exe -- move=classic`.

## Jak przetestować PR
1. GitHub → PR → zakładka **Checks** → workflow **godot** (zielony).
2. Na dole strony przebiegu: **Artifacts → zlomiarz-windows** (ZIP).
3. Rozpakuj i uruchom `zlomiarz.exe`.

Workflow `.github/workflows/godot.yml` odpala się tylko, gdy zmienia się `godot/**`.

## Gracz i sterowanie (`scripts/player.gd`, `scenes/player.tscn`)
Liczby z `data/player.json` i `data/flashlight.json` przez `scripts/game_data.gd` (`GameData.load_data("player")`). Pliki `*.json` i `*.bin` są w filtrze eksportu (`export_presets.cfg`), inaczej .exe ich nie ma, choć testy w projekcie są zielone; pilnuje tego `test/export_data_test.gd`.
WASD chodzenie, Shift bieg (stamina), Ctrl trzymany lub C przełącznik: kucanie, Spacja skok, mysz rozgląda się, **F latarka**, Esc puszcza myszkę, klik łapie ją z powrotem. **Ruch (#446)**: stopnie i krawężniki do 0,4 m (`player_stairs.gd`, kamera łagodnie podjeżdża), **Spacja przy krawędzi** 0,4 do 1,8 m wciąga na górę (`player_ledge.gd`; ciało z metadanymi `no_climb` nigdy nie jest chwytane), **Alt + A/D/W** pochylanie głowy (`player_lean.gd`, głowa nie wchodzi w ścianę; `head_world_position()` dla strażników), **C lub Ctrl podczas biegu** ślizg (`player_slide.gd`), czas kojota i bufor skoku (0,12 s). Liczby w `data/player.json`; kod zaadaptowany z dwóch paczek MIT: `godot/THIRD_PARTY.md`. Test: `test/movement_test.gd` (`MOVEMENT OK`). Jeszcze nie ma: leżenie, drabiny, okna (przeskok), waga plecaka.
**Czucie sterowania (#824)**: chód 4,0, bieg 6,5, kucanie 2,9, ślizg od 8,0 m/s (`data/player.json`); mysz `mouseRadPerCount` 0,0011 rad na punkt razy „Czułość myszy” (100 punktów = 6,3°); skok w sprincie trzyma prędkość; pole widzenia 59° w pionie = 90° w poziomie na 16:9 (kamera i `settings.json` trzymają pion, szafka pokazuje poziom); `version` w `settings.json` zeruje raz stare `mouse` i `fov`. Test: `test/controls_feel_test.gd` (`CONTROLS FEEL OK`).
Ręce: darmowy (CC0) model "PSX First Person Arms" (Drillimpact, `props/fp_arms/`, kredyty w CREDITS.txt) z NASZĄ teksturą (`tools/make_arms_texture.gd`), kod w `scripts/fp_arms.gd`: prawa pięść trzyma latarkę, lewa dłoń pcha drzwi (E, animacja z paczki). F wsuwa/wysuwa latarkę. Latarka to osobny obiekt fizyczny (`scenes/torch.tscn`, `scripts/torch.gd`): jest zawsze w dłoni (BoneAttachment3D na kości dłoni + znacznik Grip), nie da się jej odłożyć (#838). Nasze ręce zbudowane w kodzie (`scripts/fp_hand.gd`) zostają jako zapas (flaga `USE_PACK_ARMS` w `player.gd`). Rekwizyty PSX Post-Soviet są **licencjonowane, bez redystrybucji**: leżą w `godot/licensed/` (poza gitem, patrz `.git/info/exclude`), a `scripts/local_props.gd` po cichu je pomija, gdy folderu nie ma (CI).

**Wygoda sterowania (#1084)**, liczby w `data/player.json`, test `test/controls_comfort_test.gd`:
- Drabina: obraz dojeżdża na miejsce (bez obracania widoku), najwyżej 5,5 cm na klatkę.
- E wciśnięte do 0,15 s przed pojawieniem się podpowiedzi działa raz; trzymane E się nie powtarza.
- Napis [E] jest o jeden rozmiar większy (`promptScale`). Wychylenie rusza łagodnie (`leanEaseIn`).
- W kucki nie schodzisz z progu wyższego niż 0,6 m (`player_edge.gd`): skok, wstanie, sprint albo 0,6 s pchania w krawędź puszcza.
- Pełny plecak (20 kg): chód i bieg 15% wolniej (`loadSlow`); kucanie, wózek i hałas bez zmian.
- Mapa w stróżówce działa też z progu; ściany nadal ją zasłaniają.
- Kiosk mówi, gdzie trafiła kupiona rzecz (`data/shop.json` `BOUGHT`).

## Jak przenieść kolejne miejsce (skrypt, nie ręcznie)
Miejsce przenosi **skrypt**: gra JS zapisuje wygląd miejsca do `.glb`, a Godot układa z tego scenę. Jedno miejsce = jeden PR. Gotowe: piwnica (`cellar`), podwórko (`courtyard`) z placem budowy windy (wygląd każdego etapu), kotłownia (`testBuilding`, niżej), zajezdnia (`depot`, noc); w kolejce: garaż, komisariat, targ.

1. **Eksport z gry JS** (zapisuje `godot/places/<id>/<id>.glb` + `<id>.place.json`):
   `node tools/godot-export/run_export.mjs <id>`  (potrzebuje pakietu `playwright`; offline: `THREE_DIR=<folder z three@0.160.0>`, patrz komentarz w pliku).
   Jeden stary budynek jako osobny model (zajezdnia 6, #461): `node tools/godot-export/run_export.mjs depot --building warehouse` -> `godot/places/depot6_old/warehouse.glb` + `.place.json` (budynki wymienione w `BUILDINGS` w `tools/export_place.js`); wstawia go `scripts/depot6/depot6_old_models.gd` wg `oldModels` w `data/depot6/shells.json`. Od #554 tak samo: `waterTower`, `guardHut`, `signalBox`, `station` (budynek dworca + skrzydło w jednym modelu; kolizje i środek budynku razem); mają w `oldModels` pole `at` (x, z) zamiast `fitPart`: model nie jest rozciągany, stoi tam, gdzie w JS-owej zajezdni 2. Ławki i latarnie peronu (też #554) budują się w Godocie, nie z eksportu: `scripts/depot6/depot6_old_platform.gd`, dane w `shells.json` (`oldParts.bench`) i `lamps.json` (`platform`).
   Albo w przeglądarce: serwer (`python -m http.server 8123`), potem `http://localhost:8123/tools/export_place.html?place=<id>`: strona pobierze oba pliki, wrzuć je do `godot/places/<id>/`.
   Nowe miejsce: jedna linijka w `PLACES` w `tools/export_place.js` (jak gra buduje to miejsce). Piwnica pokazuje stan z zegara gry; `&minutes=720` to południe (słońce w oknach).
2. **Złożenie sceny w Godocie** (zapisuje `godot/scenes/places/<id>.tscn`): `godot --headless --path godot -s res://tools/bake_place.gd -- <id>`
   Scena ma: model (`.glb`), colliders z JSON-a, światła, mgłę, ton i niebo (`WorldEnvironment`), `Marker3D` `Spawn` i gracza na starcie, efekt PS1 (`RetroPass`), a z `godot/data/place_setup.json` (pisany ręcznie, jeden wpis na miejsce): drzwi do innego miejsca (`PlaceDoor01`), dźwięki (`Sounds`), pył w powietrzu (`DustHaze`) i nocne niebo z gwiazdami, chmurami i księżycem (shader `shaders/place_sky.gdshader`; bez wpisu `sky` jest zwykły gradient). Przeliczniki światła z three.js na Godot są w `godot/data/godot_tuning.json` (pisane ręcznie, tu stroi się jasność).
3. **Test**: `godot --headless --path godot --import`, potem `godot --headless --path godot -s res://test/smoke.gd` ma wypisać `SMOKE OK`. Żeby .exe startował w tym miejscu: `run/main_scene` w `godot/project.godot`.

**Plac budowy windy** (`src/cellar/elevatorSite.js`, tylko wygląd, bez logiki wpłacania): eksport podwórka zapisuje go osobno jako `elevator_site.glb` (wszystkie części naraz, po jednym węźle na część: `Marking` = kreda tylko na etapie 0, `Junk` = złom zawsze, `Stage1_Foundation` ... `Stage6_Launch`, `Stage6_Rope`), a `courtyard.glb` już go nie zawiera. W `courtyard.place.json` lista `stageColliders` (bryły kolizji od danego etapu). Bake układa z tego węzeł `ElevatorSite` (`scripts/elevator_site.gd`): `stage` 0..6 (jak `state.elevator.stage` w JS; 0 = nowa gra) pokazuje części i włącza kolizje danego etapu. **F6** (tylko build debug) przełącza etapy 0..6 i pisze nazwę etapu u góry. Test: `godot --headless --path godot -s res://test/elevator_test.gd` (`ELEVATOR OK`); zrzut etapu: `shot.gd -- courtyard out.png 40 4 0 11.5 15 26 stage=3`. Eksport skryptem w przeglądarce: `export_place.html?place=courtyard&minutes=1260&post=<url>` wysyła pliki POST-em zamiast je pobierać. Nie przeniesione: panel wpłacania (to okno HTML, wróci jako UI Godota z logiką), zakończenie z odlotem kapsuły (`elevatorEnding.js`), mrugające światła, obracający się radar, iskry przy dospawaniu i animacja wzrostu części.

**Zajezdnia** (`depot`, `src/raid/depot2/`, noc; eksport składa miejsce z tych samych części co `depot2.js`, ale **bez** strażników, psa, dróżnika, łupów, kup złomu, alarmu w kantorze i żywej sieci trakcyjnej; zostają budynki, tory, wagony, drzewa, kantor, latarnie, hala z kanałami). Teren nierówny, więc zamiast płaskiej podłogi: `walkMeshes` w json-ie (podłoga z dziurami, skarpy rowu, dno przepustu dostają kolizję z trójkątów) i `walkBoxes` (dno i pochylnia dwóch kanałów w hali). Dźwięki z `raidSounds.js` (szum tła, brzęczenie sieci, róg, uderzenia sprzęgów, daleki pies); **bez** przejeżdżających pociągów (ruchome źródła). Jedyne drzwi: auto przy spawnie (wraca do piwnicy); do zajezdni jedzie się mapą w piwnicy. Nie ma jeszcze: otwieranych drzwi kantora i podstacji (są zamknięte), drabiny, schodów (gracz Godota nie wchodzi na stopnie), deszczu, księżycowego cienia podążającego za graczem. Plik `.glb` ma ok. 20 MB (~930 siatek, ~180 tys. trójkątów, ~550 wywołań rysowania na widok) i działa płynnie (okno 1280x720, ~165 FPS na RTX 4060 Ti), ale nie jest jeszcze optymalizowany (zrobi to osobne zadanie z liczbami).

**Kotłownia** (`testBuilding`, dawny budynek testowy, od #822 **poza grą**: tylko atrapa dla testów w `godot/test/fixtures/testBuilding/`, dane w `fixture.json`; kotłownia, dwa pokoiki, podwórko z autem): eksport woła `testBuilding.create()` z `src/raid/testBuildingLocation.js` (scena, mgła, niebo, spawn, ton ACES), więc to samo co w grze. W `place_setup.json`: nocne niebo (jak podwórko) i dźwięki z `raidSounds.js` -> `places.building` (szum pokoju, kapanie, skrzypienie, podmuch; `.wav` z `export_sounds.html?only=testBuilding`, `&post=<url>` wysyła je POST-em jak eksport miejsca). Jedyne drzwi: rower na podwórku (E wraca do piwnicy); do kotłowni jedzie się mapą w piwnicy. Bez pyłu (w JS go tu nie ma). Nie przeniesione: łup (kable z `spotLoot`), wybór pojazdu na podwórku (zawsze rower), strażnicy i cała logika rajdu, hałas i echo (`acoustics`); podmuch jest w Godocie płaski (w JS leci z losowego miejsca 5-11 m od gracza), a kapanie ma tylko dwa warianty.

Czego eksport **nie** przenosi (świadomie, sama wizualizacja): ognia i iskier (sprite'y), pyłu i smug słońca (blending addytywny), napisów-sprite'ów, niewidzialnych bryłek kolizji (kolizje są osobno w JSON-ie), zachowania stacji.

## Efekt PS1, niebo, pył, dźwięki, drzwi (tworzone przez `bake_place.gd`, liczby w `data/place_setup.json`)
- **Piksel-look** (`scripts/retro_pass.gd` + `shaders/retro.gdshader`, liczby z `data/retro.json`, te same co w JS): obraz 3D jest rysowany w ~60% wysokości okna (420–720 px), powiększany twardymi pikselami, z ditheringiem Bayera i 32 poziomami koloru. HUD/menu (CanvasLayer 2 i wyżej) zostają ostre. **F9** wyłącza/włącza efekt (do porównań). **F8** (tylko build debug) otwiera galerię tekstur PS1 (`ps1_gallery`) i wraca do piwnicy (`docs/PS1_TEXTURES.md`). Każde miejsce dostaje węzeł `RetroPass` od bake'a.
- **Niebo**: nocne niebo z JS (gradient w stopniach, chmury, gwiazdy, księżyc w fazie), stan zamrożony na godzinie eksportu (Godot nie ma jeszcze zegara świata). Wartości (zachmurzenie, gwiazdy, księżyc) są w `place_setup.json` -> `sky`, odczytane z żywego nieba w grze JS.
- **Pył** (`scripts/dust_haze.gd`): ~110 pyłków (`GPUParticles3D`, kolor z `Palette`) wokół gracza; oświetlone jak wszystko, więc w ciemności prawie ich nie widać, łapią latarkę i lampy.
- **Dźwięki** (`scripts/place_sounds.gd`): przepisy z JS (`src/cellar/courtyardSounds.js`, `sounds.js`) zapisane jako `.wav` w `godot/places/<id>/sounds/` stroną `tools/export_sounds.html` (pobierz pliki, wrzuć do folderu; nowy dźwięk = jedna linijka w `JOBS`). Co, gdzie i jak często gra: `place_setup.json` -> `sounds` (pętle i losowe dźwięki z odstępami, jak `courtyardAudio.js` / `cellarAudio.js`). Podwórko: wiatr, daleki tramwaj, daleki pies. Piwnica: ogień, buczenie, krople, odgłosy z góry; **bez** dźwięków stacji (piec, generator, ławka: nie ma jeszcze stacji w Godocie). W trybie `--headless` dźwięki się nie włączają.
- **Dźwięki gracza i UI** (`scripts/sfx.gd`, pliki w `godot/places/common/sounds/` i `cellar/sounds/`, te same przepisy z JS przez `export_sounds.html`, lista w `data/sfx.json`): podniesienie przedmiotu (3 warianty, głośniej dla cięższych) i głuchy stuk przy pełnej torbie (`pickup_item.gd`), kliknięcie latarki (F), kroki po betonie według przebytej drogi (`player.gd`; ciszej w kucaniu, głośniej w biegu, mocny krok przy lądowaniu; bez rodzajów podłoża), skrzypnięcie drzwi miejsca, piec (stuknięcie klapy, pętla ryku podczas palenia, wyciszenie na końcu, 3D przy piecu), monety przy sprzedaży w skupie i stempel przy wpłacie na windę. Nic nie gra w `--headless`; test: `test/sfx_test.gd` (`SFX OK`).
- **Drzwi** (`scripts/place_door.gd`): patrzysz na drzwi z bliska (do 2,6 m), podpowiedź `[E] ...`, E: wygaszenie i wczytanie drugiego miejsca, gracz pojawia się w jego `Spawn` (przed pasującymi drzwiami, jak `goTo` w JS). Drzwi są w `place_setup.json` -> `doors` (pozycja, napis, cel).
- **Testy**: `smoke.gd` przyjmuje scenę: `-s res://test/smoke.gd -- res://scenes/places/courtyard.tscn`; `test/door_test.gd` (podwórko -> piwnica -> podwórko, wypisuje `DOOR OK`). Zrzut ekranu miejsca (okno, nie `--headless`): `python godot/tools/quiet.py -s res://tools/shot.gd -- courtyard out.png [klatki] [x y z yaw pitch]`. `quiet.py` (#733) odpala Godota w tle: na Windows na osobnym, niewidocznym pulpicie (okno nie wyskakuje, nie zabiera klawiatury ani myszy), bez dźwięku, z niższym priorytetem i limitem 10 min (`QUIET_TIMEOUT`); sam znajduje Godota i dodaje `--path godot`. `QUIET_SHOW=1` pokazuje okno jak dawniej.
Kolory: płaski kolor z `godot/materials/` podmienia się sam (skrypt `godot/tools/place_post_import.gd`, tylko gdy kolor zgadza się dokładnie i materiał nie jest metaliczny); pozostałe surowe kolory z JS wypisuje `bake_place.gd` jako lista „NOT in the palette”. Tekstury (płótno z `src/cellar/textures.js`) są w `.glb`, mapa wypukłości zamieniona na mapę normalnych.

## Menu (`scripts/menu.gd`, autoload `Menu`, liczby i teksty w `data/menu.json`)
Tytuł na starcie (nie w `--headless`), Esc w grze = pauza (Wznów / Ustawienia / Menu główne), Ustawienia: głośność, czułość myszy, styl retro; zapis w `user://settings.json`. Gra jest wstrzymana (`get_tree().paused`) pod menu. Zrzuty: `-s res://tools/menu_shot.gd -- title|pause|settings|credits out.png`.

## Torch and anvil (#1033, ported)
`scrap_station.gd` (E at the anvil) + `scrap_minigame.gd` + `scrap_view.gd` / `scrap_model.gd` (the picture) + `scrap_sounds.gd`
(sounds made in code). The old game has no minigame here (`src/cellar/scrapStation.js`): hold 0.6 s, then `seconds + secondsPerKg x kg`.
Result: `cellar_processing.gd` `process_scrap()`: steel scrap = weight x yield; cans and battery plates = their metal x yield;
Heat = kg x heatPerKg x smokeFactor. Another place hosts it with `with_model = true` (brings the anvil; front faces -x).
Not ported: generator fuel, the level-2 hood, buying the level. Test: `test/scrap_station_test.gd`.

## Electronics bench (#1032, ported)
`electronics_station.gd` (E at the bench) + `dismantle_minigame.gd` (rules, 1:1 from `src/minigames/dismantling.js`) +
`dismantle_view.gd` / `dismantle_model.gd` (the picture) + `electronics_sounds.gd` (sounds made in code). Result:
`cellar_processing.gd` `dismantle()`. Another place hosts it with `with_model = true` (brings the table; front faces -x).
Not ported: generator fuel for level 3, buying the levels, the level 2/3 parts on the furniture. Test: `test/dismantle_test.gd`.
