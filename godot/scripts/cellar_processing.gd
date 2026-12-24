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
		parts.append("%s %s" % [amount_text(id, float(metals[id]), 0.1), String(names[id]["name"])])
	return ", ".join(parts)

# A metal the buyer prices per gram (data/market.json PRECIOUS).
static func per_gram(metal_id: String) -> bool:
	return metal_id in (GameData.load_data("market")["PRECIOUS"]["metals"] as Array)

# How much of a metal, for any screen: under a kilo of a per-gram metal reads "0,8 g" (in kilos it rounded to "0 kg").
static func amount_text(metal_id: String, kg: float, step: float = 0.01) -> String:
	if per_gram(metal_id) and kg > 0.0 and kg < 1.0:
		return ("%.1f" % (kg * 1000.0)).trim_suffix(".0").replace(".", ",") + " g"  # "0,8 g", "10 g"
	return "%s kg" % kg_text(kg, step)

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

# ---- electronics dismantling (port of src/minigames/dismantling.js logic + electronicsBench.js) ----


# The bench takes every electronics item that gives metals (a catalytic converter has no yields: not for this bench).
static func is_dismantlable(item_id: String) -> bool:
	var it: Dictionary = _items().get(item_id, {})
	return String(it.get("kind", "")) == "electronics" and it.has("yields")

# What a perfect dismantle gives, as metal id -> kg (copper comes out "burnt").
static func perfect_yields(item_id: String) -> Dictionary:
	var y: Dictionary = _items()[item_id]["yields"]
	var out := {}
	for m in (y["grams"] as Dictionary).keys():
		if float(y["grams"][m]) > 0.0:
			out[m] = float(y["grams"][m]) / 1000.0
	for m in (y["kg"] as Dictionary).keys():
		if float(y["kg"][m]) > 0.0:
			out["copper_burnt" if m == "copper" else String(m)] = float(y["kg"][m])
	return out

static func metals_value(metals: Dictionary) -> float:
	var prices: Dictionary = GameData.load_data("metals")["METALS"]
	var sum := 0.0
	for m in metals.keys():
		sum += float(metals[m]) * float(prices[m]["pricePerKg"])
	return sum

# The bench level's effects {yieldMult, minigame: {zoneMult, heatMult}}. No generator fuel yet (no power module), as strip.
static func electronics_tool(gs: Node) -> Dictionary:
	var levels: Array = GameData.load_data("upgrades")["UPGRADES"]["electronicsBench"]["levels"]
	var lvl := clampi(int(gs.state["upgrades"]["electronicsBench"]), 1, levels.size() - 1)
	return levels[lvl]["effects"]

# What can go on the bench: [{item, count}] from the wardrobe and the bag together, the most valuable first.
static func dismantle_options(gs: Node) -> Array:
	var count := {}
	for e in gs.state["inventory"]:
		if is_dismantlable(String(e["item"])):
			count[String(e["item"])] = int(count.get(String(e["item"]), 0)) + int(e["count"])
	for id in gs.state["bag"]:
		if is_dismantlable(String(id)):
			count[String(id)] = int(count.get(String(id), 0)) + 1
	var out: Array = []
	for id in count.keys():
		out.append({"item": id, "count": count[id]})
	out.sort_custom(func(a, b): return metals_value(perfect_yields(a["item"])) > metals_value(perfect_yields(b["item"])))
	return out

# One piece is used up (wardrobe first, then the bag) and its metals go to the shared stock. False = it is gone already.
static func dismantle(gs: Node, item_id: String, yields: Dictionary) -> bool:
	if not gs.remove_item(item_id, 1):
		var at: int = (gs.state["bag"] as Array).find(item_id)
		if at < 0:
			return false
		gs.bag_remove_at(at)
	for m in yields.keys():
		gs.add_metal(m, float(yields[m]))
	return true

# "1.2 g Złoto, 0.40 kg Aluminium"
static func yields_text(yields: Dictionary) -> String:
	var names: Dictionary = GameData.load_data("metals")["METALS"]
	var parts: Array = []
	for m in yields.keys():
		var amount := amount_text(m, float(yields[m])) if per_gram(m) else "%.2f kg" % float(yields[m])
		parts.append("%s %s" % [amount, String(names[m]["name"])])
	return ", ".join(parts)

# ---- raw scrap at the torch and anvil (port of src/cellar/scrapStation.js) ----

static func is_scrap(item_id: String) -> bool:
	return String(_items().get(item_id, {}).get("kind", "")) == "scrap"

# The catalytic converter (#865) is broken open at the same anvil, but it is its own family: never part of "everything",
# one can at a time, and the grams of its ceramic core are fixed (data/scrap_station.json "converter").
static func converter_cfg() -> Dictionary:
	return GameData.load_data("scrap_station")["converter"]

static func is_converter(item_id: String) -> bool:
	return item_id == String(converter_cfg()["item"])

static func on_anvil(item_id: String) -> bool:
	return is_scrap(item_id) or is_converter(item_id)

# The level's effects {yield, seconds, secondsPerKg, heatPerKg, smokeFactor}. No generator fuel yet (no power module).
static func scrap_tool(gs: Node) -> Dictionary:
	var levels: Array = GameData.load_data("upgrades")["UPGRADES"]["scrapStation"]["levels"]
	var lvl := clampi(int(gs.state["upgrades"]["scrapStation"]), 1, levels.size() - 1)
	return levels[lvl]["effects"]

