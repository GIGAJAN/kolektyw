#!/usr/bin/env python3
"""Zlomiarz balance simulation (dev tool only, not loaded by the game, no build step).

Run:   python3 -I tools/balance/sim.py            (median of 200 runs + one sample timeline)
       python3 -I tools/balance/sim.py --runs 500 --seed 7 --locations

It plays one raid per in-game day: picks the best location the vehicle and tools allow,
rolls the loot like src/raid/generator/ does, fills the bag, processes the cable
(burn or strip), sells at board prices, buys upgrades in a fixed sensible order and
donates to the space elevator. It is a rough model: it exists so that a number
change in src/data/*.js can be tried in seconds. See docs/BALANCE.md for the assumptions.

The data is READ from src/data/*.js with a tiny JS-literal parser (so it never drifts).
The upgrade prices are read from src/data/upgrades.js by regex; only what each upgrade level
DOES for the sim (copper yield, dismantling yield) is mirrored in the UPG table below.
Locations: the fixed piles of the test building and the depot are mirrored (TEST_PILE, DEPOT_PILE).
"""
import argparse, json, math, os, random, re, statistics, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
DATA = os.path.join(ROOT, 'src', 'data')


# ---------------------------------------------------------------- reading the JS data files
def js_object(file, name):
    """Return the value of `export const NAME = <literal>;` from a data file as Python data."""
    text = open(os.path.join(DATA, file), encoding='utf-8').read()
    m = re.search(r'export const %s\s*=\s*' % re.escape(name), text)
    start = m.end()
    depth, i, instr = 0, start, None
    while True:  # find the end of the literal (matching bracket), skipping strings and comments
        c = text[i]
        if instr:
            if c == '\\': i += 1
            elif c == instr: instr = None
        elif text.startswith('//', i):
            i = text.index('\n', i)
        elif c in '\'"':
            instr = c
        elif c in '{[':
            depth += 1
        elif c in '}]':
            depth -= 1
            if depth == 0: break
        i += 1
    src = text[start:i + 1]
    src = re.sub(r'/\*.*?\*/', '', src, flags=re.S)
    out, j, instr = [], 0, None
    while j < len(src):  # drop // comments, turn 'x' strings into "x"
        c = src[j]
        if instr:
            if c == '\\': out.append(c + src[j + 1]); j += 2; continue
            if c == instr: out.append('"'); instr = None
            else: out.append(c if not (c == '"' and instr == "'") else '\\"')
        elif src.startswith('//', j):
            j = src.index('\n', j); continue
        elif c in '\'"':
            instr = c; out.append('"')
        else:
            out.append(c)
        j += 1
    src = ''.join(out)
    src = re.sub(r'0x[0-9a-fA-F]+', lambda m: str(int(m.group(0), 16)), src)
    src = re.sub(r'([{,]\s*)([A-Za-z_]\w*|\d+)\s*:', r'\1"\2":', src)
    src = re.sub(r',(\s*[}\]])', r'\1', src)
    return json.loads(src)


ITEMS = js_object('items.js', 'ITEMS')
METALS = js_object('metals.js', 'METALS')
LOOT = js_object('loot.js', 'LOOT')
GEN = js_object('generator.js', 'GENERATOR')
VEHICLES = js_object('vehicles.js', 'VEHICLES')
TOOLS = js_object('tools.js', 'TOOLS')
ELEV = js_object('elevator.js', 'ELEVATOR_STAGES')
MARKET = js_object('market.js', 'MARKET')
PRECIOUS = js_object('market.js', 'PRECIOUS')
GARAGE = js_object('buyers.js', 'GARAGE')
LOMBARD = js_object('buyers.js', 'LOMBARD')
# raid.js has arithmetic (20 * 60) the mini parser cannot read, so pull out just the live-wire chances
_m = re.search(r'chanceByTier:\s*\{([^}]*)\}', open(os.path.join(DATA, 'raid.js'), encoding='utf-8').read())
RAIDC = {'live': {'chanceByTier': {k: float(v) for k, v in re.findall(r'(\d+):\s*([\d.]+)', _m.group(1))}}}
PLAYER = js_object('player.js', 'PLAYER')
DISM = js_object('minigames.js', 'DISMANTLING')
TOOLS_RULE_THICK = js_object('tools.js', 'TOOL_RULES')['thickCableKg']

