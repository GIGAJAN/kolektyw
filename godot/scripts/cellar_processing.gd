# Pure cellar logic (no nodes), a port of src/cellar/processing.js, the smoke part of heat.js and "unload the bag" (new).
# Every function takes the GameState node, so tests can call them without a scene.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func _items() -> Dictionary:
	return GameData.load_data("items")["ITEMS"]

static func is_cable(item_id: String) -> bool:
	return String(_items()[item_id].get("kind", "")) == "cable"

# Any cable in the stash (the bag does not count: it has to be unloaded first).
static func has_cables(gs: Node) -> bool:
	for e in gs.state["inventory"]:
		if is_cable(String(e["item"])):
			return true
	return false

static func bag_has_cables(gs: Node) -> bool:
	for id in gs.state["bag"]:
		if is_cable(String(id)):
			return true
	return false

static func count_cables(gs: Node) -> int:
	var n := 0
	for e in gs.state["inventory"]:
		if is_cable(String(e["item"])):
			n += int(e["count"])
	return n

# One kind of cable, `count` pieces. Copper comes out as copper_burnt, plastic burns off, other metals stay themselves.
# Returns the metal you got, e.g. {"copper_burnt": 0.8}.
static func process_cable(gs: Node, item_id: String, count: int, copper_as: String) -> Dictionary:
	if not gs.remove_item(item_id, count):
		return {}
	var metals: Dictionary = GameData.load_data("metals")["METALS"]
	var got := {}
	var contains: Dictionary = _items()[item_id].get("contains", {})
	for material in contains.keys():
		if material == "plastic":
			continue
		var metal: String = copper_as if material == "copper" else String(material)
		if not metals.has(metal):
			push_error("Unknown metal after processing: " + metal)
			continue
		got[metal] = float(got.get(metal, 0.0)) + float(contains[material]) * count
	for metal in got.keys():
		gs.add_metal(metal, got[metal])
	return got

# Burns every cable in the stash. Returns {pieces, metals: {copper_burnt: 2.3}, plasticKg} (plastic = smoke).
static func burn_all_cables(gs: Node) -> Dictionary:
	var result := {"pieces": 0, "metals": {}, "plasticKg": 0.0}
	for entry in (gs.state["inventory"] as Array).duplicate():
		var id := String(entry["item"])
		if not is_cable(id):
			continue
		var count := int(entry["count"])
		result["pieces"] += count
		result["plasticKg"] += float(_items()[id].get("contains", {}).get("plastic", 0.0)) * count
		add_up(result["metals"], process_cable(gs, id, count, "copper_burnt"))
	return result

static func add_up(total: Dictionary, more: Dictionary) -> Dictionary:
	for metal in more.keys():
		total[metal] = float(total.get(metal, 0.0)) + float(more[metal])
	return total

# Smoke from burning (heat.js addSmoke): heat += plasticKg * perKgPlastic * smokeFactor, kept in 0..100. Returns the rounded gain.
static func add_smoke(gs: Node, plastic_kg: float) -> int:
	var heat_cfg: Dictionary = GameData.load_data("cellar")["HEAT"]
	var factor := float(stove_effects(gs).get("smokeFactor", 1.0))
	var before := float(gs.state["heat"])
	var after := clampf(before + plastic_kg * float(heat_cfg["perKgPlastic"]) * factor, 0.0, 100.0)
	gs.state["heat"] = after
	return int(roundf(after - before))

static func stove_effects(gs: Node) -> Dictionary:
	var levels: Array = GameData.load_data("upgrades")["UPGRADES"]["stove"]["levels"]
	var lvl := clampi(int(gs.state["upgrades"]["stove"]), 1, levels.size() - 1)
	return levels[lvl]["effects"]

# ---- cable stripping (port of src/minigames/stripping.js logic + nextCableToStrip) ----

# The next single cable to strip: the one with the most copper first.
static func next_cable_to_strip(gs: Node) -> String:
	var best := ""
	var best_cu := -1.0
	for e in gs.state["inventory"]:
		var id := String(e["item"])
		if not is_cable(id):
			continue
		var cu := float(_items()[id].get("contains", {}).get("copper", 0.0))
		if cu > best_cu:
			best_cu = cu
			best = id
	return best

static func strip_tool(gs: Node) -> Dictionary:
	var levels: Array = GameData.load_data("upgrades")["UPGRADES"]["strippingBench"]["levels"]
	var lvl := clampi(int(gs.state["upgrades"]["strippingBench"]), 1, levels.size() - 1)
	return levels[lvl]["effects"]