# What the anvil takes, from the wardrobe and the bag together: [{item, count}], converters last.
static func scrap_options(gs: Node) -> Array:
	var count := {}
	for e in gs.state["inventory"]:
		if on_anvil(String(e["item"])):
			count[String(e["item"])] = int(count.get(String(e["item"]), 0)) + int(e["count"])
	for id in free_bag(gs):
		if on_anvil(String(id)):
			count[String(id)] = int(count.get(String(id), 0)) + 1
	var out: Array = []
	for id in count.keys():
		if not is_converter(id):
			out.append({"item": id, "count": count[id]})
	for id in count.keys():
		if is_converter(id):
			out.append({"item": id, "count": count[id]})
	return out

static func scrap_kg(batch: Array) -> float:
	var kg := 0.0
	for e: Dictionary in batch:
		kg += float(_items()[String(e["item"])]["weightKg"]) * int(e["count"])
	return kg

static func scrap_seconds(gs: Node, batch: Array) -> float:
	var fx := scrap_tool(gs)
	if batch.size() == 1 and is_converter(String(batch[0]["item"])):  # longer than a radiator, however light
		var c := converter_cfg()
		var ref := [{"item": c["refItem"], "count": int(batch[0]["count"])}]
		return float(c["timeMult"]) * (float(fx["seconds"]) + float(fx["secondsPerKg"]) * scrap_kg(ref))
	return float(fx["seconds"]) + float(fx["secondsPerKg"]) * scrap_kg(batch)

# Metal from `count` pieces at a yield share. Steel scrap as the old game: whole weight x yield = steel (rust and all).
# The old game had no other scrap; cans and battery plates give their own metals (items.json) x yield, plastic burns off.
static func scrap_yields(item_id: String, count: int, share: float) -> Dictionary:
	var it: Dictionary = _items()[item_id]
	var contains: Dictionary = it.get("contains", {})
	if is_converter(item_id):  # the shell's steel loses the level's share; platinum and palladium are the same at any level
		var can := {}
		for m: String in contains.keys():
			can[m] = float(contains[m]) * count * (share if m == "steel" else 1.0)
		return can
	if contains.has("steel"):
		return {"steel": float(it["weightKg"]) * count * share}
	var out := {}
	for m: String in contains.keys():
		if m != "plastic" and m != "rust":
			out["copper_burnt" if m == "copper" else m] = float(contains[m]) * count * share
	return out

# The bag without the pieces already on their way to the anvil, waiting for the host's answer (#1061).
static func free_bag(gs: Node) -> Array:
	var bag: Array = (gs.state["bag"] as Array).duplicate()
	for id in gs.get_meta("bag_held", []):
		bag.erase(id)
	return bag

# One batch at the anvil. The wardrobe and metals change at once (the host can put those back), but the bag is mine alone,
# so its pieces stay in it until the host says yes (as the vehicle purchase, #1038). `done(got, ok)` tells the station.
static func scrap_batch(gs: Node, batch: Array, done: Callable) -> Dictionary:
	var got := process_scrap(gs, batch, true)
	if got.is_empty():
		return got
	var taken: Array = got["bag"]
	gs.set_meta("bag_held", gs.get_meta("bag_held", []) + taken)
	gs.save_game()
	gs.after_agreed(func(ok: bool, _why: String) -> void:
		var held: Array = gs.get_meta("bag_held", [])
		for id in taken:
			held.erase(id)
		gs.set_meta("bag_held", held)
		if ok and not taken.is_empty():
			for id in taken:
				var at: int = (gs.state["bag"] as Array).find(id)
				if at >= 0:
					gs.bag_remove_at(at)
				else:
					gs.remove_item(String(id), 1)  # unpacked into the wardrobe while we waited
			gs.save_game()
		if done.is_valid():
			done.call(got, ok))
	return got

# Uses up the batch (wardrobe first, then the bag), adds the metals and the Heat. Returns {kg, metals, heat, bag}, {} if all
# gone. `hold_bag`: leave the bag pieces where they are and only list them in "bag" (scrap_batch takes them later).
static func process_scrap(gs: Node, batch: Array, hold_bag := false) -> Dictionary:
	var fx := scrap_tool(gs)
	var kg := 0.0
	var smoke := 0.0   # Heat before the level's smoke factor
	var metals := {}
	var bag := free_bag(gs)
	var from_bag: Array = []
	for e: Dictionary in batch:
		var id := String(e["item"])
		if not on_anvil(id):
			continue
		var n := 0
		for i in int(e["count"]):
			if not gs.remove_item(id, 1):
				if not bag.has(id):
					break
				bag.erase(id)
				from_bag.append(id)
				if not hold_bag:
					gs.bag_remove_at((gs.state["bag"] as Array).find(id))
			n += 1
		if n == 0:
			continue
		var piece_kg := float(_items()[id]["weightKg"]) * n
		kg += piece_kg
		# A converter's Heat is its own number (#1070), everything else goes by weight.
		smoke += float(converter_cfg()["heat"]) * n if is_converter(id) else piece_kg * float(fx["heatPerKg"])
		add_up(metals, scrap_yields(id, n, float(fx["yield"])))
	if kg <= 0.0:
		return {}
	for m: String in metals.keys():
		gs.add_metal(m, float(metals[m]))
	var before := float(gs.state["heat"])
	gs.state["heat"] = clampf(before + smoke * float(fx["smokeFactor"]), 0.0, 100.0)
	return {"kg": kg, "metals": metals, "heat": float(gs.state["heat"]) - before, "bag": from_bag}

static func scrap_text(done: Dictionary) -> String:
	return "Przerobiono %s kg złomu → %s · +%d Heat" % [kg_text(float(done["kg"]), 0.1), metals_text(done["metals"]), int(roundf(float(done["heat"])))]