# ---------------------------------------------------------------- src/data/upgrades.js
# upgrades.js imports other files, so the mini parser cannot read it. The PRICES are read with a
# regex (file order: stove 2,3; stripping bench 2,3; electronics bench 2,3; generator 1,2; lab 2,3),
# the EFFECTS the sim uses are mirrored here (copperYield / yieldMult of each level).
_prices = [int(x) for x in re.findall(r'^\s*price:\s*(\d+)', open(os.path.join(DATA, 'upgrades.js'), encoding='utf-8').read(), flags=re.M)]
assert len(_prices) == 10, 'upgrades.js layout changed: update tools/balance/sim.py'
UPG = {
    'stove': {'prices': _prices[0:2]},
    'bench': {'prices': _prices[2:4], 'copperYield': [1.0, 1.1, 0.95]},
    'elec':  {'prices': _prices[4:6], 'yieldMult': [DISM['baseYieldMult'], 0.93, 1.0]},
    'gen':   {'prices': _prices[6:8]},
    'chem':  {'prices': _prices[8:10]},
}


# ---------------------------------------------------------------- assumptions (see docs/BALANCE.md)
A = {
    'strip_quality': 0.85,      # share of copper the stripping minigame keeps on average (nicks, stuck insulation)
    'dismantle_quality': 0.75,  # average dismantling minigame quality (share of the perfect yield)
    'pieces_seen': 0.75,        # share of the loot a player actually finds in the time (hidden on shelves, far rooms)
    'fill': 0.9,                # a bag counts as full at this share (the last pieces do not fit)
    'pickup_cap': {1: 14, 2: 14, 3: 14, 4: 12},  # pieces you can grab in 240 s (walking, cutting, hazards)
    'fail': {'test': 0.03, 'kolkhoz': 0.05, 'panelBlock': 0.10, 'phoneExchange': 0.14, 'depot': 0.16, 'radarBase': 0.22},
    'valuable_found': 0.7,      # share of valuables you spot
    'fuel_cost_per_day': 20,    # canisters, once you own a generator
    'rep_bonus_per_day': 0.0015, 'rep_bonus_max': 0.06,   # scrapyard reputation, from selling and orders
    'wish_price': 60,           # rub/kg a player puts on steel/aluminium while the elevator still needs it
    'hunt_money': 2500,         # a player with this much cash and a stuck elevator goes hunting steel
    'order_bonus': 0.03,        # orders: a small extra on top of normal sales once the player is regular
}

# Locations: how they roll loot. test/depot have fixed piles (src/raid/testBuilding.js, depot.js).
TEST_PILE = ['extension_cord', 'telephone_cable', 'lead_sheathed_cable', 'power_cable_aluminium', 'extension_cord',
             'coax_cable', 'power_cable_copper', 'motor_winding']
DEPOT_PILE = ['catenary_wire', 'telephone_cable', 'lead_sheathed_cable', 'power_cable_copper', 'catenary_wire']
LOCATIONS = {
    'test':          {'tier': 1, 'fixed': TEST_PILE},
    'kolkhoz':       {'tier': 1, 'gen': 'kolkhoz'},
    'panelBlock':    {'tier': 1, 'gen': 'panelBlock'},
    'phoneExchange': {'tier': 2, 'gen': 'phoneExchange'},
    'depot':         {'tier': 3, 'fixed': DEPOT_PILE},
    'radarBase':     {'tier': 4, 'gen': 'radarBase', 'needs': 'bolt_cutters'},   # the fence gate is padlocked
}

