# Przenoszenie na Godot: ściąga

Plan: `docs/GODOT_MIGRATION_PLAN.md`. Kod JS w `src/` zostaje działający. Projekt Godot 4.8 leży w `godot/`.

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

## Kolory
**Tylko z `Palette` (`godot/scripts/palette.gd`) i `godot/materials/`.** Nigdy surowy `Color(...)` w scenie czy skrypcie. Nowy kolor: najpierw tabela w `docs/MOODBOARD.md` (sekcja 2), potem `palette.gd` i materiał. Czego unikamy: `docs/MOODBOARD.md` sekcja 9 (żadnych jaskrawych kolorów poza ogniem i latarką).

## Smoke test lokalnie
```
godot --headless --path godot --import
godot --headless --path godot -s res://test/smoke.gd
```
Ma wypisać `SMOKE OK`. Przy błędzie: `SMOKE FAIL: <powód>`.

## Jak przetestować PR
1. GitHub → PR → zakładka **Checks** → workflow **godot** (zielony).
2. Na dole strony przebiegu: **Artifacts → zlomiarz-windows** (ZIP).
3. Rozpakuj i uruchom `zlomiarz.exe`.

Workflow `.github/workflows/godot.yml` odpala się tylko, gdy zmienia się `godot/**`.

## Gracz i sterowanie (`scripts/player.gd`, `scenes/player.tscn`)
Liczby z `data/player.json` i `data/flashlight.json` przez `scripts/game_data.gd` (`GameData.load_data("player")`). Pliki `*.json` są w filtrze eksportu (`export_presets.cfg`), inaczej .exe ich nie ma.
WASD chodzenie, Shift bieg (stamina), Ctrl trzymany lub C przełącznik: kucanie, Spacja skok, mysz rozgląda się, **F latarka**, Esc puszcza myszkę, klik łapie ją z powrotem. Jeszcze nie ma: ślizg, leżenie, wspinaczka, drabiny, pochylanie, ręce, waga plecaka, wchodzenie na stopnie.

## Jak przenieść kolejne miejsce (skrypt, nie ręcznie)
Miejsce przenosi **skrypt**: gra JS zapisuje wygląd miejsca do `.glb`, a Godot układa z tego scenę. Jedno miejsce = jeden PR. Pierwsze jest piwnica (`cellar`); w kolejce: podwórko, winda, garaż, komisariat, depot, targ.

1. **Eksport z gry JS** (zapisuje `godot/places/<id>/<id>.glb` + `<id>.place.json`):
   `node tools/godot-export/run_export.mjs <id>`  (potrzebuje pakietu `playwright`; offline: `THREE_DIR=<folder z three@0.160.0>`, patrz komentarz w pliku).
   Albo w przeglądarce: serwer (`python -m http.server 8123`), potem `http://localhost:8123/tools/export_place.html?place=<id>`: strona pobierze oba pliki, wrzuć je do `godot/places/<id>/`.
   Nowe miejsce: jedna linijka w `PLACES` w `tools/export_place.js` (jak gra buduje to miejsce). Piwnica pokazuje stan z zegara gry; `&minutes=720` to południe (słońce w oknach).
2. **Złożenie sceny w Godocie** (zapisuje `godot/scenes/places/<id>.tscn`): `godot --headless --path godot -s res://tools/bake_place.gd -- <id>`
   Scena ma: model (`.glb`), colliders z JSON-a, światła, mgłę, ton i niebo (`WorldEnvironment`), `Marker3D` `Spawn` i gracza na starcie. Przeliczniki światła z three.js na Godot są w `godot/data/godot_tuning.json` (pisane ręcznie, tu stroi się jasność).
3. **Test**: `godot --headless --path godot --import`, potem `godot --headless --path godot -s res://test/smoke.gd` ma wypisać `SMOKE OK`. Żeby .exe startował w tym miejscu: `run/main_scene` w `godot/project.godot`.

Czego eksport **nie** przenosi (świadomie, sama wizualizacja): ognia i iskier (sprite'y), pyłu i smug słońca (blending addytywny), napisów-sprite'ów, niewidzialnych bryłek kolizji (kolizje są osobno w JSON-ie), zachowania stacji, dźwięków. Chmury/księżyc/gwiazdy nieba to w Godocie prosty gradient. Piksel-look gry (niska rozdzielczość) to osobny efekt ekranu, jeszcze go nie ma.
Kolory: płaski kolor z `godot/materials/` podmienia się sam (skrypt `godot/tools/place_post_import.gd`, tylko gdy kolor zgadza się dokładnie i materiał nie jest metaliczny); pozostałe surowe kolory z JS wypisuje `bake_place.gd` jako lista „NOT in the palette”. Tekstury (płótno z `src/cellar/textures.js`) są w `.glb`, mapa wypukłości zamieniona na mapę normalnych.
