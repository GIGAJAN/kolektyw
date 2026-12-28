# Headless test of the random loot of depot 6 (#1101, scripts/loot_roll.gd, data/depot6/loot_roll.json), no scene:
# 1000 nights of rolls: each area's average share of the value (#1099 plan), how much one area's night swings, pieces per
# rarity, total weight and the best 20 kg bag; same seed + day = same roll; a piece taken after midnight does not hide a
# spot of the next roll; an old save loads and rolls.
#   godot --headless --path godot -s res://test/loot_roll_test.gd
# Prints "LOOT ROLL OK" (exit 0) or "LOOT ROLL FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const LootRoll := preload("res://scripts/loot_roll.gd")

const NIGHTS := 1000
const SEED := 4242
# area -> wanted average share of the value in %, as planned in #1099
# The new works buildings (#1162, accepted 27.12): the store and the power station took theirs from the halls and the office.
const SHARES := {"gate": 10.0, "halls": 19.0, "workshops": 20.0, "foundry": 10.0, "office": 16.0, "loco": 10.0, "trafo": 5.0, "water": 5.0, "store": 6.0, "power": 4.0}
# areas with a pool of their own that count into a bigger one
const PART_OF := {"motor": "gate", "dispatch": "gate", "canteen": "gate", "steel": "workshops", "highPower": "power", "highSteel": "workshops"}
const SLACK := 3.0                  # share points either way (#1099's; the person allows 5)
const SWING := [0.5, 1.5]           # one area's night (without the exceptional things) over its own average
const SWING_NIGHTS := 0.9           # ... on at least this share of the nights
const BEST_BAG := [3600.0, 4400.0]  # average, rub
const BAG_MOST := 6000.0            # any night
const MIN_KG := 196.0
const BAG_KG := 20.0
const EXCEPTIONAL := ["military_board", "silver_spoons", "traction_motor"]
const RARE := ["wristwatch", "old_coins", "medal", "circuit_board"]
const BETTER := ["power_cable_copper", "lead_sheathed_cable", "motor_winding", "old_radio", "relay_silver"]
const LEAST_COMMON := 40   # "always plenty"
const LEAST_BETTER := 20
const ELEVATOR := {"silver": 400.0, "gold": 15.0, "palladium": 10.0}  # stage 5, grams

var _fails: Array[String] = []
var _items: Dictionary
var _metals: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and _fails.size() < 30:
		_fails.append(why)

# What a piece is worth: its price, else its metals. Raw copper counts at 36 (stripped cable), as in the #1099 test.
func _value(id: String) -> float:
	var d: Dictionary = _items[id]
	for key in ["priceRub", "pawnValue"]:
		if float(d.get(key, 0)) > 0.0:
			return float(d[key])
	var y: Dictionary = d.get("yields", {})
	var sum := 0.0
	for part in [[d.get("contains", {}), 1.0], [y.get("kg", {}), 1.0], [y.get("grams", {}), 0.001]]:
		for m: String in part[0]:
			var price := 36.0 if m == "copper" else float((_metals.get(m, {}) as Dictionary).get("pricePerKg", 0.0))
			sum += price * float(part[0][m]) * float(part[1])
	return sum

# The most valuable 20 kg of one night (0/1 knapsack in 50 g steps).
func _best_bag(roll: Array) -> float:
	var cap := int(round(BAG_KG / 0.05))
	var best := PackedFloat64Array()
	best.resize(cap + 1)
	for s in roll:
		var w := int(round(float(_items[s["item"]]["weightKg"]) / 0.05))
		var v := _value(s["item"])
		if v <= 0.0 or w > cap:
			continue
		for c in range(cap, w - 1, -1):
			var with := best[c - w] + v
			if with > best[c]:
				best[c] = with
	return best[cap]

func _run() -> void:
	_items = GameData.load_data("items")["ITEMS"]
	_metals = GameData.load_data("metals")["METALS"]
	_nights()
	_same_and_different()
	_midnight_and_old_save()
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("LOOT ROLL OK")
		quit(0)
	else:
		for f in _fails:
			print("LOOT ROLL FAIL: ", f)
		quit(1)

