# Balance notes

Numbers live in `src/data/`; this file explains why they are what they are, so the next balance pass (#93) knows what to move.

## Elevator

Data: `src/data/elevator.js` (the estimate table is also there as a comment). Goal: the whole elevator takes **about 40-60 in-game days**. A raid takes one day, so days are roughly raids.

### How much metal a raid gives

From `src/data/loot.js` (what lies around), `src/data/items.js` (what is inside each piece) and the bag sizes (bicycle 20 kg, Lada +20, UAZ +50). Assumption: the bag is about 80% full when you come home.

| Tier / vehicle | Carried | Copper | Steel | Aluminium | Lead |
|---|---|---|---|---|---|
| 1 kolkhoz, bicycle | 16 kg | 5.6 | 1.7 | 2.9 | 0.8 |
| 2-3 depot and similar, Lada | 32 kg | 17 | 2.7 | 1.3 | 4 |
| 3-4 big sites, UAZ | 56 kg | 34 | 5 | 0.2 | 9 |

A typical run is about 12 bicycle, 18 Lada and 20 UAZ raids (about 50 days), which finds roughly 1050 kg copper, 170 kg steel, 60 kg aluminium and 260 kg lead. Steel and aluminium are scarce (only motor windings, lead cable and aluminium cable contain them), so the elevator takes about half of them. Copper is the money metal: the elevator takes about a quarter, every donated kilo is a kilo not sold.

### The six stages

| # | Stage | Needs | About day |
|---|---|---|---|
| 1 | Fundament | 40 kg steel | 20 |
| 2 | Wieża | 30 kg aluminium, 25 kg steel | 28 |
| 3 | Zasilanie | 50 kg burnt copper, 30 kg bright copper | 36 |
| 4 | Lina | 120 kg bright copper, 30 kg steel | 45 |
| 5 | Sterowanie | 1 kg silver, 50 g gold, 30 g palladium | 52 |
| 6 | Start | 20 000 rub. | 55 |

Stage 5 can only be done with Wave E's electronics from the radar bases: no loot table gives gold or palladium before that, on purpose (about 35 000 rub. worth at board prices, small but real). The launch money comes on top of upgrades (about 10 000) and the UAZ (4 500); copper sales at roughly 70 rub./kg cover that.

If the finished game turns out faster or slower than 40-60 days, scale the needs of stages 1-4 first; stage 5 and 6 depend on Wave E.

### Special orders and reputation

Data: `src/data/orders.js`. The owner offers 2 orders a day, you may carry 1 (2 from reputation 20). Reward = kg x board price at the time of the offer x a multiplier (x1.8 for copper up to x3 for cheap steel). Deadline 4-10 days. Delivering gives +4 to +12 reputation, missing the deadline takes the same amount away (never below 0). Reputation 0-100 gives up to +8% on every sale at the official scrapyard, makes later orders ask for up to twice the kilos, and unlocks bigger templates (20, 30, 40, 50).

Orders ask for steel and aluminium on purpose: they compete with the elevator, which is the "sell or build" tension. Brass is not ordered until a raid can really give it.
