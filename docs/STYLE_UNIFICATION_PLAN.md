# Plan: jeden styl dla całej gry (UI i stare obiekty)

> Propozycja do dyskusji (2026-12-12). Nic tu nie jest jeszcze zbudowane. Każdy etap = osobne issue i osobny PR.

## Co to jest „nowy styl”
Ustaliliśmy go w dwóch miejscach i tego się trzymamy:
- **Menu w Godocie** (`godot/scripts/menu.gd`, `menu_art.gd`, `menu_sheet.gd`, `menu_scrap.gd`; opis w MOODBOARD, sekcja „🚪 Menus”): kartki podarte, taśma, zardzewiała blacha z szablonowym napisem, krzywo, każda inna, rysowane w kodzie, ostry tekst na brudnym tle.
- **Zasady z paczek PSX** (`docs/PROP_STYLE_LESSONS.md`, „Rules for our own props and UI”): nigdy jeden płaski kolor na widocznej ścianie, baza + naklejka (decal), zużycie tam, gdzie się zużywa (odpryski na krawędziach, rdza spływa w dół, brud przy ziemi), szablonowe napisy, lekko krzywe sylwetki, filtr nearest, zero połysku.

Wszystko, co jest „czystym panelem” albo „pudełkiem w jednym kolorze”, to **stary styl**.

## Co jest jeszcze w starym stylu (zmierzone)

### Ekrany i HUD
| Ekran | Plik | Teraz | Właściciel |
|---|---|---|---|
| Skup złomu, panel windy | `dark_screen.gd` (baza), `scrapyard_panel.gd`, `elevator_panel.gd` | ciemny gładki panel `StyleBoxFlat`, zaokrąglone rogi | 💰 / 🔥 |
| Mapa w piwnicy | `location_map.gd` | pinezki i przyciski jako zaokrąglone prostokąty (`corner_radius` 3 i 9) | 🔥 |
| Pasek pracy pieca | `work_hud.gd` | gładki pasek postępu | 🔥 |
| Licznik torby | `bag_hud.gd` | gładki napis w rogu | 🔦 |
| Licznik czasu, komunikaty rajdu | `raid_run.gd` | gładki tekst z obrysem | 🔦 |
| Przejścia między miejscami | `travel.gd`, `places.gd` | gładkie etykiety | 🔦 |
| Torba, szafa | `bag_window.gd`, `stash_panel.gd` | **już nowy styl** (kartka z `menu_sheet.gd`) | wzór |
| „[E] …” pod celownikiem | `interact_hud.gd` | prawie dobrze (porysowany pierścień), zostaje | wzór |

### Obiekty w miejscach (eksport z wersji JS)
Policzone materiały bez tekstury (czyli jeden płaski kolor) w plikach `.glb`:

| Miejsce | Płaskie / wszystkie materiały |
|---|---|
| Piwnica `cellar.glb` | 75 / 90 |
| Podwórko `courtyard.glb` | 20 / 26 |
| Plac windy `elevator_site.glb` | 22 / 22 |
| Zajezdnia `depot.glb` | 87 / 162 |
| Budynek testowy `testBuilding.glb` | 43 / 55 |

Do tego: wspólne materiały `godot/materials/*.tres` (18 sztuk) są **płaskim kolorem bez tekstury**, a obiekty z kodu też: `pickup_item.gd` (przedmioty na ziemi), `cable_run.gd` (kable), `raid_vehicle.gd` (Łada, rower).

**Dobra wiadomość:** `godot/tools/place_post_import.gd` już teraz podmienia płaski materiał z kolorem z palety na wspólny `materials/*.tres`. Jeśli te `.tres` dostaną brudną teksturę, **jednym ruchem poprawi się większość ścian, podłóg i mebli we wszystkich miejscach naraz**. To jest najtańsza dźwignia w całym planie.

## Etapy (w tej kolejności)

### 0. Wspólny „zestaw zużycia” (1 PR, wspólne pliki)
Jedno miejsce z narzędziami, z którego korzysta reszta, żeby każdy nie wymyślał brudu od nowa.
- `godot/scripts/wear_kit.gd`: plamy w dwóch skalach (~10% jasności) + ziarno, maska odprysków (odległość od krawędzi + szum), smugi rdzy w dół od punktu, brud na dolnych 20%, rysy; szablonowy napis z erozją. Wszystko z ziarnem (seed), więc ten sam obiekt zawsze wygląda tak samo.
- Część rzeczy już jest w `menu_art.gd` (`_stamp`, `_line`, `_profile`, `scribble`): przenosimy je do zestawu, menu dalej działa bez zmian wyglądu.
- `godot/scripts/ragged_ui.gd`: kartka, taśma, blacha, podkreślenie markerem, kratka ołówkiem, pasek postępu jako taśma miernicza. Na bazie tego, co już mają `menu_sheet.gd` i `menu_scrap.gd`.
- Test: `godot/test/wear_kit_test.gd` (ten sam seed = te same piksele, żadna tekstura nie jest jednolita).
- Uwaga: to dotyka wspólnych plików, więc w PR wyraźnie to piszemy.

