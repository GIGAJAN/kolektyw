# Depot 6 data index (generated, do not edit)

Regenerate: `godot --headless --path godot -s res://tools/depot6_index.gd` (the test `depot6_index_test.gd` fails when this page is stale).
Coordinates: x west→east, z south→north, y up, metres, rounded to 0.1. `Lnnn` = line in that file: read only that part with `sed -n`.
`in X` = the centre lies inside building X (ITEMS of every buildings.json). Track points are never listed: only count, start→end.

## alertness.json (107 lines)
_comment@1 "How depot 6 wak…" · time@2 D4 · points@8 D11 · levels@21 D4 · calm@27 D4 · gaps@33 D12 · routes@47 D4 · lines@53 D7 · sounds@62 D10
effectDelay@93 4 · _effectDelay@94 "seconds between…" · effects@95 D4 · caps@101 D3

## areas.json (1175 lines)
AREAS@1 L15 · CHANGES@147 L18 · CROSSINGS@167 L0 · FENCES@168 L3 · GAME_NOTES@328 L7 · LOGISTICS@337 L9 · NOTES@348 L16 · PATHS@485 L16 · PIPES@681 L4
ROADS@735 L21 · TREES@1032 L17 · VEHICLES@1102 L6
### FENCES (3)
- water · L171 · mesh · x 38…98 · z 134…154 · 5 pts 38,134→38,134 · in suw
- works · L176 · x -98…27 · z 12.8…155 · 5 pts -98,12.8→-98,12.8 · in kuznia
- yard · L261 · x 56…98 · z 22…55 · 5 pts 56,22→56,22 · in magazyn
### PATHS (3)
- wild · L573 · x 34.5…100 · z 86.9…90.2 · 10 pts 34.5,90.2→100,89.2
- wildGarages · L668 · x 59…63 · z 77.2…90.1 · 4 pts 59.5,77.2→63,90.1
- wildWagons · L675 · x 63…66 · z 90.1…95.5 · 3 pts 63,90.1→66,95.5
### ROADS (21)
- alley · L916 · alejka 7,5 m · x 34…72 · z 63.5…71
- coal · L850 · x 8…10 · z 71.5 · 2 pts
- forge · L864 · x -27.5 · z 91.2…102 · 2 pts
- foundry · L828 · x -60…-6 · z 130…143.5 · 4 pts -60,143.5→-6,130 · in odlewnia
- north · L791 · x -59 · z 105…156 · 2 pts
- oil · L805 · x 13 · z 105…133 · 2 pts
- oilTurn · L819 · x -6…10 · z 127…133
- outer · L888 · x 31.5 · z 33…156 · 2 pts
- ring · L738 · x -94…56 · z 33…105 · 6 pts -94,105→56,48.5 · in table
- shedRoad · L982 · x 22.5…86 · z -34.5 · 2 pts
- shedStub1 · L1005 · x 63 · z -32…-28 · 2 pts
- shedStub2 · L1019 · x 84 · z -32…-30 · 2 pts
- station · L960 · x -22.5…22.5 · z -41…-24.5 · 4 pts -22.5,-41→22.5,-41
- turnGar · L926 · zawracanie · x 72…86 · z 59.7…74.7
- turnSW · L878 · plac manewrowy · x -97…-68 · z 14.5…21.5
- turnShed · L996 · x 86…97 · z -38.5…-30.5
- water · L902 · x 31.5…64 · z 139 · 2 pts
- west · L768 · x -95 · z 18…105 · 2 pts
- westTurn · L782 · x -93…-90.5 · z 98…102
- yardRoad · L936 · x 56…82 · z 48.5 · 2 pts
- yardTurn · L950 · plac · x 82…96 · z 43…54
### VEHICLES (6)
- lorryOut1 · L1153 · x 34.7…37.2 · z 110…118.5
- lorryOut2 · L1164 · x 34.7…37.2 · z 120.5…129
- lorryWorks1 · L1105 · x -10.9…-8.4 · z 110.3…117 · in parkMasz
- lorryWorks2 · L1117 · x -5.7…-3.2 · z 110.3…117 · in parkMasz
- lorryWorks3 · L1129 · x -0.5…2.1 · z 110.3…117 · in parkMasz
- lorryWorks4 · L1141 · x 4.8…7.3 · z 110.3…117 · in parkMasz

## bar.json (14 lines)
_comment@1 "The station bar…" · at@2 L3 · ry@3 180 · shellDraw@4 90 · interiorDraw@5 30 · margin@6 3 · fadeBegin@7 45 · fadeLength@8 10
_canopyLamp@9 "overrules the l…" · canopyLamp@10 D3 · _canopyGlow@11 "the lamp's ligh…" · canopyGlow@12 D4

## box_wagon.json (11 lines)
_comment@2 "The covered goo…" · bogieAt@3 4.3 · bufferFace@4 7 · hatch@5 L3 · variants@6 L3

## boxes.json (105 lines)
depot@1 L21 · BOXES@24 L6 · size@32 L3 · tools@33 D7 · snapRadius@42 0.8 · openHoldSeconds@43 1.2 · pullSeconds@44 1.5 · pullOutM@45 0.1
doorSeconds@46 0.4 · doorAngle@47 -165 · drawRangeM@48 60 · openVolume@49 0.4 · openNoise@50 D2 · pullNoise@51 D2 · wallDropM@52 0.8 · power@53 D25
walk@80 D3 · pose@81 D5 · arc@82 0 · torch@83 D8 · caption@84 D2 · words@85 D17