# Minigame settings for one cable: default + byItem, widened/sped up by the bench tool (band capped at 0.6).
static func strip_config(gs: Node, item_id: String) -> Dictionary:
	var all: Dictionary = GameData.load_data("minigames")["STRIPPING"]
	var cfg: Dictionary = (all["default"] as Dictionary).duplicate()
	cfg.merge((all["byItem"] as Dictionary).get(item_id, {}), true)
	var tool: Dictionary = strip_tool(gs).get("minigame", {"bandMult": 1, "speedMult": 1})
	cfg["sweetWidth"] = minf(0.6, float(cfg["sweetWidth"]) * float(tool["bandMult"]))
	cfg["seconds"] = float(cfg["seconds"]) / float(tool["speedMult"])
	cfg["segments"] = int(all["segments"])
	cfg["waves"] = float(all["waves"])
	return cfg

# slices: Array of "good" | "shallow" | "deep" -> {grade: "bright"|"nicked", quality, yieldMult}.
static func strip_verdict(slices: Array) -> Dictionary:
	var all: Dictionary = GameData.load_data("minigames")["STRIPPING"]
	var n := maxi(1, slices.size())
	var deep := float(slices.count("deep")) / n
	return {
		"grade": "nicked" if deep > float(all["nickLimit"]) else "bright",
		"quality": float(slices.count("good")) / n,
		"yieldMult": maxf(0.0, 1.0 - float(slices.count("shallow")) / n * float(all["shallowLoss"])),
	}

# Turns one cable into metal using the verdict: bright copper if clean, burnt if nicked, less if insulation stayed on,
# then the bench tool's copperYield bonus. Returns the metal you got.
static func strip_with_result(gs: Node, item_id: String, result: Dictionary) -> Dictionary:
	var copper_as := "copper_bright" if result["grade"] == "bright" else "copper_burnt"
	var got := process_cable(gs, item_id, 1, copper_as)
	if got.has(copper_as):
		var lost := float(got[copper_as]) * (1.0 - float(result["yieldMult"]))
		if lost > 0.0 and gs.remove_metal(copper_as, lost):
			got[copper_as] = float(got[copper_as]) - lost
		var bonus := float(got.get("copper_bright", 0.0)) * (float(strip_tool(gs).get("copperYield", 1.0)) - 1.0)
		if bonus > 0.0:
			gs.add_metal("copper_bright", bonus)
			got["copper_bright"] = float(got["copper_bright"]) + bonus
		elif bonus < 0.0 and gs.remove_metal("copper_bright", -bonus):
			got["copper_bright"] = float(got["copper_bright"]) + bonus
	return got

# New in Godot (extraction is not built yet): every piece in the raid bag goes into the stash. Returns the piece count.
static func unload_bag(gs: Node) -> int:
	var bag: Array = gs.state["bag"]
	var n := bag.size()
	if n == 0:
		return 0
	for id in bag:
		gs.add_item(String(id), 1)
	bag.clear()
	gs.bag_changed.emit()
	return n

# ---- text helpers (Polish) ----

# 1 kabel, 2-4 kable, 5+ kabli.
static func pieces_word(n: int) -> String:
	if n == 1:
		return "kabel"
	var last := n % 10
	var last_two := n % 100
	return "kable" if last >= 2 and last <= 4 and (last_two < 12 or last_two > 14) else "kabli"

# "0.8 kg Miedź opalona, 0.5 kg Aluminium"
static func metals_text(metals: Dictionary) -> String:
	var names: Dictionary = GameData.load_data("metals")["METALS"]
	var parts: Array = []
	for id in metals.keys():
		parts.append("%s kg %s" % [kg_text(float(metals[id]), 0.1), String(names[id]["name"])])
	return ", ".join(parts)

# 2.3 -> "2.3", 2.0 -> "2" (JS String(Math.round(n*100)/100)).
static func kg_text(kg: float, step: float = 0.01) -> String:
	var r := snappedf(kg, step)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else str(r)

# 1234 -> "1 234 rub."
static func rub_text(n: float) -> String:
	var s := str(int(roundf(n)))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0 and s[i - 1] != "-":
			out += " "
		out += s[i]
	return out + " rub."

static func stash_weight(gs: Node) -> float:
	var kg := 0.0
	for e in gs.state["inventory"]:
		kg += float(_items()[String(e["item"])]["weightKg"]) * int(e["count"])
	return kg
