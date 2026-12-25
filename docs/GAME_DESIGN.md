# ZŁOMIARZ: Game Design Document

> Working title: **Złomiarz** ("The Scrapper"). We can change it any time.
> A low-poly, first-person scavenging game about stripping copper out of the ruins of a collapsed Soviet republic.
>
> **Status:** the game is built. This document is the original idea; the notes marked **Built** or **Not built** say where the game ended up. What is in the game today is listed in the [README](../README.md).

---

## 1. The pitch

It's the late 1990s in a fictional post-Soviet republic. The factories have closed, the state has fallen apart and the trains run twice a week. You live in an **abandoned cellar** under a panel-block apartment building and make your living the only way left: **scrapping metal**.

You head out into abandoned factories, railway depots, telephone exchanges and military bases. You find the best cable, haul it home and burn or strip it, take electronics apart for the precious metals hidden inside, and then sell to the **skup złomu** (scrapyard) when prices are high.

It plays like an **extraction game**: going in is easy, getting out with a full bag is the hard part. If you stay too long, get greedy or grab a live wire, you lose your haul.

**The goal:** everyone else is leaving the republic, and you are leaving by building a **space elevator out of scrap** in the courtyard (section 8). 

**Visual style** (since the move to Godot, 2026-12-21): 1990s Russia, post-Soviet decay, PS1 graphics, horror, semi-realistic. Low-poly shapes true to real objects, worn and dirty surfaces with fat pixels, hard light and deep darkness, fog, a flashlight cone and a grey-green-rust colour palette. Details: `MOODBOARD.md`.

---

## 2. The core loop

```
        ┌──────────────────────────────────────────────┐
        │                                              │
        ▼                                              │
   [ CELLAR ]  ──pick a location on the map──►  [ RAID ]
   process scrap                                explore, find cable,
   upgrade stations                             avoid danger,
        │                                       fill your bag
        │                                              │
        ▼                                              │
   [ SKUP ZŁOMU ] ◄── extract to your vehicle ─────────┘
   sell at today's prices         (or lose part of your loot)
   (or hold and wait for a better price)
```

1. **Plan:** in the cellar, check the radio for today's metal prices and tips, then choose a location.
2. **Raid:** explore a randomly generated building. Find cable and valuables, work around the dangers and keep an eye on your bag's weight and the time.
3. **Extract:** get back to your vehicle before nightfall, the guard or the building catches you.
4. **Process:** back home, burn or strip the cable, take electronics apart and separate out the metals.
5. **Sell or hold:** sell at the scrapyard, or store the metal and wait for prices to rise.
6. **Upgrade:** spend money on better stations, tools and vehicles, which open up harder and richer locations.

---

## 3. Raids: the locations

Each raid generates a building from **room templates** (corridors, halls, offices, basements), so no two raids are the same. Each location type has its own loot, its own dangers and an unlock requirement.

| Location | Tier | Typical loot | Danger | Unlock |
|---|---|---|---|---|
| **Kolkhoz barn** (collective farm) | 1 | Old extension cords, motor windings, aluminium wire | Stray dogs | Start |
| **Panel block (khrushchyovka)** | 1 | Wiring in the walls, old TVs, radios, fridges | Angry residents, noise | Start |
| **Shop / Univermag** (department store) | 2 | Fridge compressors, cash registers, shop signs | Night watchman | Hand truck |
| **Telephone exchange** | 2 | Masses of thin telephone cable, relays with **silver** contacts | Collapsing floors, darkness | Bolt cutters |
| **Railway depot / station** | 3 | **Catenary wire** (pure copper!), signal relays, traction motors | Trains, railway police | A car (Lada) |
| **Power substation** | 3 | Transformers (copper and steel), thick power cable | **Live high voltage.** Cut the power first! | Insulated gloves and a voltage tester |
| **Kombinat** (giant factory) | 3 | Industrial cable, electric motors, bronze bearings | Guards with dogs, chemical leaks | Angle grinder |
| **Military radar base** | 4 | Soviet electronics with **gold and palladium**, rare capacitors | Patrols, mines in the fields | UAZ van + radiation detector |
| **Abandoned hospital** | 4 | Lead shielding, X-ray machines, sterile silver instruments | Radioactive "hot" rooms | Dosimeter |