func _nights() -> void:
	var d := LootRoll.data()
	var spots := LootRoll.candidates(d)
	var area_of := {}
	var cand := {}
	for s: Dictionary in spots:
		var a: String = PART_OF.get(s["area"], s["area"])
		area_of[s["id"]] = a
		cand[a] = int(cand.get(a, 0)) + 1
		_check(SHARES.has(a), "spot %s is in no area" % s["id"])
	var box_area := {}
	for b: Dictionary in d["boxes"]["BOXES"]:
		for a: String in d["rules"]["areas"]:
			for bld: String in d["rules"]["areas"][a]:
				for it: Dictionary in d["buildings"]:
					var r: Dictionary = it.get("rect", {})
					if it.get("id") == bld and Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]).grow(0.4).has_point(Vector2(b["pos"][0], b["pos"][2])):
						box_area[b["id"]] = PART_OF.get(a, a)
	_check(box_area.size() == (d["boxes"]["BOXES"] as Array).size(), "an electrical box is in no area: %s" % str(box_area))

	var value := {}    # area -> sum over the nights
	var plain := {}    # area -> per night, without the exceptional things
	var pieces := {}
	for a: String in SHARES:
		value[a] = 0.0
		plain[a] = []
		pieces[a] = 0
	var tiers := {"common": [], "better": [], "rare": [], "exceptional": []}
	var seen_item := {}
	var seen_spot := {}
	var bags := []
	var kgs := []
	var grams := {"silver": 0.0, "gold": 0.0, "palladium": 0.0}
	var total := 0.0
	var on_floor := 0.0
	for day in range(1, NIGHTS + 1):
		var roll := LootRoll.roll(d, SEED, day)
		var ids := {}
		var night := {}
		var n := {"common": 0, "better": 0, "rare": 0, "exceptional": 0}
		var ex := {}
		var kg := 0.0
		for e: Dictionary in roll:
			var item := String(e["item"])
			var id := String(e["id"])
			_check(not ids.has(id), "day %d: two pieces with the id %s" % [day, id])
			ids[id] = true
			_check(id.ends_with("@%d" % day), "day %d: id %s without its day" % [day, id])
			var base := id.get_slice("@", 0)
			var a: String = box_area[e["box"]] if e.has("box") else area_of[base]
			if not e.has("box"):
				seen_spot[base] = true
				on_floor += 1.0
			seen_item[item] = true
			var tier := "exceptional" if EXCEPTIONAL.has(item) else ("rare" if RARE.has(item) else ("better" if BETTER.has(item) else "common"))
			n[tier] += 1
			var v := _value(item)
			value[a] += v
			total += v
			pieces[a] += 1
			kg += float(_items[item]["weightKg"])
			if tier == "exceptional":
				_check(not ex.has(item), "day %d: two of %s" % [day, item])
				ex[item] = true
			else:
				night[a] = float(night.get(a, 0.0)) + v
			var y: Dictionary = (_items[item].get("yields", {}) as Dictionary).get("grams", {})
			for m: String in grams:
				grams[m] += float(y.get(m, 0.0))
		for a: String in SHARES:
			plain[a].append(float(night.get(a, 0.0)))
		for t: String in tiers:
			tiers[t].append(n[t])
		bags.append(_best_bag(roll))
		kgs.append(kg)

	print("LOOT ROLL %d nights, %.1f floor and wall pieces a night of %d spots, plus %d in the boxes" % [NIGHTS, on_floor / NIGHTS, spots.size(), (d["boxes"]["depot"] as Array).size()])
	for a: String in SHARES:
		var share := 100.0 * float(value[a]) / total
		var list: Array = plain[a]
		var avg := 0.0
		for v: float in list:
			avg += v
		avg /= NIGHTS
		var inside := 0
		for v: float in list:
			if v >= SWING[0] * avg and v <= SWING[1] * avg:
				inside += 1
		print("LOOT ROLL %-10s %5.1f %% (want %2.0f)  %5.0f rub a night, %4.1f pieces of %2d spots; without the exceptional %.2f-%.2f x average, %.1f %% of nights in %.1f-%.1f" % [
			a, share, SHARES[a], float(value[a]) / NIGHTS, float(pieces[a]) / NIGHTS, cand.get(a, 0), list.min() / avg, list.max() / avg, 100.0 * inside / NIGHTS, SWING[0], SWING[1]])
		_check(absf(share - float(SHARES[a])) <= SLACK, "%s has %.1f %% of the value, want %.0f +-%.0f" % [a, share, SHARES[a], SLACK])
		_check(inside >= SWING_NIGHTS * NIGHTS, "%s: only %d of %d nights within %.1f-%.1f of its average" % [a, inside, NIGHTS, SWING[0], SWING[1]])
	for t: String in tiers:
		var list: Array = tiers[t]
		var hist := {}
		var sum := 0
		for v: int in list:
			sum += v
			hist[v] = int(hist.get(v, 0)) + 1
		print("LOOT ROLL %-11s %.2f a night, %d-%d%s" % [t, float(sum) / NIGHTS, list.min(), list.max(), "  nights per count %s" % str(hist) if t in ["rare", "exceptional"] else ""])
		if t == "rare":
			_check(list.min() >= 2 and list.max() <= 3, "rare a night %d-%d, want 2-3" % [list.min(), list.max()])
		if t == "exceptional":
			_check(list.max() <= 2 and list.min() == 0, "exceptional a night %d-%d, want 0-2" % [list.min(), list.max()])
			_check(int(hist.get(1, 0)) > NIGHTS * 0.6 and hist.has(0) and hist.has(2), "exceptional is not 'usually one': %s" % str(hist))
		if t == "common":
			_check(list.min() >= LEAST_COMMON, "only %d common pieces one night" % list.min())
		if t == "better":
			_check(list.min() >= LEAST_BETTER, "only %d better pieces one night" % list.min())
	var bag := 0.0
	var all_kg := 0.0
	for i in NIGHTS:
		bag += bags[i]
		all_kg += kgs[i]
	bag /= NIGHTS
	print("LOOT ROLL value %.0f rub a night; %.0f kg (%.0f-%.0f); best %.0f kg bag %.0f rub on average, %.0f-%.0f" % [total / NIGHTS, all_kg / NIGHTS, kgs.min(), kgs.max(), BAG_KG, bag, bags.min(), bags.max()])
	_check(kgs.min() >= MIN_KG, "only %.1f kg of loot one night" % kgs.min())
	_check(bag >= BEST_BAG[0] and bag <= BEST_BAG[1], "best bag %.0f rub on average, want %.0f-%.0f" % [bag, BEST_BAG[0], BEST_BAG[1]])
	_check(bags.max() <= BAG_MOST, "best bag %.0f rub one night, never above %.0f" % [bags.max(), BAG_MOST])
	var raids := 0.0
	var parts := []
	for m: String in grams:
		var a_night := float(grams[m]) / NIGHTS
		parts.append("%s %.1f g (%.1f raids)" % [m, a_night, ELEVATOR[m] / a_night])
		raids = maxf(raids, ELEVATOR[m] / a_night)
	print("LOOT ROLL elevator stage 5, everything with metal taken: %s -> %.1f raids" % [", ".join(parts), raids])
	for id: String in EXCEPTIONAL + RARE + BETTER:
		_check(seen_item.has(id), "%s never appears" % id)
	var never := spots.filter(func(s: Dictionary) -> bool: return not seen_spot.has(s["id"])).map(func(s: Dictionary) -> String: return s["id"])
	_check(never.is_empty(), "spots never used: %s" % str(never))
	_check(spots.size() >= 1.8 * on_floor / NIGHTS, "%d candidate spots for %.0f pieces (want about twice)" % [spots.size(), on_floor / NIGHTS])

