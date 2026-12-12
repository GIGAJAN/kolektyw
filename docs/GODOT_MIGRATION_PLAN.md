# Plan: przejście z Three.js na Godot (piwnica + centralny HUB najpierw)

**Decyzja 2026-12-11: zaczynamy od Fazy 1** (Krok 0 pominięty, zostaje opisany jako opcja).
`CLAUDE.md` mówi: zostajemy przy JS, chyba że pojawi się m.in. „dużo dynamicznych cieni” — to jest właśnie ten powód, więc temat wolno otworzyć, ale **decyzję podejmujecie wy**.

## Stan dziś (zmierzone w repo, 2026-12-11)
| Obszar | Pliki | Linie JS |
|---|---|---|
| `src/raid/` | 197 | 27 194 |
| `src/cellar/` (piwnica + podwórko/HUB + winda) | 45 | 5 620 |
| `src/data/` | 54 | 4 070 |
| `src/audio/` | 12 | 1 741 |
| `src/market/` + `src/minigames/` | 23 | 2 442 |
| `src/ui/`, `src/world/`, `src/net/`, rdzeń (`main`, `views`, `state`, …) | ~30 | ~3 100 |
| **Razem** | **365** | **~44 500** |

Źródła spadku FPS w piwnicy (do potwierdzenia pomiarem):
- `src/cellar/fireplace.js:49` — **PointLight z cieniem** (1024²): Three.js renderuje wtedy scenę **6 razy dodatkowo w każdej klatce** (kostka cienia).
- `src/cellar/cellarScene.js:181` — słońce z cieniem 2048², `PCFSoftShadowMap` (`src/main.js:31`).
- Cienie przeliczane co klatkę, choć piwnica prawie się nie rusza.

## Krok 0 — opcjonalny, pominięty (≈ 40–80 tys. tokenów)
Reguła „najpierw mierz” z `CLAUDE.md`. Jeden worker `zlomiarz-dev`:
1. Pomiar per miejsce (piwnica, podwórko, depot): draw calls, trójkąty, czas klatki.
2. Szybkie poprawki cieni w JS: `renderer.shadowMap.autoUpdate = false` + odświeżanie tylko gdy coś się zmieni; cień ognia jako SpotLight w dół albo bez cienia (sam migający blask); słońce 1024² i `PCFShadowMap`.
3. Pomiar po.

**Bramka decyzyjna:** jeśli FPS wróci (np. ≥ 60 na laptopie najsłabszego z was) — Godot nie jest potrzebny teraz i oszczędzamy ~1 mln tokenów. Jeśli nie, albo chcecie i tak wydania desktopowego/Steam — idziemy dalej.

## Ważne fakty o Godot, które zmieniają nasz sposób pracy
- **Koniec z „graniem w link”** w praktyce: eksport webowy Godota waży ~30–40 MB i ma słabsze cienie (renderer Compatibility). Zysk FPS daje głównie **wersja na Windows** (renderer Forward+/Mobile). Testowanie PR = pobranie ZIP-a z GitHub Actions i uruchomienie `.exe`.
- Każdy z was instaluje **Godot 4 (darmowy, ~100 MB, bez instalatora)**.
- Godot ma **edytor wizualny**: scenę (ściany, skrzynki, światła) można ułożyć myszką bez AI. To największa oszczędność tokenów.
- Język: GDScript (prostszy niż JS). Pliki scen `.tscn` to tekst — da się je przeglądać w PR.
- Multiplayer (`src/net/`) trzeba będzie przepisać na sieć Godota — odkładamy.

## Fazy (piwnica + HUB najpierw)