> **Built:** boiler house (tier 1, the tutorial), kolkhoz barn (generated every raid), panel block, telephone exchange, railway depot (night; picked by day on the map, you wait until 21:00) and the military radar base. **Not built:** shop/univermag, power substation, kombinat, abandoned hospital. The depot and the radar base are hand-made; the kolkhoz is generated from room templates, with a seed you can repeat (`?debug&scene=kolkhoz&seed=1`). Vehicles gate the places: bicycle (tier 1), Łada 2105 (up to tier 3), UAZ (tier 4).

### Raid rules
- **Weight limit:** your bag fills up. Thick cable is heavy, so choosing *what* to carry out is the main decision of a raid.
- **Time limit:** your flashlight battery drains, and night falls (the clock is visible on your watch).
- **Noise meter:** cutting, grinding and running all make noise. Noise attracts guards, dogs and residents.
- **Extraction point:** your vehicle is parked outside. Walk back to it and press F to leave.
- **Failure:** if you're caught, hurt or still inside when night falls, you escape but **drop part of your bag**. You never lose your cellar or money, so failing stings but isn't devastating. A guard who cuffs you takes all the scrap in your bag, for good (#1117); money goes only if you choose to pay one off.

### Dangers (no shooting, at least at first)
The tension comes from avoidance, not combat:
- **Live wires:** some cables still carry current. Touching one is an instant fail. Use the **voltage tester**, or find the **fuse box** and cut the power (cutting it may alert someone).
- **Guards and watchmen** walk patrol routes with a flashlight cone. Stay out of their light.
- **Dogs** hear noise from far away.
- **Rotten floors** collapse, dropping you to a lower floor (sometimes a lucky shortcut).
- **Radiation zones** (later locations) tick your dosimeter, so get in and out fast.

> **Built:** live wires and the fuse box, guards, dogs, rotten floors, soldiers, mines and radiation at the radar base, and angry residents in the panel block. Tools (bolt cutters, angle grinder, gloves, voltage tester) are bought in the cellar shop.

---

## 4. Cable and scrap: what you're looking for

### Cable types
Not all cable is equal. The game is about recognising the good stuff.

| Cable | Contains | Notes |
|---|---|---|
| Extension cord | Little copper, lots of plastic | Common, low value, light |
| Telephone cable (multi-pair) | Thin copper | Found in bundles; great value for its weight |
| Power cable (thick) | Lots of copper **or aluminium** | Cut the end to check which. Aluminium is a disappointment |
| Lead-sheathed armoured cable | Lead + copper + steel tape | Very heavy, three metals in one |
| Coax / antenna cable | Copper + aluminium braid | Mixed metals, so it needs sorting |
| Catenary wire (railway) | Pure solid copper | Jackpot, but dangerous to get |
| Motor windings | Copper (enamel coating) | Needs taking apart first |

**Inspect mechanic:** look at a cable and press **F** to cut the end and see the core colour: copper (orange), aluminium (silver) or steel (grey). Better tools reveal more (for example, the exact copper percentage).

### Other scrap
- **Electronics:** TVs, radios, telephones, computers, Soviet military boards → take apart for precious metals
- **Motors and transformers** → copper windings + steel
- **Brass taps, valves and door handles** → brass
- **Car batteries** → lead
- **Catalytic converters** (from wrecked cars) → platinum, palladium, rhodium *(not built)*
- **Valuables:** medals, watches, old coins, silver cutlery → sold at the pawnshop, not the scrapyard

---

## 5. The cellar (home base)

Your cellar starts as a damp, empty room with a candle. Every station can be upgraded, and each upgrade changes **how** you play, not just a number.

| Station | Level 1 | Level 2 | Level 3 | What it does |
|---|---|---|---|---|
| **Stove (piec)** | Rusty barrel | Brick stove with chimney | Smelting furnace | Burns insulation off cable. Level 3 melts metal into **ingots**, which sell for more |
| **Stripping bench** | Kitchen knife | Hand cable stripper | Motorised stripping machine | Strips cable *without* burning, which gives "bright" copper (best price) but takes time |
| **Electronics workbench** | Screwdriver | Soldering iron + magnifier | Full repair bench | Opens the **dismantling minigame** for electronics |
| **Chemical lab** | Plastic tubs | Glass lab set | Fume hood | Dissolves components to recover gold, silver and palladium (another minigame) |
| **Power tools station** | Hacksaw | Cordless angle grinder | Plasma cutter | Unlocks cutting thick cable and opening locked doors during raids |
| **Generator** | None | Petrol generator | Diesel generator | Powers the electric stations. Needs fuel |
| **Storage and scales** | Pile in the corner | Sorting bins | Locked metal cabinets | More storage, and shows exact weights and values |
| **Radio** | Old receiver | Shortwave radio | Police scanner | Market news, location tips. Level 3 warns you about police raids |
| **Garage** | Bicycle | Lada 2105 | UAZ van | Carry capacity and which locations you can reach |

> **Built:** stove, stripping bench, electronics bench, chemical lab and generator at levels 1-3, the radio, the garage and the map. **Not built:** a separate power tools station (tools are bought as items instead) and the storage upgrades.

### Burning vs. stripping: the key trade-off
- **Burning** is fast and needs no skill, but gives **burnt copper** (lower price) and makes **smoke**.
- **Stripping** is slow, but gives **bright copper** (highest price) and is silent.
- **Smoke raises "Heat"** (neighbours' suspicion). If Heat gets too high, the **milicja** (police) raid your cellar and confiscate some scrap. The chimney filter upgrade reduces smoke. 

> **Built** ([#116](https://github.com/GIGAJAN/kolektyw/pull/116), [#118](https://github.com/GIGAJAN/kolektyw/pull/118)): smoke from burning (the brick stove halves it), the shady buyer, chemistry-lab fumes and elevator stages all raise Heat. It cools each night. At 75+ the militia raid the cellar when you return and confiscate 25-60% of stored scrap; locked cabinets and storage level 3 protect precious metals. The radio warns from Heat 50 (the police scanner from 35).

---

## 6. Minigames

Each minigame is a small 2D screen that pops up over the 3D game, so each one can be built and tested on its own.

1. **Electronics dismantling:** a circuit board appears. Click screws in the right order, desolder chips (hold the mouse button just long enough without burning the board), and sort the parts into bins: gold pins, palladium capacitors, silver relay contacts, aluminium heatsinks, plastic trash. Speed and accuracy affect the yield.
2. **Cable stripping:** a timing game. Drag the knife along the cable at the right depth: too shallow and nothing happens, too deep and you nick the copper (lower grade).
3. **Chemical lab:** a "recipe" puzzle. Pick the right bath, the right temperature and the right time to separate the metals. Getting it wrong wastes material or releases fumes (Heat).
4. **Smelting (late game):** pour molten metal into moulds without spilling. A steady hand gives a clean ingot.
5. **Inspect and sort:** a quick sorting game at the scales. Separate mixed scrap into the correct bins before selling. Mixed scrap sells as "mixed" (cheap).

---

> **Built:** electronics dismantling, cable stripping and the chemical lab. **Not built:** smelting as a minigame and the sorting game.

## 7. The metal exchange (market)

The **skup złomu** (scrapyard) has a price board that changes every in-game day.

### Metals and starting prices
| Metal | Base price (per kg, in roubles) | Volatility | Notes |
|---|---|---|---|
| Steel / iron | 2 | Low | Heavy, cheap, everywhere |
| Aluminium | 25 | Medium | |
| Lead | 15 | Low | |
| Brass | 40 | Medium | |
| Copper (burnt) | 60 | Medium | |
| Copper (bright) | 80 | Medium | |
| Silver | 6 000 | High | Grams, not kilos, in practice |
| Gold | 400 000 | High | Tiny amounts from electronics |
| Palladium | 300 000 | Very high | Soviet capacitors, catalytic converters |
| Platinum | 250 000 | High | Catalytic converters, lab equipment |

*(The numbers are placeholders for balancing. The point is that a little precious metal is worth a lot of copper.)*

### How prices move
- Every day each price takes a **random step** up or down, scaled by its volatility.
- **Events** heard on the radio cause big swings:
  - "Strike at the copper mines in Chile!" → copper +30% for a few days
  - "Milicja cracking down on scrap buyers" → all prices −15%, but the shady buyer pays more
  - "New tram line being built" → copper demand rises
  - "Flood of Ukrainian aluminium" → aluminium −25%
- **Selling a lot at once lowers the price** (the buyer has limited demand), so spread out big sales.
- A **price history chart** on the board helps you guess trends.

### Buyers
- **Skup złomu (official):** buys everything at board price, no questions.
- **Shady garage buyer:** pays more for "hot" items (catenary wire, marked cable) but sometimes rips you off, and buying from him can raise your Heat.
- **Lombard (pawnshop):** buys valuables (medals, watches, coins).

---

## 8. Progression and goal

- **Money** buys station upgrades, tools and vehicles.
- **Tools** unlock access (bolt cutters → locked fences, angle grinder → thick cable, gloves + tester → substations).
- **Vehicles** unlock farther locations and bigger loads.
- **Reputation** with the scrapyard owner: regular sales unlock better prices and special orders ("I need 50 kg of brass by Friday, I'll pay double").
- **Goal: the space elevator.** Six stages, each needing specific metals, so every kilo is either money for tools or a metre of tether. The courtyard shows each finished stage. The numbers and pacing (about 40-60 in-game days) are in [BALANCE.md](BALANCE.md).

| Stage | Built from | Pushes you towards |
|---|---|---|
| 1. Fundament | Steel | Cheap, heavy scrap: kolkhoz, the garage |
| 2. Wieża | Aluminium and steel | Aluminium cable, panel blocks |
| 3. Zasilanie | Burnt and bright copper | The stripping bench pays off |
| 4. Lina | A lot of bright copper, steel | The Łada and UAZ for big hauls |
| 5. Sterowanie | Silver, gold, palladium | Radar base, dismantling, chemical lab |
| 6. Start | Money | Selling, special orders |

- **Neighbours, the radio and the guard react** to the growing structure. The ending is for you to find; we keep it spoiler-free.
- The earlier alternatives (buy a flat, buy the scrapyard, endless mode) were dropped.

> **Built:** reputation and special orders ([BALANCE.md](BALANCE.md)). Money buys upgrades, tools and vehicles.

---

## 9. Atmosphere

> **Built:** fog and flashlight, a PS1-style retro picture (low-res, dithered), made-up posters and Cyrillic signs, generated sound for every place, radio news and a quiet score. See the [moodboard](MOODBOARD.md).

- Thick fog and a flashlight as the main light source
- A radio in the cellar playing static, news and Soviet-style announcements
- Concrete textures made from simple noise, propaganda posters (made-up ones), rusted signs in Cyrillic
- Sounds: dripping water, distant trains, dogs barking, a crackling fire in the stove
- Day counter and calendar on the cellar wall
- Weather: winter raids are colder (stamina drains faster) but guards stay inside *(not built)*

---

## 10. Scope warning ⚠️

This was a **big** idea. We built it in small playable steps (see [ROADMAP.md](ROADMAP.md)): first a tiny loop (**walk in, grab a cable, walk out, burn it, sell it**), then everything else on top of it.