# Purchase plan: first item that is not owned yet and is affordable is bought, in this order
# (the player saves up for the first unaffordable one only if it is a "key" item).
PLAN = [
    ('upg', 'stove', 2), ('veh', 'lada'), ('tool', 'bolt_cutters'), ('upg', 'bench', 2), ('tool', 'angle_grinder'),
    ('upg', 'elec', 2), ('tool', 'insulated_gloves'), ('tool', 'voltage_tester'), ('veh', 'uaz'),
    ('upg', 'gen', 1), ('upg', 'stove', 3), ('upg', 'bench', 3), ('upg', 'elec', 3), ('upg', 'chem', 2),
]
KEY = {('veh', 'lada'), ('veh', 'uaz'), ('tool', 'angle_grinder')}   # worth waiting for


def price_of(step):
    kind = step[0]
    if kind == 'upg': return UPG[step[1]]['prices'][step[2] - 2]
    if kind == 'tool': return TOOLS[step[1]]['price']
    return VEHICLES[step[1]]['price']


# ---------------------------------------------------------------- the player
VALUE_CACHE = {}
ELEV_METALS = ('steel', 'aluminium', 'copper_burnt', 'copper_bright')


class Player:
    def __init__(s, rng):
        s.rng = rng
        s.day, s.money = 0, 0.0
        s.vehicle = 'bicycle'
        s.tools = set()
        s.lv = {'stove': 1, 'bench': 1, 'elec': 1, 'gen': 0, 'chem': 1}
        s.metals = {}
        s.stage, s.donated = 0, {}
        s.price_f = {m: 1.0 for m in PRECIOUS['metals']}   # precious metals: demand factor (sells push it down)
        s.hunt_days = 0
        s.focus = False   # True on a day the player goes hunting steel/aluminium for the elevator
        s.log = []        # (day, text)
        s.income = 0.0
        s.bought = []

    # --- capacity, tier access
    def cap(s):
        return PLAYER['bagCapacityKg'] + VEHICLES[s.vehicle]['bonusKg']

    def max_tier(s):
        return VEHICLES[s.vehicle]['maxTier']

    def owns(s, step):
        if step[0] == 'upg': return s.lv[step[1]] >= step[2]
        if step[0] == 'tool': return step[1] in s.tools
        return s.vehicle == step[1] or (step[1] == 'lada' and s.vehicle == 'uaz')

    def shadow(s, m):
        """What a kilo is worth to the player when the elevator still needs it. Steel and aluminium sell for
        almost nothing but are the bottleneck, so a smart player hauls them (a 'wish price'); on a hunting
        day (the elevator is stuck on a metal) every needed kilo counts a lot."""
        base = METALS[m]['pricePerKg']
        if m not in ELEV_METALS or s.stage >= len(ELEV): return base
        left = sum(st['needs'].get(m, 0) for st in ELEV[s.stage:]) - s.donated.get(m, 0)
        if left <= s.metals.get(m, 0): return base
        if s.focus and m in s.elevator_needs(): return 400   # today is a metal-hunting day
        return max(base, A['wish_price']) if m in ('steel', 'aluminium') else base

    # --- what one piece of an item is worth once processed (rubles, at base price)
    def piece_value(s, item_id, copper_as):
        it = ITEMS[item_id]
        other = 0.02 if s.focus else 1.0   # on a hunting day only the needed metals count
        if it.get('valuable'):
            return it['pawnValue'] * (sum(LOMBARD['conditionRange']) / 2) * other
        total = 0.0
        if it['kind'] == 'cable':
            for m, kg in it['contains'].items():
                if m == 'plastic': continue
                if m == 'copper':
                    if copper_as == 'bright':
                        total += kg * s.shadow('copper_bright') * UPG['bench']['copperYield'][s.lv['bench'] - 1] * A['strip_quality']
                    else:
                        total += kg * s.shadow('copper_burnt')
                else:
                    total += kg * s.shadow(m) * (1 if m in ELEV_METALS else other)
        else:
            q = A['dismantle_quality'] * UPG['elec']['yieldMult'][s.lv['elec'] - 1]
            for m, g in it['yields']['grams'].items():
                total += g / 1000 * METALS[m]['pricePerKg'] * q * 0.8 * other   # x0.8: the board's depth penalty on big batches
            for m, kg in it['yields']['kg'].items():
                mm = 'copper_burnt' if m == 'copper' else m
                total += kg * s.shadow(mm) * q
        return total

    # --- roll the loot of a raid
    def roll_raid(s, loc):
        cfg = LOCATIONS[loc]
        tier = cfg['tier']
        rng = s.rng
        pieces = []
        if 'fixed' in cfg:
            pieces = [(i, False) for i in cfg['fixed']]
        else:
            gcfg = GEN['types'][cfg['gen']]
            table = LOOT['types'][gcfg['loot']]
            live = RAIDC['live']['chanceByTier'].get(str(table['tier']), 0)
            n_rooms = rng.randint(*gcfg['rooms'])
            counts, rooms = {}, [gcfg['entrance']]
            counts[gcfg['entrance']] = 1
            tw = gcfg['weights']
            while len(rooms) < n_rooms:
                names = [k for k in tw if counts.get(k, 0) < GEN['templates'][k].get('max', 99)]
                if not names: break
                k = rng.choices(names, [tw[k] for k in names])[0]
                counts[k] = counts.get(k, 0) + 1
                rooms.append(k)
            # locked rooms: shut without bolt cutters, with cutters they pay 3 draws instead of 1
            k = rng.randint(*gcfg['lockedRooms']) if gcfg.get('lockedRooms') else 0
            marked = set(rng.sample(range(1, len(rooms)), min(len(rooms) - 1, k)))
            has_cutters = 'bolt_cutters' in s.tools
            locked = marked if has_cutters else set()
            shut = set() if has_cutters else marked
            cables = [(i, w) for i, w in table['cables'] if i in ITEMS]
            vals = [(i, w) for i, w in LOOT['valuables'] if i in ITEMS]
            for idx, r in enumerate(rooms):
                if idx in shut: continue
                mult = LOOT['roomMultiplier'].get(r, 1)
                draws = 3 if idx in locked else 1
                for _ in range(draws):
                    lo, hi = table['perRoom']
                    wanted = rng.uniform(lo, hi + 1) * mult
                    n = int(wanted) + (1 if rng.random() < wanted % 1 else 0)
                    for _ in range(n):
                        item = rng.choices([c[0] for c in cables], [c[1] for c in cables])[0]
                        pieces.append((item, rng.random() < live))
                    if rng.random() < table['valuableChance'] * mult:
                        item = rng.choices([c[0] for c in vals], [c[1] for c in vals])[0]
                        pieces.append((item, False))
        return tier, pieces, 'fixed' in cfg

    # --- pick pieces into the bag
    def fill_bag(s, tier, pieces, copper_as, fixed=False):
        rng, cap = s.rng, s.cap()
        seen = []
        for item, live in pieces:
            it = ITEMS[item]
            if it.get('valuable'):
                if rng.random() > A['valuable_found']: continue
            elif not fixed and rng.random() > A['pieces_seen']: continue
            if live and 'insulated_gloves' not in s.tools: continue
            if it['kind'] == 'cable' and it['weightKg'] >= TOOLS_RULE_THICK and 'angle_grinder' not in s.tools: continue
            seen.append(item)
        seen.sort(key=lambda i: -s.piece_value(i, copper_as) / ITEMS[i]['weightKg'])
        bag, weight, n = [], 0.0, 0
        for item in seen:
            if n >= A['pickup_cap'][tier]: break
            w = ITEMS[item]['weightKg']
            if weight + w <= cap * A['fill'] + 1e-9:
                bag.append(item); weight += w; n += 1
        return bag, weight

    def expected_value(s, loc, trials=40):
        """Average value of a raid at `loc` with today's kit, counting the risk of failing (half the bag lost)."""
        total = 0.0
        for _ in range(trials):
            tier, pieces, fixed = s.roll_raid(loc)
            bag, _ = s.fill_bag(tier, pieces, 'bright', fixed)
            v = sum(s.piece_value(i, 'bright') for i in bag)
            total += v
        v = total / trials
        p = A['fail'][loc] * (0.8 if 'voltage_tester' in s.tools else 1)
        return v * (1 - p * 0.5)

    def cached_value(s, loc):
        """expected_value, remembered per kit (it only depends on vehicle, tools, bench levels and what the elevator wants)."""
        wants = tuple(s.shadow(m) > METALS[m]['pricePerKg'] for m in ELEV_METALS)
        key = (loc, s.focus, s.vehicle, frozenset(s.tools), s.lv['bench'], s.lv['elec'], wants, s.copper_need_burnt())
        if key not in VALUE_CACHE:
            VALUE_CACHE[key] = s.expected_value(loc, 60)
        return VALUE_CACHE[key]

    # --- a day
    def best_location(s):
        best, bv = None, -1
        for loc, cfg in LOCATIONS.items():
            if cfg['tier'] > s.max_tier(): continue
            if cfg.get('needs') and cfg['needs'] not in s.tools: continue
            v = s.cached_value(loc)
            if v > bv: best, bv = loc, v
        return best

    def copper_need_burnt(s):
        """The elevator stage wants burnt copper that we do not have yet: burn today's copper."""
        if s.stage >= len(ELEV): return False
        need = ELEV[s.stage]['needs'].get('copper_burnt', 0) - s.donated.get('copper_burnt', 0)
        return need > s.metals.get('copper_burnt', 0) + 1e-9

    def hunting(s):
        """The elevator is stuck on steel/aluminium and the player has money for everything else: go hunting it."""
        if s.stage >= len(ELEV): return False
        need = s.elevator_needs()
        stuck = any(m in need and s.metals.get(m, 0) < need[m] for m in ELEV_METALS)
        return stuck and all(s.owns(x) for x in KEY) and s.money > A['hunt_money']

    def raid(s):
        s.focus = s.hunting()
        s.hunt_days += s.focus
        loc = s.best_location()
        tier, pieces, fixed = s.roll_raid(loc)
        copper_as = 'burnt' if s.copper_need_burnt() else 'bright'
        bag, _ = s.fill_bag(tier, pieces, copper_as, fixed)
        failed = s.rng.random() < A['fail'][loc] * (0.8 if 'voltage_tester' in s.tools else 1)
        if failed:
            bag = bag[: len(bag) - len(bag) // 2]   # half of the items are lost
        got_money = 0.0
        for item in bag:
            it = ITEMS[item]
            if it.get('valuable'):
                got_money += it['pawnValue'] * s.rng.uniform(*LOMBARD['conditionRange'])
            elif it['kind'] == 'cable':
                for m, kg in it['contains'].items():
                    if m == 'plastic': continue
                    if m == 'copper':
                        if copper_as == 'bright':
                            kg *= UPG['bench']['copperYield'][s.lv['bench'] - 1] * A['strip_quality']
                            s.add('copper_bright', kg)
                        else:
                            s.add('copper_burnt', kg)
                    else:
                        s.add(m, kg)
            else:
                q = A['dismantle_quality'] * UPG['elec']['yieldMult'][s.lv['elec'] - 1]
                for m, g in it['yields']['grams'].items():
                    s.add(m, g / 1000 * q)
                for m, kg in it['yields']['kg'].items():
                    s.add('copper_burnt' if m == 'copper' else m, kg * q)
        s.focus = False
        s.money += got_money
        s.income += got_money
        return loc, failed

    def add(s, m, kg):
        s.metals[m] = s.metals.get(m, 0) + kg

    # --- elevator
    def elevator_needs(s):
        if s.stage >= len(ELEV): return {}
        st = ELEV[s.stage]['needs']
        return {m: n - s.donated.get(m, 0) for m, n in st.items() if n - s.donated.get(m, 0) > 1e-9}

    def reserved(s):
        """Metals the player does not sell: what the current and later stages still need.
        Steel and aluminium are always kept (nobody pays for steel); copper and money only once
        the shopping plan is done enough (Lada, UAZ, grinder bought)."""
        res = {}
        core_done = all(s.owns(x) for x in [('veh', 'lada'), ('veh', 'uaz'), ('tool', 'angle_grinder')])
        for idx in range(s.stage, len(ELEV)):
            for m, n in ELEV[idx]['needs'].items():
                if m == 'money': continue
                if m.startswith('copper') and not core_done: continue
                if idx > s.stage and m.startswith('copper') and idx - s.stage > 1: continue
                n -= s.donated.get(m, 0) if idx == s.stage else 0
                res[m] = res.get(m, 0) + max(0, n)
        return res

    def donate(s):
        while s.stage < len(ELEV):
            moved = False
            for m, need in s.elevator_needs().items():
                have = s.money if m == 'money' else s.metals.get(m, 0)
                if m == 'money':
                    if have >= need and not s.plan_wants_money():
                        s.money -= need; s.donated[m] = s.donated.get(m, 0) + need; moved = True
                else:
                    use = min(have, need)
                    if use > 1e-9:
                        s.metals[m] -= use; s.donated[m] = s.donated.get(m, 0) + use
                        moved = True
            if not s.elevator_needs():
                s.log.append((s.day, 'elevator stage %d done: %s' % (s.stage + 1, ELEV[s.stage]['name'])))
                s.stage += 1; s.donated = {}
                continue
            if not moved: break

    def plan_wants_money(s):
        # the launch money is only taken once the key purchases are done
        return not all(s.owns(x) for x in KEY)

    # --- selling
    def sell(s):
        bonus = 1 + min(A['rep_bonus_max'], A['rep_bonus_per_day'] * s.day) + (A['order_bonus'] if s.day > 15 else 0)
        res = s.reserved()
        for m, kg in list(s.metals.items()):
            sellable = kg - res.get(m, 0)
            if sellable <= 1e-9: continue
            if m in PRECIOUS['metals']:
                g = sellable * 1000
                depth = PRECIOUS['depthGrams'][m]
                f = s.price_f[m]
                pay = METALS[m]['pricePerKg'] / 1000 * f * depth * (1 - math.exp(-g / depth))
                s.price_f[m] = f * math.exp(-g / depth)
            else:
                pay = sellable * METALS[m]['pricePerKg']
            s.metals[m] -= sellable
            s.money += pay * bonus
            s.income += pay * bonus
        for m in s.price_f:   # the price recovers a little every day
            s.price_f[m] += (1 - s.price_f[m]) * MARKET['pullToBase']

    # --- buying
    def shop(s):
        for step in PLAN:
            if s.owns(step): continue
            price = price_of(step)
            if s.money >= price:
                if step[0] == 'upg':
                    s.lv[step[1]] = step[2]
                elif step[0] == 'tool':
                    s.tools.add(step[1])
                else:
                    s.vehicle = step[1]
                s.money -= price
                label = {'upg': '%s level %s' % (step[1], step[2] if len(step) > 2 else ''), 'tool': step[1], 'veh': step[1]}[step[0]]
                s.log.append((s.day, 'bought ' + label))
                s.bought.append((s.day, label))
            elif step in KEY:
                break   # save up for it before spending on cheaper extras
        if s.lv['gen'] > 0:
            s.money -= A['fuel_cost_per_day']

    def play(s, max_days=140):
        first_raids = []
        while s.day < max_days and s.stage < len(ELEV):
            s.day += 1
            loc, failed = s.raid()
            first_raids.append(loc)
            s.sell(); s.donate(); s.shop(); s.donate()
        s.locs = first_raids
        return s


# ---------------------------------------------------------------- reports
def milestones(p):
    out = {}
    for d, text in p.log:
        out.setdefault(text, d)
    out['_end'] = p.day if p.stage >= len(ELEV) else None
    return out


def summarise(runs):
    keys = ['first upgrade', 'lada', 'angle_grinder', 'uaz', 'stage1', 'stage2', 'stage3', 'stage4', 'stage5', 'ending (stage 6)']
    table = {k: [] for k in keys}
    for p in runs:
        ms = milestones(p)
        ups = [d for d, t in p.log if t.startswith('bought')]
        table['first upgrade'].append(ups[0] if ups else None)
        table['lada'].append(ms.get('bought lada'))
        table['angle_grinder'].append(ms.get('bought angle_grinder'))
        table['uaz'].append(ms.get('bought uaz'))
        for i in range(1, 6):
            table['stage%d' % i].append(next((d for d, t in p.log if t.startswith('elevator stage %d ' % i)), None))
        table['ending (stage 6)'].append(ms['_end'])
    return table


def med(xs):
    ys = sorted(x for x in xs if x is not None)
    if not ys: return 'never'
    s = '%d' % statistics.median(ys)
    if len(ys) < len(xs): s += ' (%d%% finish)' % (100 * len(ys) // len(xs))
    return s


def location_table(seed):
    """Average money value of one raid at each place, with a typical kit for that vehicle."""
    kits = [
        ('bicycle, no tools', 'bicycle', set()),
        ('bicycle, cutters', 'bicycle', {'bolt_cutters'}),
        ('Lada, cutters+grinder', 'lada', {'bolt_cutters', 'angle_grinder'}),
        ('UAZ, all tools', 'uaz', set(TOOLS)),
    ]
    print('\nExpected value of ONE raid (roubles at board price, failure risk counted):')
    names = list(LOCATIONS)
    print('%-26s' % 'kit' + ''.join('%14s' % n for n in names))
    for label, veh, tools in kits:
        p = Player(random.Random(seed))
        p.stage = len(ELEV)   # no elevator wishes: plain board prices
        p.vehicle, p.tools = veh, set(tools)
        if veh != 'bicycle': p.lv.update({'stove': 2, 'bench': 2, 'elec': 2})
        row = '%-26s' % label
        for loc in names:
            cfg = LOCATIONS[loc]
            if cfg['tier'] > p.max_tier() or (cfg.get('needs') and cfg['needs'] not in p.tools):
                row += '%14s' % '-'
            else:
                row += '%14d' % p.expected_value(loc, 150)
        print(row)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--runs', type=int, default=200)
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--locations', action='store_true', help='also print the value of a raid per place')
    ap.add_argument('--no-sample', action='store_true')
    args = ap.parse_args()
    runs = [Player(random.Random(args.seed * 1000 + i)).play() for i in range(args.runs)]
    t = summarise(runs)
    print('Median day of each milestone over %d runs:' % args.runs)
    for k, v in t.items():
        good = sorted(x for x in v if x is not None)
        rng = '' if not good else '   (10%%-90%%: day %d-%d)' % (good[int(len(good) * .1)], good[int(len(good) * .9)])
        print('  %-18s day %s%s' % (k, med(v), rng))
    if not args.no_sample:
        p = runs[0]
        print('\nSample run (seed %d):' % (args.seed * 1000))
        for d, text in p.log:
            print('  day %3d  %s' % (d, text))
        from collections import Counter
        print('  raids per place:', dict(Counter(p.locs)), ' hunting days:', p.hunt_days)
        print('  places visited by phase:', ' '.join(p.locs[i] for i in range(0, len(p.locs), max(1, len(p.locs) // 12))))
        leftover = {k: round(v, 1) for k, v in p.metals.items() if v > 0.5}
        print('  left in the cellar at the end:', leftover, 'money', int(p.money))
    if args.locations:
        location_table(args.seed)


if __name__ == '__main__':
    main()