### Faza 1 — Szkielet (≈ 200–300 tys. tokenów)
- Projekt Godot w `godot/` w tym samym repo (JS zostaje działający do końca migracji).
- Gracz FPP: chodzenie, kucanie, skok, kolizje (`CharacterBody3D` — kolizje „za darmo”, nie piszemy ich ręcznie jak w JS), latarka.
- Przełączanie miejsc z wygaszeniem (odpowiednik `src/views.js`), zapis stanu (`src/state.js` → `user://save.json`).
- **Biblioteka materiałów z palety moodboardu** (jeden plik, kolory hex z `docs/MOODBOARD.md`), mgła, tonemapping.
- GitHub Action: eksport Windows ZIP przy każdym PR + test „smoke” (Godot headless).
- Konwersja `src/data/*.js` → `godot/data/*.json` **skryptem lokalnym** (patrz niżej), nie przez AI.
- **Migracja assetów** (#385, Noze-w-zupie): wszystko, co zbudowaliśmy jako grafikę/modele — mapy i miejsca (piwnica, podwórko, winda, garaż, komisariat, zajezdnia, targ), budynki, propsy i modele — jako sceny `.tscn` z materiałami z palety. Tylko wygląd i kolizje, bez logiki; jedno miejsce = jeden PR.

### Faza 2 — Piwnica (≈ 400–600 tys. tokenów)
Kolejność od najprostszego: pokój (`room.js`, `props.js`) → piec/kominek/beczka z jednym tanim cieniem → stanowiska (rozbieranie, wytapianie, elektronika, chemia, warsztat) → schowek, łóżko, telefon, mapa lokacji → generator/prąd/ciepło → nalot policji.
- **Ludzie układają geometrię w edytorze**, worker pisze tylko logikę (interakcja, crafting, liczby z JSON).
- Cienie: jedno światło kierunkowe z cieniem + ogień jako `OmniLight3D` **bez** cienia albo z cieniem tylko w trybie „Wysoka jakość” w ustawieniach; statyczne oświetlenie wypalone (`LightmapGI`) — piwnica się nie rusza, więc to prawie darmowe dla GPU.

### Faza 3 — Centralny HUB: podwórko + winda + nawigacja (≈ 250–400 tys. tokenów)
`courtyardScene.js`, `courtyard.js`, `elevatorSite.js`, `elevatorPanel.js`, `garage*`, `komisariat.js`, `mapAccess.js`, `travelCard.js`, `src/world/` (zegar, pogoda, niebo), menu (`titleScreen`, `pauseMenu`, `settings`), audio miejsc.
- Na końcu: wyjście na rajd **otwiera dotychczasową grę JS** (link z eksportem zapisu) — tymczasowy most, dopóki rajd nie zostanie przeniesiony.

### Później (poza tym planem)
- Targ + minigry (~2,4 tys. linii): ≈ 250–400 tys.
- Rajd (27 tys. linii, AI strażników, skradanie, generator budynków): **≈ 2,5–4 mln** tokenów. Największy koszt — osobna decyzja po fazie 3.
- Multiplayer: ≈ 300–500 tys.

## Szacunek tokenów (piwnica + HUB)
Założenia: 1 linia JS ≈ 10–12 tokenów; zadanie workera (czytanie briefu i plików, pisanie, test, poprawki) = 30–60 tys. dla małego, 80–150 tys. dla systemu; przegląd dyrygenta 10–20 tys. na zadanie. Większość to tokeny wejściowe (ponowne czytanie kontekstu), które przy cache są tańsze.

| Faza | Bez oszczędności | Z oszczędnościami z listy niżej |
|---|---|---|
| 0. Pomiar + szybka poprawka cieni (JS) | 80 tys. | 40–60 tys. |
| 1. Szkielet Godot + CI | 450 tys. | 200–300 tys. |
| 2. Piwnica | 1,0 mln | 400–600 tys. |
| 3. HUB | 650 tys. | 250–400 tys. |
| **Razem** | **~2,2 mln** | **~0,9–1,35 mln** |

Uczciwie: przeniesienie piwnicy i HUB-a „poniżej miliona” jest możliwe tylko, jeśli **geometrię scen robicie sami w edytorze**. Jeśli Krok 0 wystarczy — koszt to ~50 tys.

## Co zrobić lokalnie, żeby nie płacić tokenami
1. **Edytor Godota zamiast AI do wyglądu.** Ściany, meble, rozstawienie świateł, kolory z palety — ręcznie, myszką. AI dostaje gotową scenę i dopisuje tylko zachowanie. (Największa oszczędność: ~40% fazy 2–3.)
2. **Skrypt konwertujący dane, uruchomiony raz.** `src/data/*.js` → JSON w przeglądarce (strona `tools/export_data.html` robi `import()` każdego pliku i `JSON.stringify`). Zero tokenów na 54 pliki danych.
3. **Godot headless lokalnie jako „smoke”:** `godot --headless --path godot --quit-after 300` + skrypt testowy wypisujący tylko „OK/BŁĄD + 5 linii”. Worker czyta krótki wynik zamiast zrzutów ekranu.
4. **Jeden dokument „mapa portu”** (`docs/GODOT_PORTING.md`, ~2 KB): tabela Three.js → Godot (Mesh→MeshInstance3D, PointLight→OmniLight3D, nasze collidery→StaticBody3D…), konwencje folderów, paleta. Każdy brief wskazuje ten plik zamiast kazać czytać stary kod szeroko.
5. **Najtańszy worker do powtarzalnej roboty:** `zlomiarz-quick` (Haiku) do przenoszenia prostych propów i liczb wg wzorca; Sonnet tylko do systemów; dyrygent (Opus) tylko architektura i przegląd.
6. **Jedna sesja = jedno stanowisko/miejsce = jeden PR.** Długie sesje to największy koszt (zasada z `CLAUDE.md`).
7. **Nie przepisywać 1:1.** Godot daje gotowe: kolizje, fizykę gracza, UI (`Control`), dźwięk 3D, oświetlenie wypalane. Usuwamy własny kod tych rzeczy zamiast go tłumaczyć — mniej linii do napisania.
8. **Opcjonalnie lokalny model (np. Ollama + model do kodu)** do czysto mechanicznego tłumaczenia małych funkcji JS→GDScript; wynik i tak przegląda worker. Zysk niewielki, jakość niepewna — tylko jeśli ktoś ma mocną kartę graficzną.

## Ryzyka
- Okres przejściowy: dwie gry naraz (Godot HUB + JS rajd), zapis przenoszony przez eksport/import.
- Testowanie PR wolniejsze (pobranie ZIP zamiast linku).
- Workerzy nie widzą okna Godota tak jak przeglądarki — weryfikacja przez headless + zrzuty ekranu wywołane skryptem.
- Trzeba zaktualizować `CLAUDE.md`, agentów w `.claude/agents/` i hook `pick_effort.py` pod Godota (~30–50 tys. tokenów, wliczone w fazę 1).

## Decyzje dla was
1. ~~Krok 0?~~ Pominięty, start od Fazy 1.
2. ~~Testowanie przez `.exe`?~~ **Tak** (2026-12-11): PR → Checks → `godot` → artefakt `zlomiarz-windows`.
3. ~~Kto układa sceny?~~ **Claude** (2026-12-11), z prostych brył; HUB droższy o ~150–250 tys. tokenów niż przy układaniu myszką.
