# Plan: jeden styl dla całej gry (UI i stare obiekty)

> Uwaga (#956): to dawny plan. `menu_art.gd`, `menu_sheet.gd`, `menu_scrap.gd`, `ragged_ui.gd`, `wear_kit.gd` i test `wear_kit_test.gd` są już usunięte; menu to teraz miejsca w świecie (MOODBOARD, „🚪 Menus”).

> Propozycja do dyskusji (2026-12-12). Nic tu nie jest jeszcze zbudowane. Każdy etap = osobne issue i osobny PR.

> **Część o ekranach jest nieaktualna (zastąpiona przez #655, sprzątanie #690).** Ekrany nie są już kartkami ani taśmą, tylko miejscami i przedmiotami w grze z własną czcionką (MOODBOARD, sekcja „🚪 Menus”). Poniższe punkty o menu, „Ekrany i HUD” oraz etap 1 zostają tylko jako historia. Reszta planu (materiały, obiekty, zużycie) obowiązuje.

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

### 0. Wspólny „zestaw zużycia” (1 PR, wspólne pliki) ✅ #437
Jedno miejsce z narzędziami, z którego korzysta reszta, żeby każdy nie wymyślał brudu od nowa.
- `godot/scripts/wear_kit.gd`: plamy w dwóch skalach (~10% jasności) + ziarno, maska odprysków (odległość od krawędzi + szum), smugi rdzy w dół od punktu, brud na dolnych 20%, rysy; szablonowy napis z erozją. Wszystko z ziarnem (seed), więc ten sam obiekt zawsze wygląda tak samo.
- Część rzeczy już jest w `menu_art.gd` (`_stamp`, `_line`, `_profile`, `scribble`): przenosimy je do zestawu, menu dalej działa bez zmian wyglądu.
- `godot/scripts/ragged_ui.gd`: kartka, taśma, blacha, podkreślenie markerem, kratka ołówkiem, pasek postępu jako taśma miernicza. Na bazie tego, co już mają `menu_sheet.gd` i `menu_scrap.gd`.
- Test: `godot/test/wear_kit_test.gd` (ten sam seed = te same piksele, żadna tekstura nie jest jednolita).
- Uwaga: to dotyka wspólnych plików, więc w PR wyraźnie to piszemy.

### 1. Ekrany (3 PR-y, mogą iść równolegle, różne pliki) ✅ #441 #442 #443
- **1a 💰 Skup złomu + panel windy:** `dark_screen.gd` przestaje być gładkim panelem. Skup = brudna kartka na desce / tabliczka w budce skupu; cennik pisany na maszynie, ceny poprawiane długopisem. Panel windy = arkusz z rysunkiem technicznym, paski postępu jako taśma miernicza.
- **1b 🔥 Mapa + pasek pieca:** pinezki jako prawdziwe pinezki i kółka długopisem na mapie, przycisk „Jedź” jako skrawek papieru (jak w menu). Pasek pieca = kreski kredą / taśma.
- **1c 🔦 HUD rajdu:** licznik torby i czas na skrawku taśmy maskującej w rogu (pisane flamastrem), ostatnia minuta na czerwono jak teraz. Napisy przejść (`travel.gd`) w tym samym stylu.
- Zasada dla wszystkich: tylko kolory z palety, bez zaokrąglonych prostokątów, bez miękkiego cienia, tekst lekko przesunięty (1–2 px).

### 2. Wspólne materiały z teksturą (1 PR, największy efekt) ✅ #450
- Każdy `godot/materials/*.tres` dostaje teksturę bazową 256–512 px z `wear_kit.gd` (beton z zaciekami, cegła z ubytkami fugi, rdza, deski ze słojami, płytki z pęknięciami...), filtr nearest, roughness ~0.85, metallic 0.
- Tekstury robi narzędzie `godot/tools/bake_wear_materials.gd` (jak `restyle_props.gd`), zapisuje PNG do `godot/materials/tex/`, liczby w `godot/data/wear_materials.json`.
- `place_post_import.gd` rozszerzamy: kolor, który **nie jest dokładnie** z palety (np. `b8c0a8` w piwnicy), idzie do najbliższego materiału z palety, ale tylko w obrębie tej samej „rodziny” (beton do betonu, drewno do drewna), żeby nic nie zmieniło koloru na oko. Wyjątki: światła, okna, rzeczy `nofog`, czyste `ffffff` (świecące).
- **Najpierw pomiar** (zasada wydajności): wywołania rysowania, trójkąty, czas klatki, pamięć tekstur w każdym miejscu przed i po. Bez liczb nie ma PR-a.

### 3. Warstwy zużycia z regułami + kontrola jakości (zamiast „po miejscu”)
Zmiana planu z 2026-12-12, po sprawdzeniu, jak to robią studia (źródła na dole sekcji). Zamiast przerabiać każde miejsce ręcznie albo losować gotowe warianty tekstur, **jeden materiał nakłada warstwy brudu według reguł**, a ludzie poprawiają tylko mniejszość. Dwie ściany nigdy nie wyglądają tak samo, zużycie jest tam, gdzie powstaje (PROP_STYLE_LESSONS „wear where wear happens”), a koszt rysowania się nie zmienia.

**Co już wiemy o miejscach (zmierzone w plikach .glb):** każdy obiekt to osobny `MeshInstance3D` (piwnica 383, podwórko 76, zajezdnia 915), więc każdy może dostać własne ustawienia. Nazwy są ogólne (`Mesh123`) i zmieniłyby się przy ponownym eksporcie, więc obiekt rozpoznajemy po **kolorze + położeniu środka (co 10 cm)**. Ściany z wersji JS to pudełka, których każda ściana ma UV 0..1: to daje nam za darmo „odległość od krawędzi”. Zajezdnia ma już kolory wierzchołków na 202 kawałkach: tych nie ruszamy.

#### 3a. Shader z warstwami (1 PR, wspólne pliki, `zlomiarz-dev`, effort high)
- **Nowy `godot/shaders/wear_layers.gdshader`** zastępuje wspólne `materials/*.tres` (`StandardMaterial3D` → `ShaderMaterial`, te same nazwy plików, ten sam kolor z palety).
  - **Baza:** tekstura z etapu 2, mapowana w metrach (triplanar w świecie). Własny triplanar, więc **cegły i deski leżą poziomo na każdej ścianie** (naprawia wadę z etapu 2).
  - **4 warstwy**, każda z własną teksturą detalu (z `wear_kit.gd`/`wear_tiles.gd`) i maską:
    | Warstwa | Gdzie (maska) |
    |---|---|
    | Brud | dolne 30–60 cm nad podłogą + zagłębienia, mocniej w kątach |
    | Odpryski / starta farba | krawędzie (UV blisko 0 lub 1) × szum, tylko na malowanych |
    | Rdza i zacieki | metal: krawędzie i pod śrubami; smugi w dół; na zewnątrz mocniej |
    | Sadza / wilgoć / mech | sadza: blisko źródeł ognia, nad nimi; wilgoć: dół ścian w piwnicy; mech: na zewnątrz, od ziemi i od północy |
  - Maski się **mnożą** (np. rdza = krawędź × metal × szum), szum w dwóch skalach, żeby nic nie było równe.
- **Każdy obiekt dostaje swoje liczby** (`instance uniform`, bez dodatkowych wywołań rysowania): `seed` (z położenia, zawsze ten sam), `wear` 0..1 (ile zużyty), `layers` (które warstwy wolno). Domyślne wartości wylicza `place_post_import.gd` z reguł; Godot nie pozwala dać obiektowi własnej tekstury, tylko liczby, dlatego tekstury warstw są wspólne.
- **Reguły w danych:** `godot/data/wear_rules.json` (jak mocno każda warstwa, wysokości, promień sadzy, które rodziny materiałów to metal/malowane/drewno). Źródła ognia i „na zewnątrz” podaje miejsce: `<place>.place.json` → globalne parametry shadera przy wejściu do miejsca.
- **Najpierw pomiar** (jak w etapie 2): wywołania rysowania, trójkąty, czas klatki GPU, pamięć tekstur, w 5 miejscach przed i po. Shader z 4 warstwami to więcej próbek tekstur na piksel: jeśli czas klatki GPU urośnie o więcej niż ~0.5 ms, warstwy idą do jednej tekstury (kanały R/G/B/A).
- Test: `godot/test/wear_layers_test.gd` (każdy wspólny materiał to `ShaderMaterial`, ten sam obiekt ma ten sam seed po ponownym imporcie, reguły z JSON wczytane). Smoke ładuje każde `materials/*.tres` jako `StandardMaterial3D`: trzeba to zmienić na „Material”.

**Etap 1 z 3 zrobiony (#481, dowód na jednej ścianie):** zewnętrzne czerwone ściany ceglane zajezdni 6 mają spokojną teksturę bazową `brick_weathered` (256 px, 1 kafel = 2 m, setki odcieni wokół `BRICK_RED`, bez brudu) i shader `godot/shaders/wear_layers.gdshader` z trzema warstwami: makro-zmienność, brud od podłogi, smugi w dół. Pliki: `godot/data/wear_layers.json`, `godot/scripts/layer_bases.gd`, `godot/tools/bake_layer_bases.gd` → `godot/materials/layers/`, `godot/test/wear_layers_test.gd`; podpięte przez klucz `layer:<nazwa>` w `depot6/mesh_merge.gd` i `wear_materials.json`. Pasy sadzy/wilgoci `_wear_strips` wyłączone na tych ścianach (`shells.json` → `wear.strips`). Zrzuty: `docs/img/layers_brick_*.png`. Etap 2 i 3 (reszta materiałów, sadza/mech/źródła ognia) jeszcze nie. **Cegła bazowa = `brick_weathered` (wariant C, "Stara, wypłukana": jasna, wyblakła, wypłukana zaprawa), wybrana przez ludzi z 5 wariantów (zapis wyboru: `docs/img/layers_brick_variants.png`).** Ściany biorą materiał `layer:brick_weathered` bezpośrednio; pozostałe warianty i przełącznik F10 usunięte.

**Zrobione dla zajezdni 6 (#492): „mapa charakteru”.** Każdy budynek ma własny rodzaj brudu (sadza, olej, farba w lakierni, na zewnątrz zacieki, wilgotny cokół i mech od północy). Mapa świata 0,5 m/piksel (R sadza, G olej, B farba, A pod dachem) powstaje przy starcie zajezdni z `godot/data/depot6/character.json`; shader czyta ją przez globalne uniformy `place_char_*`, a poza zajezdnią 6 są wyłączone, więc inne miejsca wyglądają jak dotąd.

#### 3b. Kontrola jakości + naklejki + bohaterowie (po 1 PR na obszar)
- **Arkusz zrzutów** (`godot/tools/wear_sheet.gd`): w każdym miejscu 12–20 stałych ujęć (z `<place>.place.json`), sklejone w jeden obrazek z numerami. Oglądacie go jak katalog i wypisujecie, co źle wygląda.
- **Wskaźnik w grze** (klawisz F9, tylko w wersji testowej): pokazuje „klucz” obiektu pod celownikiem, np. `cellar 8f8d84 @(2.1,0.0,-3.4)`. Gracz kopiuje go do zgłoszenia, nie trzeba znać kodu.
- **Plik wyjątków** `godot/data/wear_overrides.json`: `klucz → {wear, layers, seed}`, np. „ta szafa: zużycie 0.2, bez rdzy”. Wygrywa z regułami; ponowne generowanie go nie kasuje. Cel: poprawiamy ręcznie **najwyżej 10–20%** obiektów.
- **Naklejki (Godot `Decal`)** tylko w miejscach z historią, których reguła nie zgadnie: zaciek pod rurą, okopcenie nad drzwiczkami pieca, napis sprayem, ślad po zdjętym plakacie. Lista w `<place>.place.json`, tekstury z `wear_kit.gd` (`stencil_text`, `rust_streaks`). Najwyżej ~10 na miejsce (pomiar).
- **Bohaterowie** (robione ręcznie, z bliska, PROP_STYLE_LESSONS): piwnica 🔥 piec, szafa, stół, drzwi; plac windy 🔥 kratownica, transformator „380V”, kabina; zajezdnia 🔦 budka, skrzynki, beczki, wagony; budynek testowy 🔦 **stara ceglana ściana z eksportu JS** (`testBuilding_0.png`, kwadratowe plamy) dostaje nasz shader zamiast swojej tekstury. Rozrzucenie sylwetki z seedem (przechył 1–3°, wierzchołki 1–3 cm).
- PR-y 3b: 🔥 piwnica, 🔥 podwórko + winda, 🔦 zajezdnia, 🔦 budynek testowy. Mogą iść równolegle (różne pliki `place.json` i różne wpisy w `wear_overrides.json` — ten plik jest wspólny, więc łączymy je po kolei).

**Czego tu nie robimy:** nie robimy parallax mappingu (decyzja z 2026-12-12: PSX tego nie miał, przy ostrych pikselach i filtrze retro głębi nie widać, a kosztuje 8–32 odczyty tekstury na piksel); nie wypiekamy krzywizny i AO z Blendera (nie mamy modeli wysokiej jakości, a pudełka z JS mają krawędzie z UV); nie dodajemy kolorów wierzchołków do glb (zajezdnia już je ma do czegoś innego); nie robimy wariantów całych tekstur do losowania (powtórki obok siebie).

**Źródła (jak to robią inni):** trim sheety i kafle jako baza poziomu ([my.games](https://about.my.games/blog/397-trim-sheets-tilemaps-and-terrain-how-we-remaster-game-maps), [Roblox](https://create.roblox.com/docs/tutorials/environmental-art/develop-polished-assets)); maski zużycia z kształtu × szum, mnożone ([StraySpark](https://www.strayspark.studio/blog/procedural-damage-game-assets-complete-workflow), [Substance edge wear](https://experienceleague.adobe.com/en/docs/substance-3d-painter/using/effects/generators/metal-edge-wear)); liczby na obiekt bez kosztu w Godot 4 ([Godot](https://godotengine.org/article/godot-40-gets-global-and-instance-shader-uniforms)), ale bez tekstur na obiekt ([forum](https://forum.godotengine.org/t/cannot-use-per-instance-for-uniform-sampler2d/86647)).

### 4. Obiekty z kodu (1 PR, 🔦)
- `pickup_item.gd`: przedmioty na ziemi z bazą + brudem z zestawu zamiast jednego koloru.
- `cable_run.gd`: izolacja z przetarciami, spinacze z rdzą.
- `raid_vehicle.gd`: Łada z odpryskami lakieru i rdzą na progach, rower z rdzą na ramie.

#### Decyzja 2026-12-14: obiekty w halach mają własny arkusz (#499)
Przedmioty w halach depot 6 (beczki, regały, stoły, wózki podwozi, lewarki, kompresor i reszta) dostają **po jednym narysowanym kawałku jednego wspólnego arkusza tekstury** (`materials/obj/hall_props.png`, styl PS1: napis „OLEJ”, rdza od dołu, przetarcia tam, gdzie łapie ręka). Dotyczy tylko takich przedmiotów: ściany dalej mają kafelki, a to zastępuje zasadę „bez tekstur na całą bryłę” **tylko dla przedmiotów**. Szczegóły: `PS1_TEXTURES.md`, „Object sheets (#499)”. **Zmiana 2026-12-22 (#648):** narysowany arkusz zniknął, te przedmioty noszą teraz tekstury z naszych zdjęć, a każda sztuka ma własne zużycie.

## Jak sprawdzamy (każdy PR)
1. Zrzut ekranu **przed i po** z tego samego miejsca (`godot/tools/shot.gd`, menu: `menu_shot.gd`), wrzucony do PR.
2. Test z `PROP_STYLE_LESSONS.md` pkt 10: stań 1 m od rzeczy, tylko latarka. Czy jakaś ściana wygląda jak jeden kolor? Czy jest plama, odprysk albo smuga, którą możesz pokazać palcem? Czy coś jest idealnie proste i idealnie na środku? Jeśli tak, popraw.
3. Testy headless w `godot/test/` przechodzą; liczby wydajności przed/po w opisie PR (etapy 2–4).
4. Sekcja 🎨 Moodboard w PR; nowe kolory dopisane do palety.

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
| 3a. Shader z warstwami | 1 | wspólne | `zlomiarz-dev` (high) + pomiar |
| 3b. Kontrola, naklejki, bohaterowie | 4 (po obszarze) | 🔥 / 🔦 | `zlomiarz-dev` + ludzie oglądają arkusz |
| 4. Obiekty z kodu | 1 | 🔦 | `zlomiarz-dev` |

Etap 0 musi być pierwszy (reszta z niego korzysta). Po nim 1 i 2 mogą iść równolegle (różne pliki). Etap 3a dopiero po 2 (używa jego tekstur), 3b dopiero po 3a (poprawiamy to, co dały reguły). Etap 4 może iść równolegle z 3b.