## buildings.json (860 lines)
BACK@1 D0 · BRIDGE@2 D2 · CHIMNEYS@31 L2 · ITEMS@43 L61 · ROOMS@824 L7 · TANKS@833 L3 · _parts@850 L7
### BRIDGE (2)
- stairsN · L12 · x 32.4…41.4 · z 19.2…21
- stairsS · L21 · x 22.6…30.6 · z -7…-5.2 · in peron
### ITEMS (53)
- bar · L710 · oldObj/bar ПРОМИЛЬЧИК · x -23.4…-14 · z -19.9…-13
- biuro · L198 · new/BIURO ZAKŁADU · x -95.5…-63.5 · z 140.5…152.5
- budka · L758 · oldObj/budka · x 33.5…38.5 · z -12…-8
- budkaWag · L377 · new/budka · x 61.5…66.5 · z 29…33.5
- bund · L313 · bund/zbiorniki oleju napędowego … · x -8…24 · z 134…152
- dworzec · L687 · oldObj/dworzec · x -12.3…12.3 · z -13…-5
- dystr · L300 · oldObj · x 2…3.4 · z 125.6…126.8 · in parkMasz
- g1_0 · L498 · new · x 40…43 · z 57.7…63.2
- g1_1 · L509 · new · x 43…46 · z 57.7…63.2
- g1_2 · L520 · new · x 46…49 · z 57.7…63.2
- g1_3 · L531 · new · x 49…52 · z 57.7…63.2
- g1_4 · L542 · new · x 52…55 · z 57.7…63.2
- g1_5 · L553 · new · x 55…58 · z 57.7…63.2
- g1_6 · L564 · new · x 58…61 · z 57.7…63.2
- g1_7 · L575 · new · x 61…64 · z 57.7…63.2
- g1_8 · L586 · new · x 64…67 · z 57.7…63.2
- g1_9 · L597 · new · x 67…70 · z 57.7…63.2
- g2_0 · L399 · new · x 40…43 · z 71.3…76.7
- g2_1 · L410 · new · x 43…46 · z 71.3…76.7
- g2_2 · L421 · new · x 46…49 · z 71.3…76.7
- g2_3 · L432 · new · x 49…52 · z 71.3…76.7
- g2_4 · L443 · new · x 52…55 · z 71.3…76.7
- g2_5 · L454 · new · x 55…58 · z 71.3…76.7
- g2b_0 · L465 · new · x 61…64 · z 71.3…76.7
- g2b_1 · L476 · new · x 64…67 · z 71.3…76.7
- g2b_2 · L487 · new · x 67…70 · z 71.3…76.7
- garMur · L645 · oldObj/garaże · x 86…92 · z 59.7…74.7
- lokomotywownia · L774 · new/LOKOMOTYWOWNIA · x 56…96 · z -28…-9.5
- magazyn · L340 · oldObj/magazyn (obecny, przesunięt… · x 67…95 · z 32…44.5
- nastawnia · L729 · oldObj/nastawnia · x -90…-84 · z -14…-8
- odlewnia · L142 · new/ODLEWNIA · x -46…-22 · z 109…140
- osadniki · L634 · basin/osadniki · x 40…60 · z 143…152.5
- parkMasz · L278 · lot/park maszyn · x -12…8.5 · z 109.5…126.5
- parkOs · L255 · lot/parking · x -56.5…-51 · z 147…153.5
- peron · L656 · platform/peron (+16 m na wschód) · x -35…33.5 · z -7.2…-1.7
- piasek · L176 · lot/zasieki piasku · x -50…-41 · z 147…153
- piaskownica · L814 · new/piaskownica · x 80…88 · z -30…-24 · in lokomotywownia
- placZlomu · L266 · lot/plac złomu · x -21.5…-13 · z 110…126
- pompownia · L289 · new/pompownia · x 17…22 · z 128…132.5
- portiernia · L120 · new/portiernia · x 19…23 · z 38…42
- rampa · L365 · dock/rampa · x 78…95 · z 27.9…32
- sklBlach · L187 · lot/skład blach · x -39…-28 · z 147…153
- sklSzyn · L98 · lot/skład szyn (stojaki 28 m, r… · x -4…24 · z 20.5…24.5
- skrzydlo · L699 · oldObj/skrzydło dworca · x -4.5…4.5 · z -18…-13
- sprez · L131 · new/sprężarkownia · x -54…-48 · z 112…118
- suw · L619 · new/stacja uzdatniania wody · x 67…91 · z 138…149
- table · L70 · table/PRZESUWNICA 26 m · x -32…-6 · z 14.3…71.5
- tankH · L328 · tank · x -5…9 · z 135.5…138.5 · in bund
- trafo · L86 · oldObj/stacja · x -50…-44 · z 14.5…20
- waga · L388 · scale/waga wagonowa · x 63…75 · z 24.6…27.4
- wegiel · L109 · oldObj/skład węgla · x -4…8 · z 69…74
- wezel · L608 · new/węzeł ciepłowniczy · x 90.5…97.5 · z 80…85.4
- wieza · L741 · oldObj/wieża ciśnień · x -52.5…-47.5 · z -19.5…-14.5

## bus_stop.json (17 lines)
_comment@1 "The old concret…" · at@2 L3 · face@3 "S" · _at@4 "Origin of the b…" · slab@5 L6 · _slab@6 "Boxes are [x0, …" · solids@7 D7

## canteen_rooms.json (218 lines)
_comment@1 "The rooms of th…" · GREEN_DOOR@2 L2 · GROUPS@3 D5 · ROOMS@59 L5

## catenary.json (52 lines)
_comment@1 "Overhead tracti…" · _supportsComment@2 "kind: mast = co…" · supports@3 L22 · _linesComment@27 "The wires, from…" · lines@28 L5 · hang@35 D7
parts@39 D26 · look@46 D11
### supports (22)
- B1 · L21 · mast · x -5.4 · z 20.1 · y 6
- B2 · L22 · mast · x -0.5 · z 20.1 · y 6
- B3 · L23 · mast · x 27 · z 19.4 · y 6
- B4 · L24 · mast · x 29.2 · z 18.4 · y 6
- E1 · L14 · mast · x 54 · z -3.1
- E2 · L15 · mast · x 54 · z 5
- E3 · L16 · lattice · x 84 · z 4.6
- E4 · L17 · mast · x 91 · z -3.1
- E5 · L18 · lattice · x 111 · z -3.1
- H1 · L25 · wall · x 96 · z -13 · y 6.5 · in lokomotywownia
- H2 · L26 · wall · x 96 · z -19 · y 6.5 · in lokomotywownia
- K1 · L13 · bridge · x 31.5 · z 0 · y 6
- P1 · L12 · portal · x 14 · z -8.5…14
- S1 · L19 · mast · x 104 · z -16
- S2 · L20 · lattice · x 111 · z -16
- W1 · L5 · lattice · x -111 · z -3.1
- W2 · L6 · mast · x -96 · z -3.1
- W3 · L7 · lattice · x -92 · z 4.2
- W4 · L8 · mast · x -62 · z -3.1
- W5 · L9 · mast · x -62 · z 5.6
- W6 · L10 · mast · x -44 · z -3.1
- W7 · L11 · mast · x -44 · z 8

## character.json (40 lines)
_comment@1 "Depot 6 'charac…" · mapResolution@2 0.5 · margin@3 4 · profiles@4 D8 · buildings@14 D19 · indoorKinds@23 L4 · sources@24 L3
oilAlongTracks@29 D5 · shader@30 D27

## coach.json (10 lines)
_comment@2 "The passenger c…" · bogieAt@3 8.5 · bufferFace@4 12.3 · variants@5 L3

## entries.json (11 lines)
_comment@1 "Where a trip to…" · entries@2 L6

## flat_wagon.json (13 lines)
_comment@2 "The flat wagon …" · bogieAt@3 4.3 · bufferFace@4 7 · variants@5 L3 · wrecks@10 L1

## foundry_windows.json (23 lines)
_comment@1 "The see-through…" · glass@2 0.2 · windows@2 L17 · round@20 L2

## foundry_zone.json (69 lines)
_comment@1 "Depot 6 scrap y…" · doorFront@2 2.5 · doorSide@3 0.3 · ladderFoot@4 1.2 · gap@5 0.2 · obstacles@6 L2 · keepOut@7 L3 · yard@12 D8
farm@29 D11 · pumpHouse@53 D4 · pipes@59 D4
### keepOut (3)
- bundGapLane · L10 · x 6.6…9.4 · z 129…135.8
- bundSouthLane · L11 · x 9…23 · z 134…135.8 · in bund
- dispenserLane · L9 · x 1.4…4.4 · z 122…127.6 · in parkMasz

## garages.json (16 lines)
_comment@1 "Depot 6 stage 6…" · seed@2 "garages-b1" · leaf@3 D3 · car@4 D5 · freeInside@5 1 · rows@6 L3 · brick@11 D12

## geometry.json (1 lines)

## gondola.json (9 lines)
_comment@2 "The open wagon …" · bogieAt@3 4.3 · bufferFace@4 7 · variants@5 L2

## ground.json (45 lines)
_comment@1 "Depot 6 ground …" · pxPerM@2 4 · margin@3 16 · bands@4 6 · track@5 D3 · road@6 D6 · bend@7 D5 · path@8 D3 · areaSpill@9 D4 · door@10 D6
apron@11 D10 · coal@12 D7 · oil@13 D9 · puddle@14 D9 · fenceGate@15 D2 · crossing@16 D11 · blend@17 D16 · shader@33 D25

## guards.json (292 lines)
_comment@1 "Depot 6 patroll…" · enabled@2 true · count@3 4 · night@4 true · _night@5 "true = torch on…" · tuning@6 D20 · places@26 D4 · pois@32 L9
bribe@171 D7 · guards@184 L4

## hall_clanks.json (27 lines)
_comment@1 "Something metal…" · near@2 25 · gap@3 L2 · maxPerRaid@4 3 · minDist@5 15 · maxDist@6 45 · retry@7 20 · calmAfter@8 12 · guardClear@9 15
volume@10 0.4 · unit@11 6 · max@12 80 · pitchJitter@13 0.1 · lift@14 0.1 · machine@15 D10 · halls@20 D4
### halls (4)
- halaLok · L23 · x -88…-34 · z 57.2…73.2
- halaWag · L22 · x -88…-34 · z 31.5…52.3
- odlewnia · L25 · x -46…-22 · z 109…140
- warsztaty · L24 · x -88…-42 · z 73.2…95.2

## halls/halaLok/buildings.json (42 lines)
ITEMS@1 L1
### ITEMS (1)
- halaLok · L4 · old/HALA LOKOMOTYW (obecna, obr… · x -88…-34 · z 57.2…73.2

## halls/halaLok/interiors.json (629 lines)
halls@1 D1

## halls/halaLok/levels.json (174 lines)
ELEVATED@1 L4 · LADDERS@97 L2 · STAIRS_UP@133 L3
### ELEVATED (4)
- galLok · L4 · galeria brygadzisty · x -88…-49 · z 70…75 · h 4 · in halaLok
- podSwL · L69 · podest pod świetlikiem (#61… · x -86.4…-84.4 · z 71.6…72.4 · h 9 · in halaLok
- pomLok · L39 · pomost dachowy · x -78…-40 · z 62.4…65.6 · h 3.2 · in halaLok
- suwLok · L50 · chodnik suwnicy · x -88…-34 · z 72.4…73.2 · h 9 · in halaLok
### LADDERS (2)
- drLok · L100 · x -87.5…-86.7 · z 71.6…72.4 · to 9 · in halaLok
- drSwL · L113 · x -86.2…-85.4 · z 72.2…73 · to 10.2 · in halaLok
### STAIRS_UP (3)
- stGalE · L161 · x -49…-44 · z 73.5…75 · to 4 · in warsztaty
- stGalW · L148 · x -87.8…-86.2 · z 65…70 · to 4 · in halaLok
- stLok · L136 · x -84…-78 · z 63.1…64.9 · to 3.2 · in halaLok

## halls/halaLok/loot.json (70 lines)
depot@1 L6

## halls/halaWag/buildings.json (55 lines)
ITEMS@1 L1
### ITEMS (1)
- halaWag · L4 · hall/HALA WAGONOWA, dach szedowy · x -88…-34 · z 31.5…52.3

## halls/halaWag/interiors.json (410 lines)
halls@1 D1

## halls/halaWag/levels.json (138 lines)
ELEVATED@1 L4 · LADDERS@77 L2 · STAIRS_UP@111 L2
### ELEVATED (4)
- podSwW · L49 · podest pod świetlikiem (#61… · x -86.4…-84.4 · z 49.7…51.5 · h 7.7 · in halaWag
- pomWag1 · L4 · pomost · x -78…-40 · z 36.9…40.1 · h 3.8 · in halaWag
- pomWag2 · L15 · pomost · x -78…-40 · z 43.9…47.1 · h 3.8 · in halaWag
- suwWag · L26 · x -88…-34 · z 51.5…52.3 · h 8 · in halaWag
### LADDERS (2)
- drSwW · L91 · x -86.2…-85.4 · z 49.9…50.7 · to 10.2 · in halaWag
- drWag · L80 · x -87.5…-86.7 · z 50.7…51.5 · to 8 · in halaWag
### STAIRS_UP (2)
- stWag1 · L114 · x -84…-78 · z 37.6…39.4 · to 3.8 · in halaWag
- stWag2 · L126 · x -84…-78 · z 44.6…46.4 · to 3.8 · in halaWag

## halls/halaWag/loot.json (67 lines)
depot@1 L6

## halls/kuznia/buildings.json (62 lines)
ITEMS@1 L2
### ITEMS (2)
- kuznia · L4 · hall/kuźnia, · x -42…-24 · z 73.2…91.2
- socjal · L43 · hall/pom. socjalne · x -42…-31 · z 91.2…97.2

## halls/kuznia/interiors.json (3 lines)
halls@1 D0

## halls/kuznia/loot.json (37 lines)
depot@1 L3

## halls/lakiernia/buildings.json (34 lines)
ITEMS@1 L1
### ITEMS (1)
- lakiernia · L4 · hall/LAKIERNIA (ściana ogniowa, … · x -88…-34 · z 23…31.5

## halls/lakiernia/interiors.json (433 lines)
halls@1 D1

## halls/lakiernia/levels.json (53 lines)
ELEVATED@1 L2 · LADDERS@25 L1 · STAIRS_UP@38 L1
### ELEVATED (2)
- pomLakN · L15 · x -76…-40 · z 29.9…31.1 · h 3 · in lakiernia
- pomLakS · L4 · pomost lakierniczy · x -76…-40 · z 23.3…26.1 · h 3 · in lakiernia
### LADDERS (1)
- drLak · L28 · x -76.8…-76 · z 30.2…31 · to 3 · in lakiernia
### STAIRS_UP (1)
- stLak · L41 · x -82…-76 · z 23.4…25.2 · to 3 · in lakiernia

## halls/lakiernia/loot.json (37 lines)
depot@1 L3

## halls/tyly/buildings.json (323 lines)
ITEMS@1 L1 · BACK@182 D5
### ITEMS (1)
- zaplecze · L4 · hall · x -88…-34 · z 52.3…57.2

## halls/tyly/levels.json (33 lines)
ELEVATED@1 L1 · STAIRS_UP@18 L1
### ELEVATED (1)
- antZap · L4 · x -60…-34 · z 52.3…57.2 · h 4 · in zaplecze
### STAIRS_UP (1)
- stZap · L21 · x -43.6…-38.4 · z 52.6…53.8 · to 4 · in zaplecze

## halls/warsztaty/buildings.json (355 lines)
ITEMS@1 L2 · ANNEX@55 D10 · STRIP@121 D14
### ITEMS (2)
- przybudowka · L4 · old/przybudówka (obecna) · x -88…-42 · z 95.2…100.2
- warsztaty · L24 · old/warsztaty, dach „piła” (obe… · x -88…-42 · z 73.2…95.2
### STRIP (1)
- roofDoor · L139 · x -46.9…-42.4 · z 93.2…95 · in warsztaty

## halls/warsztaty/interiors.json (131 lines)
halls@1 D1

## halls/warsztaty/levels.json (200 lines)
ELEVATED@1 L6 · LADDERS@107 L1 · STAIRS_UP@130 L5
### ELEVATED (6)
- dachPrz · L76 · dach przybudówki (podłoga: … · x -88…-42 · z 95.2…100.2 · h 6.3 · in przybudowka
- podDach · L90 · podest przed drzwiami na da… · x -45.4…-43.6 · z 95.2…96.2 · h 7 · in przybudowka
- warBal · L34 · balkon od hali · x -88…-42 · z 87.2…88.2 · h 3.5 · in warsztaty
- warBalL · L59 · podest schodów balkonu · x -51.4…-50 · z 85.4…87.2 · h 3.5 · in warsztaty
- warP1 · L4 · pas służbowy +3,5 · x -88…-42 · z 88.2…95.2 · h 3.5 · in warsztaty
- warP2 · L19 · pas służbowy +7 · x -88…-42 · z 88.2…95.2 · h 7 · in warsztaty
### LADDERS (1)
- drHal · L110 · x -60.4…-59.6 · z 95.4…96.2 · to 12.5 · in przybudowka
### STAIRS_UP (5)
- stDach · L172 · x -45.4…-43.6 · z 96.2…98.8 · to 7 · in przybudowka
- stPow · L186 · x -51.6…-50.4 · z 100.2…102.3 · to 6.3 · in przybudowka
- stWar1 · L145 · x -74…-69 · z 93.4…94.9 · to 3.5 · in warsztaty
- stWar2 · L158 · x -74…-69 · z 91.8…93.3 · to 7 · in warsztaty
- stWarB · L133 · x -50…-44 · z 85.4…87.2 · to 3.5 · in warsztaty

## halls/warsztaty/loot.json (268 lines)
depot@1 L28

## halls/works/buildings.json (17 lines)
_comment@1 "The new works b…" · ITEMS@2 L12
### ITEMS (12)
- dyspoz · L13 · new/dyspozytornia · x 19.5…25.5 · z 113…119
- elektrownia · L5 · new/elektrownia · x -3…8 · z 76…93
- garCiez · L12 · new/garaże · x 17.5…25.5 · z 90…113
- halaWoz · L10 · new/hala wózków · x -4…8.5 · z 26…55
- halaWoz_N · L11 · new/hala wózków, zaplecze · x -4…4 · z 55…60
- kotlarnia · L4 · new/kotlarnia · x -14…-3 · z 76…100
- laznia · L15 · new/łaźnia · x 19.5…25.5 · z 73…81
- nastElek · L6 · new/nastawnia elektrowni · x -3…3.5 · z 93…100
- sklad2 · L7 · new/magazyn z modelarnią · x -96…-78 · z 109…131
- sklad2_N · L9 · new/magazyn, skrzydło północne · x -78…-65 · z 125…131
- sklad2_S · L8 · new/magazyn, skrzydło południowe · x -78…-65 · z 109…115
- stolowka · L14 · new/stołówka · x 17.5…25.5 · z 51…73

## halls/works/levels.json (34 lines)
ELEVATED@1 L18 · LADDERS@21 L10
### ELEVATED (18)
- eleB1 · L14 · kładka między mostkami, por… · x 5.3…6.3 · z 85…88.3 · h 8 · in elektrownia
- eleB2 · L18 · kładka przy wciągniku, porę… · x -1.4…4.6 · z 79.9…80.7 · h 12.5 · in elektrownia
- eleG1 · L19 · podest wciągnika, wschód · x 4.6…7.7 · z 79.8…80.8 · h 12.5 · in elektrownia
- eleG2 · L17 · podest wciągnika, zachód · x -2.7…-1.4 · z 79.8…84.2 · h 12.5 · in elektrownia
- eleP1 · L13 · mostek z rurą, cały · x -1.4…7.7 · z 84…85 · h 8 · in elektrownia
- eleP2E · L16 · mostek z rurą, zerwany, śle… · x 5.2…7.7 · z 88.3…89.3 · h 8 · in elektrownia
- eleP2W · L15 · mostek z rurą, zerwany, śle… · x -1.4…-0.6 · z 88.3…89.3 · h 8 · in elektrownia
- eleW · L12 · galeria nad szatniami · x -2.7…-1.4 · z 82…92.6 · h 8 · in elektrownia
- kotB1 · L6 · kładka między mostkami, por… · x -11.9…-11 · z 86.3…88.9 · h 7 · in kotlarnia
- kotB2 · L10 · kładka przy wciągniku, porę… · x -10.6…-4.6 · z 93.1…93.9 · h 10.4 · in kotlarnia
- kotE · L3 · galeria przy ścianie elektr… · x -4.6…-3.4 · z 84.6…92 · h 7 · in kotlarnia
- kotG1 · L11 · podest wciągnika, zachód · x -13.7…-10.6 · z 93…94 · h 10.4 · in kotlarnia
- kotG2 · L9 · podest wciągnika, wschód · x -4.6…-3.4 · z 86…94 · h 10.4 · in kotlarnia
- kotP1 · L5 · mostek z rurą, cały · x -13.7…-4.6 · z 85.3…86.3 · h 7 · in kotlarnia
- kotP2E · L8 · mostek z rurą, zerwany, śle… · x -5…-4.6 · z 88.9…89.9 · h 7 · in kotlarnia
- kotP2W · L7 · mostek z rurą, zerwany, śle… · x -13.7…-10.7 · z 88.9…89.9 · h 7 · in kotlarnia
- kotPod · L4 · podest za drzwiami z pomostu · x -13.7…-12 · z 83.5…85.3 · h 5 · in kotlarnia
- wozSuw · L20 · pomost suwnicy · x -2.3…6.8 · z 44.4…45.6 · h 5.6 · in halaWoz
### LADDERS (10)
- drEle0 · L28 · x 1…1.6 · z 86.2…86.8 · to 3.1 · in elektrownia
- drEleG · L30 · x -2.3…-1.7 · z 84.5…85.1 · to 12.5 · in elektrownia
- drEleW · L29 · x -2.3…-1.7 · z 81.1…81.7 · to 8 · in elektrownia
- drKot0 · L23 · x -7.1…-6.5 · z 93.7…94.3 · to 3.1 · in kotlarnia
- drKotE · L26 · x -4.3…-3.7 · z 92.3…92.9 · to 7 · in kotlarnia
- drKotG · L27 · x -4.3…-3.7 · z 85.1…85.7 · to 10.4 · in kotlarnia
- drKotP · L24 · x -12…-11.2 · z 83.7…84.5 · to 5 · in kotlarnia
- drKotPg · L25 · x -12.9…-12.1 · z 84.5…85.3 · to 7 · in kotlarnia
- drSuwE · L32 · x 6.8…7.4 · z 44.7…45.3 · to 5.6 · in halaWoz
- drSuwW · L31 · x -2.9…-2.3 · z 44.7…45.3 · to 5.6 · in halaWoz

## heat_node.json (119 lines)
_comment@1 "The old heat no…" · _pieces@2 "piece, at = [x,…" · outside@3 L14 · inside@19 L16 · _solids@37 "Plain boxes [x0…" · solids_outside@38 L14
solids_inside@54 L9 · _shadow@65 "The meshes of t…" · shadow@66 L8 · _growth@76 "The thicket tha…" · growth@77 D13 · _steam@113 "A thin wisp out…"
steam@114 D9

## heat_sounds.json (17 lines)
_comment@1 "The quiet near …" · ear@2 1.6 · thicket@3 L4 · emitters@4 D5 · _radio@11 "In the cellar, …" · radio@12 D9

## heat_traces.json (30 lines)
_comment@1 "What the scrap …" · first@2 D4 · sets@3 D5 · _traces@10 "piece (tools/ba…" · traces@11 D9 · _tally@22 "His strokes on …" · tally@23 D4
_smoke@24 "Over fresh ash:…" · smoke@25 D9

## infra.json (117 lines)
_comment@1 "Small dead infr…" · _poles@2 "id, x, z, lean …" · poles@3 L7 · _hooks@12 "where a wire en…" · hooks@13 L2 · _wires@14 "[from, side, to…"
wires@15 L8 · torn@21 L4 · _pieces@27 "[piece, x, z, d…" · pieces@28 L28 · _hut@36 "a railwaymen's …" · hut@37 D5 · _channel@50 "the troughs fro…"
channel@51 L5 · _steps@58 "the logs up the…" · steps@59 L7 · _feet@60 "old grass stand…" · feet@61 L50 · _north@70 "the way through…" · north@71 D4
growSeed@84 1148 · _solids@85 "[x0, x1, y0, y1…" · solids@86 L29 · _keep_clear@97 "[x0, x1, z0, z1…" · keep_clear@98 L8 · _paths@99 "trodden paths p…"
paths@100 L10 · _bare@112 "bare earth on t…" · bare@113 L11 · _mud@114 "wet black spots…" · mud@115 L2
### poles (7)
- pole0 · L5 · x -28 · z -11.5 · h 6.5
- pole1 · L6 · x -41 · z -11 · h 6.4
- pole2 · L7 · x -54 · z -10.8 · h 6.5
- pole3 · L8 · x -67 · z -10.6 · h 6.5
- pole4 · L9 · x -79.5 · z -10.8 · h 6.2
- pole5 · L10 · x 58.4 · z 86.5 · h 6
- pole6 · L11 · x 75.4 · z 82.8 · h 6.2
### north (2)
- pole7 · L74 · x 56.4 · z 103.2 · h 7.2
- pole8 · L75 · x 55.6 · z 116.4 · h 6.6
### paths (10)
- bench · L103 · x -57.9…-55 · z -29…-22.5 · 6 pts -55,-22.5→-57.9,-29
- bridge · L105 · x -57.2…-56.8 · z -8.7…-3.6 · 3 pts -57.2,-8.7→-56.8,-3.6
- graveyard · L107 · x 57.8…91.8 · z 95.5…133.6 · 16 pts 66,95.5→91.8,133.6
- graveyard_road · L108 · x 34.2…58.1 · z 104…105.4 · 4 pts 34.2,104→58.1,104.5
- hut · L106 · x -72.4…-70.9 · z -14.8…-8.3 · 4 pts -70.9,-8.3→-72.4,-14.8
- pond · L109 · x 24.6…31 · z -33.2…-30.6 · 5 pts 24.6,-33.2→31,-30.6
- pond_north · L110 · x 31.3…46.5 · z -30.5…-14.9 · 13 pts 31.3,-30.5→46.5,-22.6
- pond_shore · L111 · x 24.2…26.3 · z -21.6…-21 · 3 pts 24.2,-21→26.3,-21.6
- station · L102 · x -55…-24.5 · z -22.5…-20.3 · 7 pts -24.5,-22.5→-55,-22.5
- tower · L104 · x -83…-55 · z -22.5…-7.7 · 11 pts -55,-22.5→-83,-7.7

## infra_north_wires.json (2 lines)
_comment@1 "Written by tool…" · mid@1 L1

## infra_wires.json (2 lines)
_comment@1 "Written by tool…" · mid@1 L8

## interiors.json (620 lines)
_comment@1 "Depot 6 hall in…" · ps1@2 D3 · inset@15 0.5 · headroom@16 0.8 · keepOut@17 D7 · defs@26 D29 · mercury@176 D8 · halls@220 D5 · _parts@612 L5
### halls (2)
- odlewnia · L225 · x -46…-22 · z 109…140
- sprez · L479 · x -54…-48 · z 112…118

## lamps.json (61 lines)
_comment@1 "Depot 6 sodium …" · dead@2 0.3 · model@3 D12 · light@4 D12 · flicker@5 D5 · waking@6 D6 · platform@7 D5 · office@20 D14 · gatehouse@28 D13
moon@37 D9 · lamps@43 L15

## levels.json (480 lines)
ELEVATED@1 L30 · FIRE_WALLS@185 L1 · LADDERS@200 L14 · STAIRS_UP@279 L16 · UNDER@342 D4 · VERTICAL@448 L7 · WAGONS@457 L2 · _parts@471 L6
### ELEVATED (21)
- biuroP1 · L151 · x -92.6…-67.1 · z 140.9…152.1 · h 3.3 · in biuro
- biuroP2 · L167 · x -92.6…-67.1 · z 140.9…152.1 · h 6.6 · in biuro
- biuroS0 · L182 · spocznik · x -86.5…-84.6 · z 148…152.1 · h -1.3 · in biuro
- biuroS1 · L183 · spocznik · x -85.9…-84.6 · z 148…152.1 · h 1.7 · in biuro
- biuroS2 · L184 · spocznik · x -85.9…-84.6 · z 148…152.1 · h 5 · in biuro
- dachWag · L14 · dach wagonu na bocznicy (#7… · x -4.5…8.5 · z 15.4…18.6 · h 4.8
- dachZb · L92 · kładka po dachach zbiorników · x -6…16 · z 143.4…144.6 · h 10 · in bund
- estPow · L80 · x -51.6…-50.4 · z 99…112 · h 5.5
- kladka · L4 · kładka dla pieszych nad tor… · x 30.6…32.4 · z -7…21 · h 7.2
- kladkaOs · L114 · kładka nad osadnikami · x 40…60 · z 147.1…148.3 · h 0.8 · in osadniki
- nalewak · L103 · x 16…17 · z 127…132.5 · h 3.4
- pomG · L73 · pomost z rurami: przybudówk… · x -50.4…-0.7 · z 100.7…101.9 · h 5.3
- pomK · L78 · pomost kuźnia – kotlarnia · x -23.7…-14 · z 83.6…84.8 · h 5
- pomN · L74 · wejście z pomostu do nastaw… · x -2.4…-1 · z 100…100.7 · h 5.3
- pomO · L75 · pomost do odlewni · x -29…-27.8 · z 101.9…109 · h 5.3
- pomOw · L76 · podest w odlewni · x -29.4…-27.4 · z 109.4…111 · h 5.3 · in odlewnia
- pomPiask · L140 · pomost piaskowania · x 64…92 · z -17.3…-14.7 · h 3.5 · in lokomotywownia
- pomSuw · L127 · x 69…79.4 · z 143.9…145.1 · h 2.8 · in suw
- pomW · L77 · łącznik z pomostem sprężark… · x -50.4…-49.2 · z 101.9…103.7 · h 5.5
- suwOdl · L63 · x -45.6…-44.8 · z 112…139 · h 7 · in odlewnia
- zasyp · L52 · pomost zasypowy · x -31…-23 · z 137…139 · h 6 · in odlewnia
### LADDERS (11)
- drNal · L259 · x 16…17 · z 126.2…127 · to 3.4
- drOdl · L222 · x -44.8…-44 · z 112.2…113 · to 7 · in odlewnia
- drOdlP · L246 · x -28.8…-28 · z 111…111.8 · to 5.3 · in odlewnia
- drPiask · L269 · x 92…92.8 · z -16.4…-15.6 · to 3.5 · in lokomotywownia
- drPomK · L245 · x -20.9…-20.1 · z 84.8…85.6 · to 5
- drPomO · L244 · x -27.8…-27 · z 104.6…105.4 · to 5.3
- drPomP · L243 · x -19.4…-18.6 · z 99.9…100.7 · to 5.3
- drPomS · L242 · x -38.4…-37.6 · z 99.9…100.7 · to 5.3
- drPow · L233 · x -50.4…-49.6 · z 104…104.8 · to 5.5
- drWagR · L203 · x -5.4…-4.8 · z 16.7…17.3 · to 4.8
- drZb · L248 · x -6.8…-6 · z 143.6…144.4 · to 10 · in bund
### STAIRS_UP (10)
- stBiuro1a · L338 · x -88.9…-85.9 · z 150.3…152.1 · to 1.7 · in biuro
- stBiuro1b · L339 · x -88.9…-85.9 · z 148…149.8 · to 3.3 · in biuro
- stBiuro2a · L340 · x -88.9…-85.9 · z 150.3…152.1 · to 4.9 · in biuro
- stBiuro2b · L341 · x -88.9…-85.9 · z 148…149.8 · to 6.6 · in biuro
- stBiuroP1 · L336 · x -88.9…-86.5 · z 150.3…152.1 · to -1.3 · in biuro
- stBiuroP2 · L337 · x -88.9…-86.5 · z 148…149.8 · to 0 · in biuro
- stKladkaN · L289 · x 32.4…41.4 · z 19.2…21 · to 7.2
- stKladkaS · L282 · x 22.6…30.6 · z -7…-5.2 · to 7.2 · in peron
- stSuw · L321 · x 79.4…83.2 · z 143.9…145.1 · to 2.8 · in suw
- stZasyp · L310 · x -23…-14.5 · z 137.2…139 · to 6
### UNDER (8)
- kanTok · L437 · kanał tokarki kołowej · x -86…-78 · z 75.9…78.5 · in warsztaty
- piwWezel · L424 · piwnica węzła · x 95.3…99.6 · z 80.4…85 · in wezel
- piwnica · L413 · zejście do piwnicy (drzwi z… · x -49.8…-48.7 · z 98.4…99.8 · in przybudowka
- tunel · L346 · tunel −2,5 m · x -43.6…-42 · z 34…77.2 · in zaplecze
- zejPiw · L387 · x -49.8…-44.7 · z 98.4…99.8 · in przybudowka
- zejWar · L375 · x -47.2…-42 · z 75.6…77.2 · in warsztaty
- zejWez · L399 · x 91.9…95.9 · z 83.8…85 · in wezel
- zejZap · L363 · x -43.6…-38.4 · z 54…55.2 · in zaplecze

## loot.json (683 lines)
depot@1 L96 · _parts@675 L5

## loot_roll.json (287 lines)
_comment@1 "Random loot of …" · areas@2 D14 · heavyKg@18 10 · tableY@19 L2 · cartSpots@20 L1 · exceptional@21 D2 · rare@29 D2 · boxes@38 D2
groups@39 L48 · spots@89 L195

## magazyn_yard.json (17 lines)
_comment@1 "The courtyard o…" · seed@2 12720 · ramp@3 D2 · gate@4 D3 · canopy@5 D2 · leaves@6 D8

## material_allowlist.json (24 lines)
_comment@1 "Justified excep…" · nodePrefixes@2 L11 · texturePrefixes@3 L5 · materials@4 L0 · why@5 D16

## moon_patches.json (1147 lines)
_comment@2 "Moonlight in th…" · look@3 D16 · halls@66 D6
### halls (6)
- halaLok · L519 · x -88…57.2 · z -34…73.2 · in table
- halaWag · L67 · x -88…31.5 · z -34…52.3
- lakiernia · L853 · x -88…23 · z -34…31.5
- odlewnia · L918 · x -46…109 · z -22…140
- warsztaty · L304 · x -88…73.2 · z -42…95.2 · in table
- zaplecze · L753 · x -88…52.3 · z -34…57.2

## office.json (171 lines)
_comment@1 "Depot 6 office …" · zone@2 "biuro" · seed@3 "biuro" · partColor@4 "plaster" · partT@5 0.2 · doorW@6 0.9 · doorTop@7 2.2 · floors@8 L3
_wallsComment@13 "doors: a number…" · walls@14 L10 · _solidsComment@26 "The stairwell (…" · solids@27 L0 · railings@28 L3
_ceilingsComment@33 "Concrete ceilin…" · ceilings@34 L3 · _exteriorComment@39 "The office fron…" · exterior@40 D14 · _skinComment@68 "Photo surfaces …"
skin@69 D7 · _lamperiaComment@78 "Oil paint up to…" · lamperia@79 D4 · _spacesComment@106 "Every closed sp…" · spaces@107 L29
_floorsComment@138 "Floor finishes,…" · floorLift@139 0 · floorLift0@140 0.1 · rooms@140 L8 · _propsComment@150 "Part A2: furnit…" · kinds@151 D23
keep@152 D4 · _gatehousesComment@158 "Rooms outside t…" · gatehouses@159 L3 · _barriersComment@164 "Gate barriers (…" · barrier@165 D6 · barriers@166 L2
### walls (10)
- corrN · L17 · x 147.8 · z 148
- corrS · L16 · x 145.6 · z 145.8
- crossN1 · L22 · x -78.9 · z -78.7
- crossN2 · L23 · x -73.3 · z -73.1
- crossS1 · L18 · x -86.3 · z -86.1
- crossS2 · L19 · x -80 · z -79.8
- crossS3 · L20 · x -73.7 · z -73.5
- gate · L25 · x -67.4 · z -67 · h 3.3
- stairE · L21 · x -84.6 · z -84.4
- vest · L24 · x -93 · z -92.6 · h 3.3
### ceilings (3)
- gatehouse · L38 · x -67…-63.9 · z 143.9…151.6 · y 3.9 · in biuro
- lobby · L37 · x -95.1…-93 · z 144.4…148.6 · y 3.5 · in biuro
- top · L36 · x -92.6…-67.4 · z 140.9…152.1 · y 9.8 · in biuro
### spaces (29)
- N1 f0 · L114 · x -84.4…-78.9 · z 148…152.1 · in biuro
- N1 f1 · L123 · x -84.4…-78.9 · z 148…152.1 · in biuro
- N1 f2 · L132 · x -84.4…-78.9 · z 148…152.1 · in biuro
- N2 f0 · L115 · x -78.7…-73.3 · z 148…152.1 · in biuro
- N2 f1 · L124 · x -78.7…-73.3 · z 148…152.1 · in biuro
- N2 f2 · L133 · x -78.7…-73.3 · z 148…152.1 · in biuro
- N3 f0 · L116 · x -73.1…-67.4 · z 148…152.1 · in biuro
- N3 f1 · L125 · x -73.1…-67.4 · z 148…152.1 · in biuro
- N3 f2 · L134 · x -73.1…-67.4 · z 148…152.1 · in biuro
- S1 f0 · L110 · x -92.6…-86.3 · z 140.9…145.6 · in biuro
- S1 f1 · L119 · x -92.6…-86.3 · z 140.9…145.6 · in biuro
- S1 f2 · L128 · x -92.6…-86.3 · z 140.9…145.6 · in biuro
- S2 f0 · L111 · x -86.1…-80 · z 140.9…145.6 · in biuro
- S2 f1 · L120 · x -86.1…-80 · z 140.9…145.6 · in biuro
- S2 f2 · L129 · x -86.1…-80 · z 140.9…145.6 · in biuro
- S3 f0 · L112 · x -79.8…-73.7 · z 140.9…145.6 · in biuro
- S3 f1 · L121 · x -79.8…-73.7 · z 140.9…145.6 · in biuro
- S3 f2 · L130 · x -79.8…-73.7 · z 140.9…145.6 · in biuro
- S4 f0 · L113 · x -73.5…-67.4 · z 140.9…145.6 · in biuro
- S4 f1 · L122 · x -73.5…-67.4 · z 140.9…145.6 · in biuro
- S4 f2 · L131 · x -73.5…-67.4 · z 140.9…145.6 · in biuro
- corridor f0 · L109 · x -92.6…-67.4 · z 145.8…147.8 · in biuro
- corridor f1 · L118 · x -92.6…-67.4 · z 145.8…147.8 · in biuro
- corridor f2 · L127 · x -92.6…-67.4 · z 145.8…147.8 · in biuro
- gatehouse · L137 · x -67…-63.9 · z 143.9…151.6 · in biuro
- stairwell f0 · L117 · x -92.6…-84.6 · z 148…152.1 · in biuro
- stairwell f1 · L126 · x -92.6…-84.6 · z 148…152.1 · in biuro
- stairwell f2 · L135 · x -92.6…-84.6 · z 148…152.1 · in biuro
- vestibule · L136 · x -95.1…-93 · z 144.4…148.6 · in biuro
### rooms (8)
- N1 · L147 · x -84.4…-78.9 · z 148…152.1 · in biuro
- N2 · L148 · x -78.7…-73.3 · z 148…152.1 · in biuro
- N3 · L149 · x -73.1…-67.4 · z 148…152.1 · in biuro
- S1 · L143 · x -92.6…-86.3 · z 140.9…145.6 · in biuro
- S2 · L144 · x -86.1…-80 · z 140.9…145.6 · in biuro
- S3 · L145 · x -79.8…-73.7 · z 140.9…145.6 · in biuro
- S4 · L146 · x -73.5…-67.4 · z 140.9…145.6 · in biuro
- corridor · L142 · x -92.6…-67.4 · z 145.8…147.8 · in biuro
### keep (11)
- corridor · L156 · x -92.6…-67.4 · z 145.8…147.8 · in biuro
- doorEast · L156 · x -63.5 · z 148…149.2 · in biuro
- doorPortiernia · L156 · x 20.4…21.6 · z 38 · in portiernia
- doorSouth · L156 · x -66.4…-65.2 · z 143.5 · in biuro
- doorWest · L156 · x -95.5 · z 146…147.2 · in biuro
- stairwell · L155 · x -92.6…-84.4 · z 148…152.1 · in biuro
- vestibule · L155 · x -95.1…-92.6 · z 144.4…148.6 · in biuro
- winGateE · L157 · x -64.9…-63.9 · z 145.2…146.8 · in biuro
- winGateN · L157 · x -66.4…-64.6 · z 150.6…151.6 · in biuro
- winPortE · L157 · x 21.6…22.6 · z 38.6…40.4 · in portiernia
- winPortS · L157 · x 21.9…22.6 · z 38.4…39.4 · in portiernia
### gatehouses (3)
- gateOffice · L161 · x -67…-63.9 · z 143.9…151.6 · in biuro
- gatePortiernia · L162 · x 19.4…22.6 · z 38.4…41.6 · in portiernia
- warsztatLok · L163 · x 58.4…67.6 · z -27.6…-22.5 · in lokomotywownia

## overgrown_yard.json (22 lines)
_comment@1 "The overgrown y…" · _slabs@2 "looks = how man…" · slabs@3 D2 · _table@4 "Colliders [x0, …" · table@5 D4 · _trees@6 "The yard has fi…"
trees@7 L3 · _grass@12 "rect = [x0, x1,…" · grass@13 D23

## phones.json (17 lines)
_comment@1 "The ringing tel…" · chance@2 0.5 · firstSeconds@3 L2 · minDist@4 15 · maxDist@5 70 · retry@6 20 · ringSeconds@7 60 · ringEvery@8 4
softStart@9 L3 · volume@10 0.6 · unit@11 7 · max@12 90 · lineVolume@13 0.7 · reach@14 1.6 · hangUp@15 2.2

## pond.json (34 lines)
_comment@1 "The angler's po…" · _jetty@2 "the deck you wa…" · jetty@3 D2 · _surface@4 "Look of the wat…" · surface@5 D9 · _mud@7 "wet black mud o…"
mud@8 D7 · _trodden@9 "where people go…" · trodden@10 L5 · _things@11 "pieces of the p…" · things@12 D7 · _solids@16 "[x0, x1, y0, y1…" · solids@17 L4
_reeds@20 "cards of materi…" · growth@21 D8

## pond_ground.json (43 lines)
_comment@1 "Written by tool…" · x0@2 25.5 · z0@3 -31 · cell@3 0.5 · h@3 L37

## poplars.json (25 lines)
_@1 "Planted Lombard…" · rows@2 L2 · pitch@6 L2 · bare@7 0 · jitter@8 0.7 · height@9 L2 · crown@10 L2 · foot@11 L2 · lean@12 4 · missing@13 0.1
topped@14 0.1 · stumpHeight@15 L2 · toppedHeight@16 L2 · shoots@17 L2 · limbs@18 D6 · footShoots@19 0.5 · litter@20 L2 · chunk@21 45 · shader@22 D8
colors@23 D3

## props_annex.json (22 lines)
_comment@1 "Written by tool…" · meshes@1 L20

## props_bus_stop.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_canteen.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_canteen_hall.json (16 lines)
_comment@1 "Written by tool…" · meshes@1 L14

## props_canteen_kitchen.json (27 lines)
_comment@1 "Written by tool…" · meshes@1 L25

## props_canteen_rest.json (31 lines)
_comment@1 "Written by tool…" · meshes@1 L29

## props_cars.json (5 lines)
_comment@1 "Written by tool…" · meshes@1 L3

## props_coal_heap.json (4 lines)
_comment@1 "Written by tool…" · meshes@1 L2

## props_foundry.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_foundry_east.json (12 lines)
_comment@1 "Written by tool…" · meshes@1 L10

## props_foundry_south.json (4 lines)
_comment@1 "Written by tool…" · meshes@1 L2

## props_foundry_west.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_hall_crane.json (4 lines)
_comment@1 "Written by tool…" · meshes@1 L2

## props_heat.json (11 lines)
_comment@1 "Written by tool…" · meshes@1 L9

## props_infra.json (52 lines)
_comment@1 "Written by tool…" · meshes@1 L50

## props_infra_north.json (12 lines)
_comment@1 "Written by tool…" · meshes@1 L10

## props_machines.json (16 lines)
_comment@1 "Written by tool…" · meshes@1 L14

## props_magazyn_yard.json (14 lines)
_comment@1 "Written by tool…" · meshes@1 L12

## props_mesh_fence.json (21 lines)
_comment@1 "Written by tool…" · meshes@1 L19

## props_node.json (50 lines)
_comment@1 "Written by tool…" · meshes@1 L48

## props_pond.json (9 lines)
_comment@1 "Written by tool…" · meshes@1 L7

## props_roofs_chimney.json (4 lines)
_comment@1 "Written by tool…" · meshes@1 L2

## props_roofs_dyspoz.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_roofs_elektrownia.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_roofs_garCiez.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_roofs_halaWoz.json (4 lines)
_comment@1 "Written by tool…" · meshes@1 L2

## props_roofs_kotlarnia.json (4 lines)
_comment@1 "Written by tool…" · meshes@1 L2

## props_roofs_laznia.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_roofs_nastElek.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_roofs_sklad2.json (10 lines)
_comment@1 "Written by tool…" · meshes@1 L8

## props_roofs_stolowka.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_stops.json (5 lines)
_comment@1 "Written by tool…" · meshes@1 L3

## props_water.json (23 lines)
_comment@1 "Written by tool…" · meshes@1 L21

## props_wild.json (28 lines)
_comment@1 "Written by tool…" · meshes@1 L26

## props_works_dyspoz_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_dyspoz_mast.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_dyspoz_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_dyspoz_s.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_dyspoz_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_elektrownia_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_elektrownia_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_elektrownia_s.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_elektrownia_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_garCiez_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_garCiez_gates.json (14 lines)
_comment@1 "Written by tool…" · meshes@1 L12

## props_works_garCiez_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_garCiez_s.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_garCiez_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_gates.json (8 lines)
_comment@1 "Written by tool…" · meshes@1 L6

## props_works_halaWoz_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_halaWoz_e4.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_halaWoz_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_halaWoz_n60.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_halaWoz_s.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_halaWoz_w-at57.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_halaWoz_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_kotlarnia_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_kotlarnia_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_kotlarnia_s.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_kotlarnia_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_laznia_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_laznia_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_laznia_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_nastElek_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_nastElek_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_e-65-at112.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_e-65-at128.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_n115.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_n131-at-71.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_n131-at-87.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_s-at-87.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_s109-at-71.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_s125.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_sklad2_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_stolowka_e.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_stolowka_n.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_stolowka_s.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_works_stolowka_w.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_yardgrown.json (3 lines)
_comment@1 "Written by tool…" · meshes@1 L1

## props_yardthings.json (13 lines)
_comment@1 "Written by tool…" · meshes@1 L11

## relief.json (50 lines)
_comment@1 "Hills and scarp…" · cell@2 0.5 · maxSlope@3 42 · seed@3 1147 · _rough@3 "hills are not s…" · rough@4 D4 · _bare@5 "a slope steeper…"
bare@6 D2 · _patches@7 "rect [x0, z0, x…" · patches@8 L6 · _groves@26 "more trees (Dep…" · groves@27 L18 · _noTrees@47 "band = [z0, z1]…"
groveSeed@48 47 · noTrees@49 D4
### patches (6)
- grave_mid · L20 · x 46.9…109.9 · z 75.4…117.4
- grave_north · L22 · x 50.4…125.4 · z 82.4…131.9
- grave_wagon · L24 · x 77.6…99.9 · z 86.6…106.4
- meadow · L14 · x -99.5…-39.8 · z -28…-19.5
- pond · L10 · x -31…25.5 · z -13…36
- strip · L17 · x 34.6…77.4 · z 94.1…99.5

## rolling.json (33 lines)
_comment@1 "Wagons and the …" · kinds@2 D8 · placements@12 L18

## roofs.json (21 lines)
_comment@1 "Depot 6 roofs (…" · shader@2 D16

## sheds.json (14 lines)
_comment@1 "Depot 6 garages…" · shader@2 D11 · fencePhoto@7 D12

## shells.json (443 lines)
_comment@1 "Depot 6 grey-bo…" · colors@3 D62 · wallT@13 0.4 · innerT@14 0.2 · innerH@15 4 · height@17 D19 · heightDefault@22 3.2
_flushStepsComment@23 "The wall of the…" · flushSteps@24 D2 · partHeight@25 D4 · wallColor@32 D12 · wallColorDefault@38 "brick" · roofColor@39 D3
roofColorDefault@40 "tar" · roof@42 D7 · roofGroups@46 L1 · foundry@54 D20 · roofFlatT@83 0.3 · roofWalk@84 L3 · roofKerb@85 D5
_roofWalkComment@90 "#607: flat roof…" · saw@91 D14 · gableRise@92 3 · noPilasters@94 L2 · wear@95 D11 · pilaster@96 D5 · skins@97 D11 · facade@182 D42
steelWindow@194 D43 · wallDetails@213 D7 · door@225 D5 · garageDoor@226 D4 · extraDoors@227 D7 · _noLeafComment@236 "Buildings whose…" · noLeaf@237 L1
doorOverride@238 D0 · _windowsComment@239 "Real see-throug…" · windows@240 D5 · _blockWindowsComment@247 "Glass-block win…" · blockWindows@248 D1
_blindWallsComment@249 "building id:sid…" · blindWalls@250 L1 · _windowRowsComment@251 "Hand-placed win…" · windowRows@252 D1 · patchColor@260 D2
patchKinds@261 L2 · patchH@262 0.1 · dockH@264 1.2 · bund@265 D3 · tankVH@266 10 · tankHR@267 1.5 · chimneyH@268 L2 · dystrH@269 1.8 · trafo@270 D5
skip@272 L7 · props@273 L6 · wallKinds@274 L4 · oldModels@275 D9 · zones@287 D15 · cells@305 D7 · cellFloor@309 D6
_hallFloorComment@310 "Hall floors by …" · hallFloor@311 D3 · _cellsComment@316 "hale = one cell…" · openWalls@317 L3
_openWallsComment@322 "Shared walls re…" · columns@323 D6 · openRange@324 12 · _cellRange@325 "openRange of si…" · cellRange@326 D1 · cellOpenings@327 D1
cellCheckSeconds@328 0.3 · floorH@329 0.1 · _floorHComment@330 "The JS floor wa…" · streaming@332 D10 · ground@345 D5 · fence@353 D23 · meshFence@361 D8
tracks@366 D22 · table@381 D13 · levels@392 D11 · bounds@402 D3 · nav@403 D16 · graveyardGrowth@411 D9 · oldParts@429 D4

## stolowka_look.json (90 lines)
_comment@1 "How the outer w…" · glazing@2 D4 · plinth_size@3 D2 · cornice_steps@4 L2 · walls@5 D2

## stones.json (13 lines)
_comment@1 "Throwing stones…" · depot@2 L8

## strip.json (173 lines)
_comment@2 "Depot 6 strip: …" · seed@3 "strip" · doorW@4 1 · doorTop@5 2.2 · partColor@6 "silicate" · floorLift@7 0 · doorGrow@8 1 · host@9 "portiernia"
places@10 D1 · _skinComment@18 "Photo surfaces …" · skin@19 D3 · styles@33 D5 · walls@55 L0 · faces@56 L0 · floors@57 L0 · counters@58 L0 · keep@59 D2
kinds@63 D16 · rooms@162 L1
### rooms (1)
- kitchen · L164 · x 17.5…25.5 · z 51…73 · y 0 · in stolowka

## surroundings.json (78 lines)
_comment@1 "What lies beyon…" · seed@2 746 · sides@3 D5 · ground@48 D3 · tracks@49 D1 · forest@50 D9 · above@62 D5 · shader@75 D8 · colors@76 D1
### above (2)
- chimney · L67 · x 335 · z -34
- waterTower · L68 · x -14 · z 262

## tail_lamps.json (17 lines)
_comment@1 "The end-of-trai…" · chance@2 0.2 · after@3 L2 · far_m@4 25 · near_m@5 12 · burn@6 L2 · fade_in@7 3 · fade_out@8 6 · sink@9 2 · glow@10 D6
pairs@11 L3

## tank_wagon.json (12 lines)
_comment@2 "The tank wagon …" · bogieAt@3 3.9 · bufferFace@4 6 · variants@5 L2 · wrecks@9 L1

## tgm.json (8 lines)
_comment@1 "The small Sovie…" · beam@2 4.4 · bufferFace@3 4.9 · axles@3 L3 · jackshaft@4 -2.3 · wheelR@4 0.5 · wheelSides@4 14 · spokes@4 8 · crank@4 0.3
phase@4 28 · hood@4 L3 · ajar@5 L3 · lost@5 4 · plate@5 L2 · hoseLean@6 0.1 · look@6 D3

## tile_allowlist.json (15 lines)
_comment@1 "Justified excep…" · skipPrefixes@2 L1 · textures@3 D9

## tracks.json (14974 lines)
DERAILER@1 D3 · MAP@6 D5 · RAIL@13 D8 · SIDING_INFO@23 D2 · TABLE@27 D5 · TRACKS@34 L20 · TURNOUTS@10272 L5 · east@10300 112 · game@10301 D3
siding@13879 L181 · sidingAtFence@14967 D4
### TRACKS (20)
- goods · L1470 · x -3.1…112 · z 9.6 · 78 pts -3.1,9.6→112,9.6
- goodsLink · L1329 · x -40…-3.1 · z 4.8…9.6 · 27 pts -40,4.8→-3.1,9.6
- loop · L798 · x -80…70 · z 0…4.8 · 105 pts -80,0→70,0
- main · L37 · x -112…112 · z 0 · 151 pts -112,0→112,0
- old1 · L1866 · x 38…112 · z 98 · 51 pts 38,98→112,98
- old2 · L2128 · x 45…112 · z 108 · 46 pts 45,108→112,108
- old3 · L2365 · x 50…112 · z 122 · 43 pts 50,122→112,122
- s1 · L7598 · x -6…5 · z 28 · 23 pts -6,28→5,28 · in halaWoz
- s2 · L7742 · x -6…5 · z 35 · 23 pts -6,35→5,35 · in halaWoz
- s3 · L7886 · x -6…5 · z 42 · 23 pts -6,42→5,42 · in halaWoz
- shed1 · L8655 · x 46…112 · z -13 · 133 pts 112,-13→46,-13 · in lokomotywownia
- shed2 · L9464 · x 46…112 · z -19 · 133 pts 112,-19→46,-19 · in lokomotywownia
- siding · L2587 · tor dojazdowy do zakładu · x -6…82.3 · z 9.6…17 · 181 pts -6,17→82.3,9.6
- t1 · L3679 · x -85…-32 · z 28 · 107 pts -32,28→-85,28 · in lakiernia
- t2 · L4328 · x -85…-32 · z 35 · 107 pts -32,35→-85,35 · in halaWag
- t3 · L4982 · x -85…-32 · z 42 · 107 pts -32,42→-85,42 · in halaWag
- t4 · L5636 · x -85…-32 · z 49 · 107 pts -32,49→-85,49 · in halaWag
- t5 · L6290 · x -85…-32 · z 60.5 · 107 pts -32,60.5→-85,60.5 · in halaLok
- t6 · L6944 · x -85…-32 · z 67.5 · 107 pts -32,67.5→-85,67.5 · in halaLok
- whSiding · L8030 · x 61…112 · z 26 · 103 pts 112,26→61,26
### TURNOUTS (5)
- Z1 · L10275 · x -80 · z 0
- Z2 · L10280 · x 70 · z 0
- Z3 · L10285 · x -40 · z 4.8
- Z3' · L10290 · x -3.7 · z 9.6
- Z5 · L10295 · Z5 1:9 · x 82.3 · z 9.6
### game (15)
- Z1 · L13837 · x -80 · z 0
- Z2 · L13845 · x 70 · z 0
- Z3 · L13853 · x -40 · z 4.8
- Z3b · L13861 · x -3.7 · z 9.6
- Z4 · L13869 · x -87 · z 69.6 · in halaLok
- goods · L11735 · x -27…112 · z 9.6 · 94 pts -27,9.6→112,9.6
- goodsLink · L11595 · x -40…-3.1 · z 4.8…9.6 · 27 pts -40,4.8→-3.1,9.6
- hall1 · L12535 · x -90.5…-87 · z 69.6…152 · 57 pts -87,69.6→-90.5,152 · in sklad2
- hall2 · L12826 · x -87…-83.5 · z 69.6…152 · 57 pts -87,69.6→-83.5,152 · in sklad2
- loop · L11065 · x -80…70 · z 0…4.8 · 105 pts -80,0→70,0
- main · L10305 · x -112…112 · z 0 · 151 pts -112,0→112,0
- old1 · L13117 · x 38…112 · z 98 · 51 pts 38,98→112,98
- old2 · L13378 · x 45…112 · z 108 · 46 pts 45,108→112,108
- old3 · L13614 · x 50…112 · z 122 · 43 pts 50,122→112,122
- works · L12210 · x -87…-27 · z 9.6…69.6 · 64 pts -27,9.6→-87,69.6 · in halaWag

## vl10.json (41 lines)
_comment@1 "The VL10 electr…" · track@2 "t6" · s@3 28 · sec@4 D27 · bogie@19 D7 · roof@22 D5 · repair@29 D16 · look@37 D3 · gearLook@38 D5 · colour@39 D1

## water_station.json (73 lines)
_comment@1 "The old water w…" · _basins@2 "Three open sett…" · basins@3 D7 · _valve@18 "The big valve o…" · mains@19 L2 · _drain@20 "Hold E on the w…"
drain@21 D13 · partition@29 D4 · _labCeiling@30 "Solid lid over …" · labCeiling@31 L6 · filters@32 D5 · tank@33 D3 · _surface@34 "Look of the wat…"
surface@35 D6 · _silt@37 "Look of the dra…" · silt@38 D6 · _pieces@40 "piece of prop s…" · outside@41 L8 · inside@51 L10 · solids_outside@63 L3
solids_inside@68 L5

## wild_plots.json (67 lines)
_comment@1 "What is left of…" · _beds@2 "the sunken blac…" · beds@3 L7 · _earth@12 "bare trodden sp…" · earth@13 L2 · _pieces@14 "[piece, x, z, d…"
pieces@15 L36 · _solids@37 "[x0, x1, y0, y1…" · solids@38 L4 · _keep_clear@44 "[x0, x1, z0, z1…" · keep_clear@45 L11 · _growth@50 "fields = rects …"
growth@51 D14

## works.json (866 lines)
_comment@1 "New works build…" · wallT@2 0.4 · partT@3 0.1 · slabT@4 0.2 · roofT@5 0.3 · colors@6 D6 · windowStyle@7 D4 · tallStyle@8 D5
lockText@9 "Zamknięte" · BUILDINGS@10 L9 · GARAGE_STRIP@853 D1 · LORRY@854 D7 · LORRIES@855 D4 · BOILER@856 D6 · YARD_PATH@857 D6
### BUILDINGS (59)
- dys_poczekalnia · L770 · ordinary/poczekalnia kierowcow · x 19.9…22.4 · z 116.5…118.6 · in dyspoz
- dys_pokoj · L769 · core/pokoj dyspozytora · x 19.9…25.1 · z 113.4…118.6 · in dyspoz
- dys_wc · L771 · ordinary/toaleta · x 22.6…25.1 · z 116.5…118.6 · in dyspoz
- dyspoz · L729 · dyspozytornia · x 19.5…25.5 · z 113…119 · h 7
- ele_akumulatory · L221 · ordinary/akumulatornia · x -2.6…0.5 · z 80.5…83.3 · in elektrownia
- ele_biuro · L224 · ordinary/biuro zmianowe · x 4.5…7.6 · z 89.4…92.6 · in elektrownia
- ele_hala · L220 · core/hala maszyn i kotlow · x -2.6…7.6 · z 76.4…92.6 · in elektrownia
- ele_szatnia · L222 · ordinary/szatnia palaczy · x -2.6…0.5 · z 83.5…86.4 · in elektrownia
- ele_wc · L223 · ordinary/toaleta · x -2.6…0.5 · z 86.6…89.4 · in elektrownia
- elektrownia · L125 · elektrownia · x -3…8 · z 76…93 · h 17
- garCiez · L679 · garaze ciezarowek · x 17.5…25.5 · z 90…113 · h 5.5
- gar_czesci · L724 · ordinary/sklad czesci · x 20.7…22.8 · z 90.4…92.8 · in garCiez
- gar_hala · L722 · core/stanowiska 1-4 · x 17.9…25.1 · z 93…112.6 · in garCiez
- gar_kierowcy · L725 · ordinary/pokoj kierowcow · x 23…25.1 · z 90.4…92.8 · in garCiez
- gar_warsztat · L723 · ordinary/warsztacik · x 17.9…20.5 · z 90.4…92.8 · in garCiez
- halaWoz · L567 · hala wozkow · x -4…8.5 · z 26…60 · h 7.2
- kot_butle · L121 · ordinary/sklad butli · x -13.6…-10.8 · z 76.4…79.4 · in kotlarnia
- kot_hala · L117 · core/hala kotlarni · x -13.6…-3.4 · z 76.4…99.6 · in kotlarnia
- kot_majster · L120 · ordinary/pokoj majstra · x -6…-3.4 · z 96.9…99.6 · in kotlarnia
- kot_narzedziownia · L119 · ordinary/narzedziownia · x -6…-3.4 · z 94.1…96.7 · in kotlarnia
- kot_szatnia · L118 · ordinary/szatnia · x -6…-3.4 · z 91.3…93.9 · in kotlarnia
- kotlarnia · L13 · kotlarnia · x -14…-3 · z 76…100 · h 13
- laz_bielizna · L850 · ordinary/sklad bielizny · x 23.1…25.1 · z 76.5…80.6 · in laznia
- laz_natryski · L848 · core/natryski · x 19.9…25.1 · z 73…76.3 · in laznia
- laz_szatnia · L849 · ordinary/szatnia · x 19.9…22.9 · z 76.5…80.6 · in laznia
- laznia · L825 · laznia · x 19.5…25.5 · z 73…81 · h 3.3
- mag_archiwum · L561 · ordinary/archiwum · x -71.5…-65.4 · z 109.4…114.6 · in sklad2_S
- mag_biuro · L560 · ordinary/biuro magazyniera · x -78…-71.7 · z 109.4…114.6 · in sklad2_S
- mag_hala · L549 · core/hala z regalami · x -95.6…-78.4 · z 109.4…130.6 · in sklad2
- mag_hala1 · L550 · core/hala z regalami, pietro · x -95.6…-78.4 · z 109.4…130.6 · in sklad2
- mag_lakiernia · L562 · ordinary/lakiernia modeli · x -78…-71.7 · z 125.4…130.6 · in sklad2_N
- mag_modelarnia · L551 · core/modelarnia · x -95.6…-78.4 · z 109.4…130.6 · in sklad2
- mag_portier · L556 · ordinary/dyzurka · x -68.7…-65.4 · z 109.4…114.6 · in sklad2_S
- mag_rampa · L554 · core/rampa · x -78…-75 · z 115…125
- mag_schody · L552 · core/klatka schodowa · x -95.6…-93 · z 124.7…130.6 · in sklad2
- mag_sklad · L559 · ordinary/skladzik · x -78…-75 · z 125.4…130.6 · in sklad2_N
- mag_suszarnia · L563 · ordinary/suszarnia drewna · x -71.5…-65.4 · z 125.4…130.6 · in sklad2_N
- mag_szatnia · L558 · ordinary/szatnia · x -74.8…-70 · z 125.4…130.6 · in sklad2_N
- mag_waga · L557 · ordinary/waga i wydawka · x -69.8…-65.4 · z 125.4…130.6 · in sklad2_N
- mag_winda · L553 · core/szyb windy · x -87.8…-84.2 · z 123.2…126.8 · in sklad2
- mag_zejscie · L555 · core/skrzydlo z zejsciem do podz… · x -78…-68.9 · z 109.4…114.6 · in sklad2_S
- nas_archiwum · L298 · ordinary/archiwum · x 1.3…3.1 · z 93…96.3 · in nastElek
- nas_biuro · L299 · ordinary/biuro energetyka · x 1.3…3.1 · z 96.5…99.6 · in nastElek
- nas_schody · L294 · core/klatka schodowa · x -3…-0.4 · z 93…99.6 · in nastElek
- nas_sterownia · L295 · core/sala sterowania · x -0.3…3.1 · z 93…99.6 · in nastElek
- nas_szatnia · L297 · ordinary/szatnia · x 1.3…3.1 · z 96.5…99.6 · in nastElek
- nas_wc · L296 · ordinary/toaleta · x 1.3…3.1 · z 93…96.3 · in nastElek
- nastElek · L228 · nastawnia elektrowni · x -3…3.5 · z 93…100 · h 10.5
- sklad2 · L303 · magazyn z modelarnia · x -96…-65 · z 109…131 · h 12
- sto_kuchnia · L819 · core/kuchnia · x 17.9…25.1 · z 68.1…72.6 · in stolowka
- sto_sala · L818 · core/sala · x 17.9…25.1 · z 51.4…67.9 · in stolowka
- sto_spizarnia · L820 · ordinary/spizarnia · x 22.7…25.1 · z 68.1…70 · in stolowka
- sto_wc · L821 · ordinary/toaleta · x 22.9…25.1 · z 65.5…67.9 · in stolowka
- stolowka · L775 · stolowka · x 17.5…25.5 · z 51…73 · h 4.2
- woz_hala · L671 · core/hala z torami · x -3.6…8.1 · z 26.4…54.6 · in halaWoz
- woz_kancelaria · L675 · ordinary/kancelaria · x 1.8…3.6 · z 56.7…59.6 · in halaWoz_N
- woz_narzedzia · L674 · ordinary/narzedziownia · x 0…1.7 · z 56.7…59.6 · in halaWoz_N
- woz_szatnia · L673 · ordinary/szatnia · x -1.8…-0.1 · z 56.7…59.6 · in halaWoz_N
- woz_wc · L672 · ordinary/toaleta · x -3.6…-1.9 · z 56.7…59.6 · in halaWoz_N

## works_garage.json (185 lines)
_comment@1 "How the truck g…" · garCiez@2 D13 · dyspoz@71 D12 · roofs@114 D2 · gates@147 D1

## works_gates.json (18 lines)
_comment@1 "Gate leaves of …" · sklad2@2 D3 · halaWoz@3 D5

## works_looks.json (207 lines)
_comment@1 "How the outer w…" · kotlarnia@2 D12 · elektrownia@21 D14 · nastElek@42 D16 · halaWoz@63 D17 · sklad2@162 D15

## works_roofs.json (118 lines)
_comment@1 "The roofs of th…" · chimney@2 D16 · kotlarnia@13 D13 · elektrownia@25 D14 · nastElek@39 D15 · halaWoz@52 D16 · sklad2@78 D6 · stolowka@98 D10
laznia@108 D10

## works_tunnel.json (46 lines)
_comment@1 "The corridors u…" · depth@2 2.5 · wallT@3 0.2 · slabT@3 0.3 · rooms@3 L10 · niches@15 L3 · joins@20 L2 · open@24 L2 · stairs@28 L1
rails@29 L3 · lintels@34 L2 · shut@38 L4 · shutTop@44 2
### rooms (10)
- piwBiuro · L11 · x -92.6…-62.6 · z 145.8…147.8 · in biuro
- piwDrzwi · L12 · x -92.4…-91.2 · z 147.8…148 · in biuro
- piwKlatka · L13 · x -92.6…-84.6 · z 148…152.1 · in biuro
- podBiuro · L10 · x -64…-62.6 · z 103.8…147.8
- podDroga · L8 · x -72.2…-51.3 · z 103.8…105.2
- podDrugi · L7 · x -52.7…-51.3 · z 93.3…105.2 · in przybudowka
- podHale · L5 · x -43.5…-42.2 · z 77.2…94.7 · in warsztaty
- podMag · L9 · x -72.2…-70.8 · z 103.8…112.7
- podSkrot · L14 · x -51.3…-49.8 · z 98.6…99.7 · in przybudowka
- podZakret · L6 · x -52.7…-42.2 · z 93.3…94.7 · in warsztaty
### niches (3)
- wneka1 · L17 · x -42.2…-41.1 · z 85.4…86.6 · in kuznia
- wneka2 · L18 · x -57.6…-56.4 · z 105.2…106.3
- wneka3 · L19 · x -65.1…-64 · z 124.4…125.6
### open (2)
- klatkaBiura · L26 · x -88.9…-84.6 · z 148…152.1 · in biuro
- zejMag · L27 · x -76.6…-72.2 · z 111.3…112.7 · in sklad2_S
### stairs (1)
- zejMag · L29 · x -76.6…-72.2 · z 111.3…112.7 · in sklad2_S

## works_walks.json (49 lines)
_comment@1 "What goes with …" · pipes@2 L19 · collars@23 L6 · manholes@27 L7 · conveyor@28 D9 · coal@29 D3 · doors@45 L1

## works_windows.json (162 lines)
_comment@1 "The see-through…" · glass@2 0.2 · windows@2 L159

## wrecks.json (48 lines)
_comment@1 "The wrecks of d…" · solids@2 D14 · wagons@18 L12 · loco@32 D12 · stacks@46 D4

## yard.json (133 lines)
_comment@1 "Depot 6 stage 6…" · defs@2 D8 · areas@12 D5 · ramp@108 D3 · plate@113 D8 · hutFloor@117 D4 · hutWindow@121 D13 · tower@126 D9
### areas (4)
- budkaWag · L14 · x 61.9…66.1 · z 29.4…33.1
- kamorka · L100 · x 70.4…76.6 · z -24.6…-22.5 · in lokomotywownia
- lokomotywownia · L56 · x 56…96 · z -22.5…-9.5
- warsztat · L88 · x 58.4…67.6 · z -27.6…-22.5 · in lokomotywownia
### ramp (2)
- rail · L112 · z 29.3 · h 1
- steps · L110 · x 75.6…78 · z 28…29.3

## yard_hide.json (15 lines)
_comment@1 "Hiding in the o…" · boiler@2 D4 · grass@8 D4

## yard_slabs.json (55 lines)
_comment@1 "Old concrete ro…" · seed@2 1987 · length@3 6 · width@4 3 · _bond@5 "every other row…" · bond@6 3 · fenceGap@7 0.3
_rows@8 "z of the rows: …" · trackStrip@9 L2 · _gate@10 "rows that touch…" · gate@11 D4 · jointHalf@12 L2 · _height@13 "top of a slab a…" · top@14 0.1
wobble@15 0 · tilt@16 0 · _foot@17 "earth under the…" · earthTop@18 0 · foot@19 0 · _minShow@20 "a slab is dropp…" · minShow@21 0.2 · chip@22 D3
bite@23 D3 · break@24 D4 · rebar@25 D6 · under@26 D3 · shader@31 D19 · _oil@52 "oil stains [x, …" · oil@53 L8

## yard_wear.json (44 lines)
_comment@1 "Surfaces round …" · ramp@2 D24 · boards@28 D13
