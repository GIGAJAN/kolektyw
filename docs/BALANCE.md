# Balance notes

Numbers live in `src/data/`; this file explains why they are what they are, so the next balance pass knows what to move.

## Balance pass (#93)

### Targets

| Milestone | Target day |
|---|---|
| First upgrade (cheapest stove upgrade) | after 3-4 good raids |
| Lada | 8-12 |
| UAZ | 25-35 |
| Elevator finished | 40-60 |
| Each tier pays clearly more than the one before | see "value of one raid" |
| Gold and palladium for stage 5 | depot boards on the electronics bench on the allotments; palladium also from converters (the radar base is postponed) |
| No money loops | nothing to buy low and sell high |

**Buying upgrades (Godot, #1036).** By phone from the cellar: Kuźmicz, 6-14 (`scripts/upgrade_shop.gd`).
Only levels up to `maxLevelSold` (2, `godot/data/upgrade_shop.json`) are sold, delivered at once, at the prices in
`upgrades.json`. Level 3 waits for the generator and smelting.

### The simulation

`tools/balance/sim.py` (plain Python 3, nothing to install; a dev tool only, the game never loads it and it needs no build step).

    python3 -I tools/balance/sim.py                 # 200 runs, median day of each milestone + one sample timeline
    python3 -I tools/balance/sim.py --runs 500 --locations   # also: money value of one raid per place

It reads the numbers straight from `src/data/*.js` (items, metals, loot, generator, vehicles, tools, elevator, market, buyers, upgrades prices), so after changing a number you just run it again. What it does, one raid per day: picks the most valuable place the vehicle and tools allow, rolls the rooms and loot like the building generator, fills the bag (best money per kg first, tools gate thick cable, live wires and locked rooms), burns or strips the cable, sells at board prices (precious metals slide down on big sales), buys upgrades in a fixed order (stove 2, Lada, bolt cutters, stripping bench 2, grinder, electronics bench 2, gloves, tester, UAZ, then the rest), and donates to the elevator stage by stage. When the elevator is stuck on a metal and the player is rich, the player goes hunting that metal for a few days.

Assumptions (all at the top of `sim.py`, change them there): stripping keeps 85% of the copper, dismantling reaches quality 0.75, the player finds 75% of the loot (15 minutes of walking is not unlimited: at most 14 pieces per 240 s raid, 12 at the radar base), a raid fails with 3% (test building) to 22% (radar base) and then half the bag is lost, 70% of valuables are spotted. Daily price wobble, news and special orders are left out (orders count as a flat +3% on sales). The place that wins is simply the one with the highest expected money, so "worth unlocking" shows up in the table below.

### Before and after (median of 500 runs, day number)

| Milestone | Before | After | Target |
|---|---|---|---|
| First upgrade | 1 | 3 | 3-4 raids |
| Lada | 4 | 11 | 8-12 |
| Angle grinder | 6 | 17 | - |
| UAZ | 10 | 25 | 25-35 |
| Stage 1 Fundament | 18 | 34 | - |
| Stage 2 Wieża | 22 | 39 | - |
| Stage 3 Zasilanie | 25 | 41 | - |
| Stage 4 Lina | 32 | 50 | - |
| Stage 5 Sterowanie | 32 | 50 | - |
| Stage 6 Start (ending) | 32 | 53 (10%-90%: day 49-58) | 40-60 |

Before the pass the game was far too generous: a raid at the radar base was worth about 12 900 rub. (military boards alone: 5 g gold, 3.5 g palladium and 60 g silver each), the first upgrade was bought on day 1 and by the end the player had about 50 000 rub. left over. The old "about day 55" estimate for the elevator was too slow: steel was the real limit, not money.

Money value of ONE raid, board prices, failure risk counted (`--locations`):

| Kit | Test bldg | Kolkhoz | Panel block | Phone exchange (T2) | Depot (T3) | Radar base (T4) |
|---|---|---|---|---|---|---|
| Bicycle, no tools, before | 411 | 584 | 790 | - | - | - |
| Bicycle, no tools, after | 218 | 306 | 366 | - | - | - |
| Lada + cutters + grinder, before | 1273 | 1166 | 1125 | 2640 | 1858 | - |
| Lada + cutters + grinder, after | 673 | 612 | 544 | 993 | 1138 | - |
| UAZ, all tools, before | 1363 | 1361 | 1302 | 2948 | 2286 | 12 887 |
| UAZ, all tools, after | 723 | 717 | 635 | 1212 | 1570 | 3120 |

Each step up is worth it: tier 1 about 300-600, tier 2 about 1000-1200, tier 3 about 1100-1600, the radar base about 3100 (about twice the depot, for soldiers, mines and radiation). Before, the depot was worth less than the phone exchange; it is now the better one with the same vehicle, and the guarded 15 kg catenary wire (about 450 rub. each) is the reason.

### What was changed and why

| Number | Before | After | Why |
|---|---|---|---|
| Copper (burnt / bright / ingot) rub./kg | 60 / 80 / 100 | 30 / 42 / 55 | One raid paid 3-5x what it should; upgrades are priced for 300 rub. raids. |
| Aluminium / lead / brass rub./kg | 25 / 15 / 40 | 14 / 8 / 22 | Same scaling (steel stays 2). |
| Pawn values (medal, watch, coins, spoons) | 180 / 450 / 260 / 700 | 90 / 225 / 130 / 350 | One valuable was worth as much as the whole bag of cable early on. |
| Military board (radar) | 5 g gold, 3.5 g palladium, 60 g silver | 1.5 g, 1 g, 20 g | Was 12 000 rub. per raid. Still 3x richer than the depot. |
| Circuit board | 1.2 / 0.8 / 15 g | 0.3 / 0.2 / 6 g | Panel blocks must not give stage-5 metals. |
| Old radio (gold, palladium, silver g) | 0.3 / 0.2 / 8 | 0.1 / 0.1 / 6 | Same. |
| Old TV silver g | 6 | 4 | Same. |
| Silver relay | 25 g silver | 15 g | Phone exchange was too rich. |
| Radar loot: military board weight | 6 | 3.5 | Fewer boards per room. |
| Phone exchange: pieces per room, valuables chance, phone cable weight, relay and circuit weight | [1,3], 0.2, 12, 2, 1.2 | [1,2], 0.1, 8, 1.2, 0.8 | Tier 2 was worth more than the depot. |
| Catenary wire (depot, radar) | 10 kg, 10 kg copper | 15 kg, 15 kg copper | Makes the depot (tier 3) clearly better than the phone exchange. |
| Lada / UAZ | 1500 / 4500 | 2000 / 8000 | Lada day 11, UAZ day 25 instead of 4 and 10. |
| Tools: cutters / grinder / gloves / tester | 350 / 1200 / 500 / 450 | 500 / 1500 / 700 / 600 | Same. |
| Stove 2 / 3 | 400 / 1500 | 600 / 2500 | First upgrade after 3-4 raids. |
| Stripping bench 2 / 3 | 600 / 1800 | 1000 / 2500 | Upgrades pay off over a 50 day game, not 15. |
| Electronics bench 2 / 3 | 700 / 1800 | 1000 / 2500 | Same. |
| Generator 1 / 2 | 900 / 1700 | 1200 / 2200 | Same. |
| Chemical lab 2 / 3 | 800 / 2000 | 1100 / 2800 | Same. |
| Shady buyer markup | +20-40% | +10-25% | With +10% for hot goods and a 1 in 4 rip-off (pays 55-80%) the average is about +8% to +16% over the board: better than the scrapyard, but not free (Heat). It was +29% on average, which beat the scrapyard every time. |
| Special orders, reward multiplier | x1.8 to x3 (copper x1.8-2.2) | copper x1.4-1.5, aluminium x1.8, lead x2, steel unchanged x3 | Orders gave +120% over the board for 70 kg of bright copper. Now they are a decent bonus, not the main income. |
| Elevator needs | steel 40 / 25 / 30, aluminium 30, bright copper 120, launch 20 000 | steel 50 / 30 / 40, aluminium 35, bright copper 150, launch 25 000 | Brings the ending from day 32 (after the price changes it would be too early) to about day 53. |
| Stage 5 needs | 1 kg silver, 50 g gold, 30 g palladium | 0.4 kg, 15 g, 10 g | A radar raid now gives about 5 g gold, 3 g palladium and 100 g silver, so about 3-4 raids. Panel blocks give 0.1 g gold per raid, so the radar base provides about 85% of it. |

### Exploit check

- You can only sell metal, never buy it, so there is no buy-low-sell-high loop. Fuel is the only thing you buy and it cannot be sold.
- Shady buyer: the expected gain over the scrapyard is smaller than the Heat and rip-off risk, and with full scrapyard reputation (+8%) he is almost level.
- Orders: the reward is fixed when the order is offered and the price is the board price then, so waiting for a price swing does not create metal from nothing. The multiplier is now at most x1.5 for copper.
- Pawnshop: condition x1.1 at best, haggling wins 50% for +15% and loses 50% for -10%, an average of +2.5%. Fine.
- Precious metals: selling more than the market depth pushes the price down smoothly, so you cannot sell a whole radar haul at the board price.

### Things to look at when playing

- The sim is a model, not a player. The biggest unknowns are how many pieces a real player picks up in 240 s (set in `A['pickup_cap']`) and how much of the cable is "seen". If real raids feel too poor or too rich, change those two first, then re-run the sim.
- Steel is the slowest part of the elevator (about 40% of the days of a sample run are hunting days for steel and copper). If hunting feels like grind, lower the steel needs or raise the steel in old fridges and TVs (`items.js`) before touching prices.
- The special-order texts still say "double" and "triple" for orders that now pay x1.8 or x2: close enough, but a text pass could fix it.

## Elevator

Data: `src/data/elevator.js` (the estimate table is also there as a comment). Goal: the whole elevator takes **about 40-60 in-game days**. A raid takes one day, so days are roughly raids.

### How much metal a raid gives

From `src/data/loot.js` (what lies around), `src/data/items.js` (what is inside each piece) and the bag sizes (bicycle 20 kg, Lada +20, UAZ +50). Assumption: the bag is about 80% full when you come home.

| Tier / vehicle | Carried | Copper | Steel | Aluminium | Lead |
|---|---|---|---|---|---|
| 1 kolkhoz, bicycle | 16 kg | 5.6 | 1.7 | 2.9 | 0.8 |
| 2-3 depot and similar, Lada | 32 kg | 17 | 2.7 | 1.3 | 4 |
| 3-4 big sites, UAZ | 56 kg | 34 | 5 | 0.2 | 9 |

The table above is the old by-hand estimate (before #93 prices); the simulation in the "Balance pass" section replaced it. In the simulated run (about 25 panel block, 5 phone exchange, 15 depot and 9 radar raids) steel and aluminium are the real limit: only motor windings, lead cable, TVs and fridges contain steel, so a player who is rich in roubles still has to spend about 20 days hunting steel and copper. Copper is the money metal: every donated kilo is a kilo not sold.

PGR rule (#857, `godot/data/pgr/loot.json`): more scrap than three players with a car can carry (3 x 40 kg = 120 kg): 146.3 kg in 46 finds.
Metal on the site: copper 31.6 kg, steel 45.0, aluminium 27.6, lead 5.6 (the rest is plastic and rust).
Still a bicycle place: a lone cyclist (20 kg bag) takes about a seventh; the 25 kg electric motor needs the car.
Back every game day, like every raid place. The 57.6 kg of cans, plates, rods and radiators goes through the torch and anvil (#1033): 48.6 kg of metal at level 1 (steel 27.2, aluminium 16.7, lead 4.8), 52.6 kg at level 2; 23 Heat at level 1, 11.5 at level 2.

### The six stages

Days are the simulation's median (500 runs), see "Balance pass".

| # | Stage | Needs | About day |
|---|---|---|---|
| 1 | Fundament | 50 kg steel | 34 |
| 2 | Wieża | 35 kg aluminium, 30 kg steel | 39 |
| 3 | Zasilanie | 50 kg burnt copper, 30 kg bright copper | 41 |
| 4 | Lina | 150 kg bright copper, 40 kg steel | 50 |
| 5 | Sterowanie | 400 g silver, 15 g gold, 10 g palladium | 50 |
| 6 | Start | 25 000 rub. | 53 |

Stage 5 (`godot/data/elevator.json`: 0.4 kg silver, 0.015 kg gold, 0.01 kg palladium) comes from the boards picked up in the depot (`godot/data/depot6/loot.json`), taken apart on the electronics bench on the allotments. Per board (`godot/data/items.json`): circuit board 0.3 g gold, 0.2 g palladium, 6 g silver; military board 1.5 g, 1 g, 20 g. Converters broken open on the anvil add 0.2 g palladium each (`items.json`). The radar base is postponed (no scene in `godot/data/travel_places.json`), so the radar figures in this document are for later. The launch money comes on top of upgrades (about 14 000) and the UAZ (8 000).

If the finished game turns out faster or slower than 40-60 days, scale the needs of stages 1-4 first (steel decides the pace).

### Special orders and reputation

Data: `src/data/orders.js`. The owner offers 2 orders a day, you may carry 1 (2 from reputation 20). Reward = kg x board price at the time of the offer x a multiplier (x1.4 for copper up to x3 for cheap steel, retuned in #93). Deadline 4-10 days. Delivering gives +4 to +12 reputation, missing the deadline takes the same amount away (never below 0). Reputation 0-100 gives up to +8% on every sale at the official scrapyard, makes later orders ask for up to twice the kilos, and unlocks bigger templates (20, 30, 40, 50).

Orders ask for steel and aluminium on purpose: they compete with the elevator, which is the "sell or build" tension. Brass is not ordered until a raid can really give it.

### Buildable sheds

- The first shed on the allotments (it holds the electronics bench) costs **600 rub. + 15 kg steel**, once (#834, agreed 23.12; `godot/data/plots/build.json`). Starting numbers, to be corrected after playing.
- Sheds compete with the elevator for steel, which sets its pace: 15 kg is almost a third of the elevator's first stage (50 kg).

### The scrap cart

- Repairing the wreck costs **250 rub. + 8 kg steel**, once (#852; `godot/data/cart.json` `WRECK`). **Provisional**, set by the conductor on 23.12, to be corrected after playing. Saves from before the wreck keep their cart.

## Karma: stolen manhole lids (#1128)

- One lid = karma -10 (floor -100); a morning with no theft gives 5 back. Numbers in `godot/data/karma.json`, starting values, to be corrected after playing.
- Prising one (car park 3, PGR 2): hold E 4 s with a crowbar (noise 0.9, heard 27 m in the open), 12 s bare hands (0.6, 18 m), one clang of 1.1 at the end (33 m). `godot/data/manhole_spots.json`.
- After a night with thefts the radio tells of an accident and Heat rises: karma above -20: +10; -20 and below: +20; -50 and below: +30.
- The scrapyard pays 100% at karma 0, down to 85% at -60 and below (100 kg of steel: 200 -> 185 at -30 -> 170 rub.). Stored prices do not change.

## The kiosk (#760, #772)

**Agreed 23.12 (Maciej, for the team); starting values, to be corrected after play.** All in `godot/data/shop.json` (it wins over any `priceRub` elsewhere). The shelf is full again every game day; in a room it is shared.

| Thing | Price (rub.) | Pieces a day |
|---|---|---|
| Bandage | 15 | 3 |
| Personal dressing | 40 | 2 |
| Splint | 25 | 1 |
| Sausage | 30 | 3 |
| Bottle | 10 | 4 |
| Vodka (czekuszka) | 35 | 2 |

### Catalytic converters and tools (#864)

| Thing | Number |
|---|---|
| Converter, sold whole at the pawnshop | 220 rub, Heat +8 per sale |
| Hacksaw (kiosk; needed to cut, 22 s) | 120 rub |
| Jack (kiosk; seen under a car from about half the distance) | 350 rub |
| Angle grinder (kiosk; 8 s, much louder) | 1500 rub, unchanged |
| Screwdriver (kiosk; fuse box work time halved: 2.7 s to 1.35 s, #848) | 60 rub |
| Pliers (kiosk; a fuse box gives x1.5 things: 4 to 6, 2 to 3) | 90 rub |
| Insulated gloves (kiosk; no shock from a live fuse box) | 500 rub, unchanged |
| Voltage tester (kiosk; shows which parts of a fuse box are live; without it every part of a live box reads the same, #1288) | 600 rub, unchanged |
| Crowbar (kiosk; a manhole lid in 4 s instead of 12 s, a little louder, #1212) | 300 rub, unchanged |
| Wrench (kiosk; radiators and rims in 1.5 s and quiet, #1287) | 250 rub, unchanged |

**The choice for each converter (#865, breaking it open decided by Maciej 23.12):**
- Sell it whole: 220 rub now, Heat +8 at the pawnshop (decided by Maciej 23.12, #1070; was 160).
- Break it open on the torch and anvil on the allotments (8.3 s, level 2: 6.3 s; Heat +6, level 2: +3; `scrap_station.json` `converter.heat`, was +1.8 / +0.9): 0.8 g platinum + 0.2 g palladium (about 260 rub, the same at any level) + 2.9 kg steel (level 2: 3.1 kg). 
- Two converters:

| | Money (base prices) | Heat | Torch work |
|---|---|---|---|
| Sold whole at the pawnshop | 440 rub at once | +16 | none |
| Broken open, level 1 | about 531 rub of metal | +12 | about 17 s |
| Broken open, level 2 | about 532 rub of metal (more steel) | +6 | about 13 s |
- Elevator stage 5 needs 10 g of palladium = 50 converters, so the car park helps but the depot's boards stay the main source.

A night on the car park carries 4 converters by bicycle = 880 rub, about a Lada depot raid, but with a 66-minute ride, a watchman and a dog.

## PGR: which buildings (#858, measured by `pgr_watch_test`; provisional until played)

Looting at crouch pace: cowshed A 41.5 kg / 71 s / quiet; cowshed B 29.2 kg / 37 s / dog; workshop 35.4 kg / 38 s / dog at the office desk.
Transformer 27 kg / 5 s / dog; yard 13.3 kg / 14 s / quiet. All 46 finds: about 3 min of machine-exact looting plus the walks.
A night from 21:00 lasts about 12 min; the watchman comes at 6-9 min. A bicycle bag holds 20 of 146 kg (with the Lada 40):
the bag, not the clock, is what limits one player; the dogs and the watchman decide which building it is filled from.

## Depot 6 loot spread (#1099, the fixed layout; since #1101 the loot is rolled, see below)

Share of the value of all depot 6 loot (box parts behind pliers included), before -> after:

| Area | Before | After | Target |
|---|---|---|---|
| By the gate | 4 % | 8 % | 10 % |
| Halls (paint, wagon, loco hall, back rooms) | 27 % | 25 % | 25 % |
| Workshops, annex, forge | 50 % | 20 % | 20 % |
| Foundry, garage, compressor house | 5 % | 11 % | 10 % |
| Office, 3 floors | 0 % | 22 % | 20 % |
| Loco shed and store across the tracks | 0 % | 10 % | 10 % |
| Trafo | 14 % | 5 % | 5 % |

Total: 196 kg / 8849 rub -> 539 kg / 9239 rub. Most one 20 kg bag can carry: 6571 -> 4031 rub.
Limited: 1 military board (was 2), 1 set of spoons (was 2), 4 circuit boards (was 8), 11 relays (was 16).

## Depot 6 random loot (#1101, checked by `loot_roll_test`)

Rolled once per game day from the save's seed (in a joint raid: the host's). Rules and spots: `godot/data/depot6/loot_roll.json`. 222 possible floor and wall spots, about 120 used a night, plus the 21 box slots.

Pools and rarity per night:

| Tier | Things | A night |
|---|---|---|
| Common | rods, rims, radiators, beams, plates, TV, extension / coax / phone / aluminium cable, bottles, cans, food, dressings | about 94 (85-103) |
| Better | copper and lead cable, motor windings, radios, relays | about 43 (33-51), of them about 23 relays |
| Rare | wristwatch, old coins, medal, circuit board (box) | 2 or 3 |
| Exceptional | military board, silver spoons (office, upstairs), traction motor (loco shed) | 0 (11 %), 1 (71 %), 2 (18 %) |

Office: radios, relays, the valuables. Foundry: heavy steel. Workshops: copper and heavy things.

Measured over 1000 nights (average value about 9100 rub, 608 kg):

| Area | Share | One night / its average, without exceptional |
|---|---|---|
| Gate | 10 % | 0.46-1.73 |
| Halls | 24 % | 0.78-1.28 |
| Workshops | 21 % | 0.71-1.37 |
| Foundry | 10 % | 0.52-1.86 (97 % of nights in 0.5-1.5) |
| Office | 20 % | 0.74-1.49 |
| Loco shed, store | 10 % | 0.67-1.45 |
| Trafo | 5 % | 0.99-1.03 |

Best 20 kg bag: 3712 rub on average, 2583-4835.
Elevator stage 5 (best case, everything with precious metal taken): about **10 raids** (gold 1.5 g and palladium 1.1 g a night), silver alone 1 raid. With the fixed layout of #1099 it was about 5.

## Thick cable needs the angle grinder (#1211)

Copper (8 kg, 198 rub) and lead (15 kg, 212 rub) cable and catenary wire (15 kg, 540 rub) stay on the floor until you own the grinder (1500 rub). Aluminium (6 kg) is free to take.
Measured with the real rolls (200 nights of depot 6, values as in `loot_roll_test`); "plain" = no rare or exceptional things, no box parts, no relays.

| Place | All loot lying there | Best 20 kg bag |
|---|---|---|
| Depot 6, everything | 11007 -> 7618 rub (-31 %) | 3849 -> 3849 (0 %) |
| Depot 6, plain loot | 7108 -> 3720 (-48 %) | 657 -> 657 (0 %) |
| Depot 6, only the gate side and the halls, without the boxes | 1635 -> 1148 (-30 %) | 627 -> 593 (-5 %) |
| PGR, everything | 3138 -> 2742 (-13 %) | 1889 -> 1807 (-4 %) |
| PGR, plain loot | 1659 -> 1263 (-24 %) | 453 -> 382 (-16 %) |

A beginner is limited by the bag, not by the loot, so the start stays about as rich: 3-4 plain bags still buy the grinder.
With the handcart too (80 kg in all) the loss is larger: 2-10 % over the whole depot, 28 % at the gate side and halls, 9-19 % in the PGR.

## Unscrewing radiators and rims (#1287)

Only pieces lying in their place; what you threw down is taken at once. Rods and beams are unchanged. No room in the bag (nor on a cart at hand): refused at once, in silence, nothing is unscrewed. "Heard" = by a calm guard with hearing 30 m, in the open.

| | Radiator | Rim | Noise | Heard up to |
|---|---|---|---|---|
| Bare hands | 6 s | 4 s | 0.70 | 21 m |
| Wrench | 1.5 s | 1.5 s | 0.18 | 5 m |
