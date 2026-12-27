# Depot 6: what the old works buildings held (#1163)

Written before the buildings were removed, so nothing gets forgotten when the new ones are furnished.
Loot spots: ids from `loot.json` "depot" (fixed) and `loot_roll.json` "spots" (rolled only) whose x, z lie in the old rectangle.
The loot roll also uses every fixed spot as a candidate, so it has 42 candidates here (21 fixed + 21 rolled-only). The spots themselves are moved by the loot stage, not here.

## Where each building goes

| Old building | Rect (x, z) | Goes to |
|---|---|---|
| kotlownia (boiler house) | -3..6, 78..85 | kotlarnia + elektrownia |
| kantor (foreman's office) | -5..8, 88.5..98.5 | nastawnia elektrowni + dyspozytornia |
| stolowka (canteen + baths) | 18..25, 58..73 | new stolowka + laznia |
| magMat (material store) | 18..25, 79..98 | new magazyn, issue counter too |
| garaz (company garage) | -20..-6, 112..125.5 | garaze (x 17.5..25.5, z 90..113) |
| magFarb (paint store) | -66..-59, 14.5..21 | paint mixing room of #610: waiting for #610 |
| placKol, wiata (wheelset yard and shelter) | -88..-66, 112..136.5 | hala wozkow |
| placWoz (bogie yard) | -4..7, 45.5..58 | hala wozkow |
| parkUAZ, parkCiez (parking) | 18..25, 46..54 and 17..25, 110..126 | gone; lorries stand in parkMasz |
| kontenery (containers) | -1..6, 114..117 | gone, their loot goes to the scrap yard |

## Things (props by kind and count)

| Building | Things | Goes to |
|---|---|---|
| kotlownia | grey shell, chimney, heat pipe out to the west, pipe to the kantor, coal gallery (galWeg), ladder drWeg, wall lamps: none | kotlarnia + elektrownia |
| kantor | grey shell, 1 wall lamp, heat pipe in | nastawnia elektrowni + dyspozytornia |
| stolowka, dining room | 2 canteen tables with stools, 1 menu board | new stolowka |
| stolowka, kitchen | 2 kettles, 1 range, 1 sink, 1 pot shelf, serving hatch with counter | new stolowka |
| stolowka, baths | 2 lockers, 2 benches, 4 showers, 1 drain | laznia |
| stolowka, outside | baked skin with porch (props_canteen), 1 wall lamp | new stolowka |
| magMat, store | 10 racks, 2 crates, 1 hand trolley, big glass-block windows, photo brick inside | new magazyn |
| magMat, mezzanine | 5 racks, 3 crates, stair stMag, deck antMag | new magazyn |
| magMat, issue room | 1 desk **with the telephone**, 1 card index, 1 shelf, issue window with sill | new magazyn (the desk with the telephone stays, now in the new canteen's kitchen at 24.8, 71.4) |
| magMat, outside | 1 wall lamp | new magazyn |
| garaz | 1 van, 5 shelves, 1 stack of tyres, 2 canisters, 2 benches, 1 engine, 1 desk, 1 cabinet, 1 wall lamp | garaze |
| magFarb | grey shell, no props | waiting for #610 |
| wiata | roof on 6 posts | hala wozkow |
| placKol, placWoz | ground patch only (the wheelset tracks went in #606) | hala wozkow |
| parkUAZ | ground patch only | gone |
| parkCiez | ground patch, 1 lorry drawn as plan data only (lorryWorks) | parkMasz (4 places: lorryWorks1..4) |
| kontenery | 2 ribbed containers | gone |

## Loot spots

| Building | Fixed (loot.json) | Rolled only (loot_roll.json) | Goes to |
|---|---|---|---|
| kotlownia | f10, gt7 (2) | x5, x6, x7 (3) | kotlarnia + elektrownia |
| kantor | vodka1, gt8, gt11 (3) | x12, x13, x14, x17 (4) | nastawnia elektrowni + dyspozytornia |
| stolowka | bt2, bt4, can4, sg2, gt2, gt10 (6) | x1, x2, x3, x4, x16 (5) | new stolowka + laznia |
| magMat | w16, w17, f11, gt3, gt4, gt5, gt6 (7) | x8, x9, x10, x11 (4) | new magazyn |
| garaz | ga1, ga2, ga3 (3) | x82, x83, x84, x85, x86 (5) | garaze |
| magFarb, wiata, placKol, placWoz, parkUAZ, parkCiez, kontenery | none | none | no spots to move |
| **Total** | **21** | **21** | |
