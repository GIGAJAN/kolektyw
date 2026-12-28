# Random loot of depot 6 (#1101): what lies where is rolled once per game day, from the save's worldSeed. The roll is a
# pure function of (data, seed, day), so save + load repeats it and a joint raid only has to share the seed and the day.
# Candidate spots: every spot of depot6/loot.json plus depot6/loot_roll.json "spots"; the rules are in loot_roll.json.
# Every id carries its roll's day ("w1@3"): a piece taken after midnight from the standing place never hides a spot of
# the next day's roll (save_state.gd keeps such marks for a day).
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static var _cache := {}      # "seed:day" -> roll of the shipped data
static var _spots_cache: Array = []

# Everything the roll reads. Tests may hand roll() their own.
static func data() -> Dictionary:
	return {
		"spots": GameData.load_data("depot6/loot")["depot"],
		"rules": GameData.load_data("depot6/loot_roll"),
		"boxes": GameData.load_data("depot6/boxes"),
		"buildings": GameData.load_data("depot6/buildings")["ITEMS"],
		"items": GameData.load_data("items")["ITEMS"],
	}

# All candidate spots: {id, pos, area, wall, heavy, table, cart, src (the data entry)}.
static func candidates(d: Dictionary) -> Array:
	var rules: Dictionary = d["rules"]
	var rects := []  # [Rect2, area]
	var area_of := {}
	for a: String in rules["areas"]:
		for b: String in rules["areas"][a]:
			area_of[b] = a
	for it: Dictionary in d["buildings"]:
		if area_of.has(it["id"]):
			var r: Dictionary = it["rect"]
			rects.append([Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]), String(area_of[it["id"]])])
	var out := []
	var table: Array = rules["tableY"]
	for e: Dictionary in (d["spots"] as Array) + (rules["spots"] as Array):
		var pos: Array = e["pos"]
		var at := Vector2(float(pos[0]), float(pos[2]))
		var area := ""
		var size := INF  # the smallest building round the spot
		for r: Array in rects:
			var rect: Rect2 = r[0]
			if rect.grow(0.4).has_point(at) and rect.get_area() < size:
				size = rect.get_area()
				area = r[1]
		area = e.get("area", area)  # the high walkways have a pool of their own (#1163): the climb always pays
		var heavy: bool = e.get("heavy", false)
		if e.has("item"):  # a fixed spot of loot.json: heavy things stay where they were
			heavy = float(d["items"][e["item"]]["weightKg"]) >= float(rules["heavyKg"])
		var y := float(pos[1])
		out.append({"id": String(e["id"]), "pos": pos, "area": area, "wall": e.has("spot"), "heavy": heavy,
			# "floor": the spot lies on a floor as high as a table (the ramp floor of the new store)
			"table": not e.has("spot") and not e.get("floor", false) and y > float(table[0]) and y < float(table[1]),
			"cart": e.get("cart", false) or (rules["cartSpots"] as Array).has(e["id"]), "src": e})
	return out