func _same_and_different() -> void:
	var d := LootRoll.data()
	var a := LootRoll.roll(d, SEED, 3)
	_check(a == LootRoll.roll(d.duplicate(true), SEED, 3), "same seed and day, two different rolls")
	var strip := func(roll: Array) -> Array: return roll.map(func(e: Dictionary) -> String: return e["id"].get_slice("@", 0) + " " + e["item"])
	_check(strip.call(a) != strip.call(LootRoll.roll(d, SEED, 4)), "day 3 and day 4 roll the same")
	_check(strip.call(a) != strip.call(LootRoll.roll(d, SEED + 1, 3)), "two seeds roll the same")

func _midnight_and_old_save() -> void:
	var gs := root.get_node("GameState")
	gs.reset_state()
	var day1 := LootRoll.floor_list(1)
	var first: String = day1[0]["id"]
	var late: String = day1[1]["id"]
	gs.mark_picked("depot", first)
	gs.mark_picked("depot", "stone1")
	gs.state["day"] = 2  # midnight in the raid
	_check(gs.is_picked("depot", first), "after midnight a piece taken before it is back on the standing floor")
	_check(not gs.is_picked("depot", "stone1"), "the stone did not come back the next day")
	gs.mark_picked("depot", late)
	_check(gs.is_picked("depot", first) and gs.is_picked("depot", late), "a piece taken after midnight dropped the earlier one")
	gs.mark_picked("depot", "stone2")
	_check(gs.is_picked("depot", "stone2") and gs.is_picked("depot", late), "stone and roll marks do not live together")
	var day2 := LootRoll.floor_list(2)
	_check(day2.all(func(e: Dictionary) -> bool: return not gs.is_picked("depot", e["id"])), "yesterday's takes hide spots of today's roll")
	gs.state["day"] = 4
	_check(not gs.is_picked("depot", first) and not (gs.state["picked"] as Dictionary).has("depot"), "old marks are kept for ever")

	# a save from before #1101: no lootDay, plain ids
	var old := FileAccess.open(gs.save_path, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": 2, "day": 7, "worldSeed": 991, "picked": {"depot": ["day:7", "w1", "b1_k1"]}}))
	old.close()
	gs.reset_state()
	_check(gs.load_game(), "the old save did not load")
	_check(int(gs.state["lootDay"]) == 0 and LootRoll.standing_day() == 7 and int(gs.state["worldSeed"]) == 991, "old save: day %s, seed %s" % [LootRoll.standing_day(), gs.state["worldSeed"]])
	var now := LootRoll.floor_list()
	_check(not now.is_empty() and now.all(func(e: Dictionary) -> bool: return not gs.is_picked("depot", e["id"])), "old save: the roll is missing pieces")
