# Potencjalne assety do zajumania (Godot)

Robocza lista gotowych paczek do portu na Godota (#385). **Nic z tego nie jest jeszcze w grze.**
Każdy z nas przegląda listę i odhacza to, co bierze. Opisy są tylko z nazw paczek: strony trzeba otworzyć samemu.

Przy każdej pozycji sprawdź:
1. **Licencja**: czy wolno użyć w naszej grze (także darmowej, na GitHub Pages / w buildzie).
2. **Moodboard** (`docs/MOODBOARD.md`): czy wygląd pasuje do palety i do "What we avoid".
3. **Godot 4.8**: czy działa w naszej wersji.

## Klimat, shadery, zestawy startowe
- [ ] [Retro survival horror atmosphere (Godot 4)](https://polygrid-interactive.itch.io/give-your-godot-4-game-an-instant-retro-survival-horror-atmosphere-in-seconds)
- [ ] [godot-ps1](https://github.com/ben-forster/godot-ps1)
- [ ] [Godot PSX Starter Kit](https://druid-cz.itch.io/godot-psx-starter-kit)
- [ ] [PSX Horror Starter Kit (free)](https://leckie1989.itch.io/psx-horror-starter-kit-free)
- [ ] [Retro Horror Kit](https://3dexter.itch.io/retrohorrorkit)
- [x] [Godot Menu Kit, PS2 style](https://mfsch.itch.io/godot-menu-kit-ps2-style)

## Postacie i ręce
- [ ] [Characters PSX](https://elbolilloduro.itch.io/characters-psx)
- [x] [PSX Survivor Hands](https://lesed.itch.io/psx-survivor-hands)

## Miejsca
- [ ] [Sewers](https://elbolilloduro.itch.io/sewers)
- [ ] [PSX Metro](https://zenthrall.itch.io/psx-metro)
- [ ] [3D Retroworld](https://mutum-studios.itch.io/3d-retroworld)

## Wnętrza i meble
- [x] [Retro Interior Pack (kkryy)](https://kkryy.itch.io/retro-interior-pack)
- [ ] [PSX Retro Interior Pack (dissonantvoid)](https://dissonantvoid.itch.io/psx-retro-interior-pack)
- [x] [PSX Furniture 1](https://gravyassets.itch.io/psx-furniture-1)

## Paczki mieszane i tekstury
- [x] [PSX Ultra Mid Budget](https://slopmaster.itch.io/psx-ultra-mid-budget)
- [ ] [Giga PSX-style lowpoly assets](https://jamzuz.itch.io/giga-psx-style-inspired-lowpoly-assets)
- [ ] [Grime Atlas 256 (free PS1 textures)](https://retrofleshed.itch.io/grime-atlas-256-free-ps1-textures)

## Na co uważać (z moodboardu)
- **Styl PS1 pasuje**: gra już ma tryb "Styl retro (PS1)" z pikselami i ditheringiem.
- **Ręce i postacie** (GIGAJAN wybrał PSX Survivor Hands: wymaga wspólnej decyzji i zmiany moodboardu przed importem): moodboard mówi, że ręce gracza to zawsze płaskie bryły bez tekstur, a ludzie są z prostych brył w naszej palecie. Teksturowane postacie / ręce = najpierw wspólna decyzja i zmiana moodboardu.
- **Menu w stylu PS2** (GIGAJAN wybrał Menu Kit: najpierw decyzja, bo moodboard każe trzymać menu ostre): wg moodboardu menu i HUD zostają ostre, pikseloza jest tylko w obrazie 3D.
- **Tekstury i meble**: mogą wymagać przemalowania na naszą paletę (wyblakłe, rdzawe, szare) albo dopisania kolorów do palety.
- **Metro i kanały**: nowe miejsca, których nie ma w moodboardzie: trzeba je tam dopisać, zanim wejdą do gry.
