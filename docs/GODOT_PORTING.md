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