### 1. Ekrany (3 PR-y, mogą iść równolegle, różne pliki)
- **1a 💰 Skup złomu + panel windy:** `dark_screen.gd` przestaje być gładkim panelem. Skup = brudna kartka na desce / tabliczka w budce skupu; cennik pisany na maszynie, ceny poprawiane długopisem. Panel windy = arkusz z rysunkiem technicznym, paski postępu jako taśma miernicza.
- **1b 🔥 Mapa + pasek pieca:** pinezki jako prawdziwe pinezki i kółka długopisem na mapie, przycisk „Jedź” jako skrawek papieru (jak w menu). Pasek pieca = kreski kredą / taśma.
- **1c 🔦 HUD rajdu:** licznik torby i czas na skrawku taśmy maskującej w rogu (pisane flamastrem), ostatnia minuta na czerwono jak teraz. Napisy przejść (`travel.gd`) w tym samym stylu.
- Zasada dla wszystkich: tylko kolory z palety, bez zaokrąglonych prostokątów, bez miękkiego cienia, tekst lekko przesunięty (1–2 px).

### 2. Wspólne materiały z teksturą (1 PR, największy efekt)
- Każdy `godot/materials/*.tres` dostaje teksturę bazową 256–512 px z `wear_kit.gd` (beton z zaciekami, cegła z ubytkami fugi, rdza, deski ze słojami, płytki z pęknięciami...), filtr nearest, roughness ~0.85, metallic 0.
- Tekstury robi narzędzie `godot/tools/bake_wear_materials.gd` (jak `restyle_props.gd`), zapisuje PNG do `godot/materials/tex/`, liczby w `godot/data/wear_materials.json`.
- `place_post_import.gd` rozszerzamy: kolor, który **nie jest dokładnie** z palety (np. `b8c0a8` w piwnicy), idzie do najbliższego materiału z palety, ale tylko w obrębie tej samej „rodziny” (beton do betonu, drewno do drewna), żeby nic nie zmieniło koloru na oko. Wyjątki: światła, okna, rzeczy `nofog`, czyste `ffffff` (świecące).
- **Najpierw pomiar** (zasada wydajności): wywołania rysowania, trójkąty, czas klatki, pamięć tekstur w każdym miejscu przed i po. Bez liczb nie ma PR-a.

### 3. Obiekty „bohaterowie” po miejscach (po 1 PR na miejsce)
Rzeczy, na które gracz patrzy z bliska, dostają własną naklejkę z przodu i krzywiznę:
- **Piwnica 🔥:** piec, szafa, stół, drzwi, mapa na ścianie. Piec z napisem na drzwiczkach, sadzą nad nimi; szafa z uchylonymi drzwiami 3°.
- **Podwórko + plac windy 🔥:** wszystkie 22 płaskie materiały windy (kratownica z rdzą na nitach, transformator z szablonowym „380В”, kabina z zaciekami).
- **Zajezdnia 🔦:** budka, skrzynki z bezpiecznikami, beczki, wagony.
- **Budynek testowy 🔦:** drzwi, szafki, kable.
- W każdym: rozrzucenie sylwetki z seedem (przechył 1–3°, przesunięte wierzchołki 1–3 cm, jedna brakująca / wygięta część).

### 4. Obiekty z kodu (1 PR, 🔦)
- `pickup_item.gd`: przedmioty na ziemi z bazą + brudem z zestawu zamiast jednego koloru.
- `cable_run.gd`: izolacja z przetarciami, spinacze z rdzą.
- `raid_vehicle.gd`: Łada z odpryskami lakieru i rdzą na progach, rower z rdzą na ramie.

## Jak sprawdzamy (każdy PR)
1. Zrzut ekranu **przed i po** z tego samego miejsca (`godot/tools/shot.gd`, menu: `menu_shot.gd`), wrzucony do PR.
2. Test z `PROP_STYLE_LESSONS.md` pkt 10: stań 1 m od rzeczy, tylko latarka. Czy jakaś ściana wygląda jak jeden kolor? Czy jest plama, odprysk albo smuga, którą możesz pokazać palcem? Czy coś jest idealnie proste i idealnie na środku? Jeśli tak, popraw.
3. Testy headless w `godot/test/` przechodzą; liczby wydajności przed/po w opisie PR (etapy 2–4).
4. Sekcja 🎨 Moodboard w PR; nowe kolory dopisane do palety.
5. Szkic stylu (etap 1, test): `docs/img/style-sketch-test.png`, robi go `godot/tools/style_sketch.gd`.

## Czego nie robimy
- Nie przerabiamy wersji JS (archiwum).
- Nie kopiujemy pikseli z licencjonowanych paczek PSX: uczymy się metody, tekstury rysujemy sami.
- Nie dodajemy połysku, neonów, zaokrąglonych „pigułek”, miękkich cieni, nowych jaskrawych kolorów (MOODBOARD „What we avoid”).
- Nie robimy optymalizacji „na zapas”: jeśli tekstury podniosą koszt, mierzymy i dopiero wtedy łączymy.

## Kolejność i koszt (z grubsza)
| Etap | PR-y | Kto | Worker |
|---|---|---|---|
| 0. Zestaw zużycia | 1 | wspólne | `zlomiarz-dev` |
| 1a/1b/1c. Ekrany | 3 (równolegle) | 💰 / 🔥 / 🔦 | `zlomiarz-dev` |
| 2. Materiały z teksturą | 1 | wspólne | `zlomiarz-dev` + pomiar |
| 3. Bohaterowie | 4 (po miejscu) | 🔥 / 🔦 | `zlomiarz-dev` |
| 4. Obiekty z kodu | 1 | 🔦 | `zlomiarz-dev` |

Etap 0 musi być pierwszy (reszta z niego korzysta). Po nim 1 i 2 mogą iść równolegle (różne pliki). Etap 3 dopiero po 2, żeby nie malować dwa razy.
