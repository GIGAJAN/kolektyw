# Postacie niezależne: wzór i sposób produkcji

Decyzja zespołu z 2026-12-11: **obecne modele postaci niezależnych są wzorem dla wszystkich nowych postaci**,
a sposób, w jaki powstały, zachowujemy i powtarzamy. Dotyczy to też przenosin na Godota.
Autor modeli: **Noze-w-zupie** (@Noze-w-zupie). Przy wątpliwościach co do wyglądu nowej postaci pytamy jego.

## Wzorcowe modele

| # | Postać | Model | Dane (kolory, warianty) | Opis |
|---|---|---|---|---|
| 1 | Kaban: gruby strażnik | `src/raid/guardModel.js` `createGuard('kaban')` | `src/data/guards.js` | `docs/NPC_RAILWAY_GUARD.md` |
| 2 | Suchar: chudy żołnierz z patrolu | `createGuard('suchar')` | jw. | jw. |
| 3 | Kapiszon: młody milicjant | `createGuard('kapiszon')` | jw. | jw. |
| 4 | Musor: stary milicjant (też dróżnik w budce) | `createGuard('musor')` | jw. | jw. |
| 5 | Kolejarz: losowy wygląd z ziarna | `src/raid/workerModel.js` `createWorker(seed)`; Godot: `godot/scripts/npc/railway_worker.gd` `RailwayWorker.create(seed)` | `src/data/railWorker.js` | `docs/NPC_RAILWAY_WORKER.md` |
| 6 | Pies podwórzowy | `src/raid/dogModel.js` `createDog()` | `src/data/guards.js` | `docs/NPC_RAILWAY_GUARD.md` |

## Jak powstaje nowa postać (kroki do powtórzenia)

1. **Najpierw opis.** Plik `docs/NPC_<NAZWA>.md` z sekcjami: kim jest, wygląd, zachowanie, co jest w szkicu,
   dźwięki, co zostało do zrobienia. Wygląd opisany słowami i liczbami (wzrost, proporcje, ubranie, twarz).
2. **Kolory tylko z palety.** Wszystkie kolory postaci w jednym obiekcie w `src/data/<postać>.js`
   (jak `GUARD_COLORS`, `WORKER_COLORS`), wzięte z palety w `docs/MOODBOARD.md`. Nowy kolor: dopisać do palety w tym samym PR.
3. **Model w kodzie, bez plików 3D.** Tylko pudełka i walce, płaskie matowe kolory (`MeshLambertMaterial`,
   `flatShading`), materiał tworzony raz na kolor i używany wielokrotnie. Kilka brył na jedną cechę, nie więcej.
4. **Charakter z proporcji, twarzy i chodu**, nie z detali: przy tak małej liczbie brył „zniszczony przez życie”
   musi wyjść z sylwetki, kilku dużych cech twarzy i sposobu chodzenia. Ciepło i nisko-poligonowo, nigdy karykatura.
5. **Warianty jako liczby w `src/data/`.** Stałe typy (jak strażnicy: `VARIANTS`) albo losowanie z ziarna
   (jak kolejarz: `rollWorkerLook`, wzrost, budowa, wiek, twarz), żeby pięciu ludzi w rzędzie dało się odróżnić z 5–10 m.
6. **Budowa pod animację.** Model patrzy w stronę +z. Grupy: całość → `body` (podskok przy chodzie) →
   `upper` (zgięcie w biodrach). Funkcje `animate…(model, dt, moving, speedScale)` i pozy (`setWorkerPose`, `setSeated`…).
7. **Strona podglądu w `tools/`** (jak `tools/guard-room.html`, `tools/worker-room.html`): wszystkie pozy, prędkości
   chodu, rząd kilku wariantów. Na niej zespół ocenia postać, oglądając ją, zanim trafi do rajdu.
8. **Zrzuty szkicu w `docs/img/`** (jak `worker-draft-*.png`) do PR, żeby dało się ocenić wygląd bez uruchamiania.
9. **Dopiero potem w grze:** AI, wzrok i dźwięki w osobnych plikach (`workerAI.js`, `workerSight.js`, `sounds/…`).

## Godot

Przy przenosinach te postacie przenosimy **1:1 z kodu** (pudełka → `BoxMesh`, walce → `CylinderMesh`, kolory z `Palette`),
a nie podmieniamy na gotowe paczki. Gotowe postacie i ręce (np. „Characters PSX”, „PSX Survivor Hands”
z `docs/GODOT_ASSET_CANDIDATES.md`) wchodzą tylko po wspólnej decyzji i jeśli pasują do tego wzoru.

Postać budujemy z prostych brył, a potem sklejamy je w jedną siatkę na każdą ruchomą część, z kolorami zapisanymi
w siatce (`GuardGfx.merge_parts`, #594): dzięki temu gra rysuje ją dużo taniej. Część, którą coś później przesuwa,
chowa albo przełącza, musi zostać osobno. Postać ma też limit odległości rysowania (60 m + 5 m z `shells.json`, `streaming`).