# The roll: [{id, item, pos, spot?, h?, snap?}] for floor and wall pieces, [{id, item, box, slot, live}] for box slots.
static func roll(d: Dictionary, world_seed: int, day: int) -> Array:
	var rules: Dictionary = d["rules"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("depot6 loot %d %d" % [world_seed, day])
	var spots := candidates(d)
	var taken := {}   # spot index -> item
	var slots := {}   # box part id -> item
	var box_parts: Array = d["boxes"]["depot"]
	var open_slots := []  # slots seen without pliers: a board is never hidden in a pliers-only one
	for b: Dictionary in d["boxes"]["BOXES"]:
		open_slots.append_array(b["items"])

	# the exceptional ones: usually one, never two of a kind
	var ex: Dictionary = rules["exceptional"]
	var left: Dictionary = (ex["items"] as Dictionary).duplicate()
	for i in int(_weighted(rng, ex["count"])):
		var id := _by_weight(rng, left)
		var rule: Dictionary = left[id]
		left.erase(id)
		var area := "" if rule.get("cart", false) else String(_weighted(rng, rule["areas"]))
		var pool := []
		for k in spots.size():
			var s: Dictionary = spots[k]
			if taken.has(k) or s["wall"] or s["table"]:
				continue
			# boards and spoons are the reward for the climb: upstairs only
			if s["cart"] if area == "" else (s["area"] == area and float(s["pos"][1]) > 2.0):
				pool.append(k)
		if not pool.is_empty():
			taken[pool[rng.randi() % pool.size()]] = id

	# the rare ones: two or three in the whole depot
	var rare: Dictionary = rules["rare"]
	for i in int(_weighted(rng, rare["count"])):
		var id := _by_weight(rng, rare["items"])
		var rule: Dictionary = rare["items"][id]
		if rule.get("box", false):
			var free := open_slots.filter(func(s: String) -> bool: return not slots.has(s))
			if not free.is_empty():
				slots[free[rng.randi() % free.size()]] = id
			continue
		var area := String(_weighted(rng, rule["areas"]))
		var pool := []
		for k in spots.size():
			var s: Dictionary = spots[k]
			if not taken.has(k) and s["area"] == area and not s["wall"] and not s["table"] and not s["heavy"]:
				pool.append(k)
		if not pool.is_empty():
			taken[pool[rng.randi() % pool.size()]] = id

	# everything else, area by area: heavy spots first, so light things do not take them
	for on: String in ["heavy", "wall", "table", "floor"]:
		for g: Dictionary in rules["groups"]:
			if g["on"] != on:
				continue
			var first := []
			var second := []  # floor groups use a heavy spot only when the others are gone
			for k in spots.size():
				var s: Dictionary = spots[k]
				if taken.has(k) or s["area"] != g["area"] or s["wall"] != (on == "wall") or s["table"] != (on == "table"):
					continue
				if on == "heavy" and not s["heavy"]:
					continue
				(second if on == "floor" and s["heavy"] else first).append(k)
			_shuffle(rng, first)
			_shuffle(rng, second)
			var pool := first + second
			var n := rng.randi_range(int(g["n"][0]), int(g["n"][1]))
			for k: int in pool:
				if n <= 0:
					break
				var fits := {}
				for id: String in g["items"]:
					if spots[k]["heavy"] or float(d["items"][id]["weightKg"]) < float(rules["heavyKg"]):
						fits[id] = g["items"][id]
				if fits.is_empty():
					continue
				taken[k] = String(_weighted(rng, fits))
				n -= 1

	var out := []
	for k in spots.size():
		if not taken.has(k):
			continue
		var src: Dictionary = spots[k]["src"]
		var e := {"id": "%s@%d" % [spots[k]["id"], day], "item": taken[k], "pos": src["pos"]}
		for key: String in ["spot", "h", "snap"]:
			if src.has(key):
				e[key] = src[key]
		out.append(e)
	var box_of := {}
	for b: Dictionary in d["boxes"]["BOXES"]:
		for id: String in (b["items"] as Array) + (b.get("more", []) as Array):
			box_of[id] = b["id"]
	for p: Dictionary in box_parts:
		var id := String(p["id"])
		var item: String = slots[id] if slots.has(id) else String(_weighted(rng, rules["boxes"]))
		out.append({"id": "%s@%d" % [id, day], "item": item, "box": box_of.get(id, ""), "slot": p["slot"], "live": p.get("live", false)})
	return out

# A key of {key: weight}.
static func _weighted(rng: RandomNumberGenerator, weights: Dictionary) -> Variant:
	var sum := 0.0
	for k in weights:
		sum += float(weights[k])
	var at := rng.randf() * sum
	for k in weights:
		at -= float(weights[k])
		if at < 0.0:
			return k
	return weights.keys().back()

# A key of {key: {"weight": w, ...}}.
static func _by_weight(rng: RandomNumberGenerator, rules: Dictionary) -> String:
	var w := {}
	for k in rules:
		w[k] = rules[k]["weight"]
	return String(_weighted(rng, w))

static func _shuffle(rng: RandomNumberGenerator, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t

# ---- the standing place ----

static func of(world_seed: int, day: int) -> Array:
	var key := "%d:%d" % [world_seed, day]
	if not _cache.has(key):
		_cache[key] = roll(data(), world_seed, day)
	return _cache[key]

static func _state() -> Dictionary:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState").state

# The day of the roll that stands now: the one pinned when the place was built (or by the host), else today.
static func standing_day() -> int:
	var st := _state()
	var pinned := int(st.get("lootDay", 0))
	return pinned if pinned > 0 else int(st["day"])

# Called as the place is built: fixes the day of its roll. In a joint raid, and for a guest, it is the host's pin.
static func build_day(node: Node) -> int:
	var gs := node.get_node("/root/GameState")
	var net := node.get_node_or_null("/root/Net")
	var joint: bool = net != null and net.online and net.raid != null and net.raid.raid_place != ""
	if (joint or gs.net_guest) and int(gs.state.get("lootDay", 0)) > 0:
		return int(gs.state["lootDay"])
	if not gs.net_guest:
		gs.state["lootDay"] = int(gs.state["day"])
	return int(gs.state["day"])

# The standing roll (or the one of `day`): floor and wall pieces only.
static func floor_list(day := 0) -> Array:
	var all := of(int(_state()["worldSeed"]), day if day > 0 else standing_day())
	return all.filter(func(e: Dictionary) -> bool: return not e.has("box"))

# data/depot6/boxes.json with the rolled things in the slots (ids renamed to the roll's).
static func box_cfg(day := 0) -> Dictionary:
	var d := day if day > 0 else standing_day()
	var cfg: Dictionary = GameData.load_data("depot6/boxes").duplicate(true)
	cfg["depot"] = of(int(_state()["worldSeed"]), d).filter(func(e: Dictionary) -> bool: return e.has("box"))
	for b: Dictionary in cfg["BOXES"]:
		for key: String in ["items", "more"]:
			b[key] = (b.get(key, []) as Array).map(func(id: String) -> String: return "%s@%d" % [id, d])
	return cfg

# The item at a spot of the standing roll ("" = no such spot). The host checks a guest's take with it.
static func item_at(spot_id: String) -> String:
	for e: Dictionary in of(int(_state()["worldSeed"]), standing_day()):
		if e["id"] == spot_id:
			return String(e["item"])
	return ""
