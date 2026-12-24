# Headless balance test of the depot 6 loot (#1099, data/depot6/loot.json + boxes.json, parts behind pliers included).
#   godot --headless --path godot -s res://test/depot6_loot_balance_test.gd
# Each area's share of the whole loot's value, the total weight and the most one 20 kg bag can carry off.
# Prints "DEPOT6 LOOT BALANCE OK" (exit 0) or "DEPOT6 LOOT BALANCE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

# name -> [wanted share in %, buildings]
const GROUPS := {
	"gate": [10.0, ["portiernia", "stolowka", "kotlownia", "magMat", "kantor", "budkaWag"]],
	"halls": [25.0, ["lakiernia", "halaWag", "halaLok", "zaplecze"]],
	"workshops": [20.0, ["warsztaty", "przybudowka", "kuznia", "socjal"]],
	"foundry": [10.0, ["odlewnia", "garaz", "sprez"]],
	"office": [20.0, ["biuro"]],
	"loco": [10.0, ["lokomotywownia", "magazyn"]],
	"trafo": [5.0, ["trafo"]],
}
const SLACK := 3.0                  # share points either way
const BEST_BAG := [3600.0, 4400.0]  # rub
const MIN_KG := 196.0
const BAG_KG := 20.0
const MOST := {"silver_spoons": 1, "military_board": 1, "traction_motor": 1}

var _fails: Array[String] = []
var _items: Dictionary
var _metals: Dictionary

func _initialize() -> void:
	_items = GameData.load_data("items")["ITEMS"]
	_metals = GameData.load_data("metals")["METALS"]
	_run()
	if _fails.is_empty():
		print("DEPOT6 LOOT BALANCE OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 LOOT BALANCE FAIL: ", f)
		quit(1)

# What a piece is worth: its price, else its metals. Raw copper counts at 36 (stripped cable).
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

# Every piece of a raid: [spot id, item id, pos].
func _spots() -> Array:
	var out := []
	for p in GameData.load_data("depot6/loot")["depot"]:
		out.append([String(p["id"]), String(p["item"]), p["pos"]])
	var boxes := GameData.load_data("depot6/boxes")
	var by := {}
	for part in boxes["depot"]:
		by[part["id"]] = part
	for b in boxes["BOXES"]:
		for id in (b["items"] as Array) + (b.get("more", []) as Array):
			out.append([String(id), String(by[id]["item"]), b["pos"]])
	return out

# The smallest building around a spot: the small ones stand inside the big rectangles.
func _building(pos: Array) -> String:
	var at := Vector2(float(pos[0]), float(pos[2]))
	var best := ""
	var area := INF
	for it in GameData.load_data("depot6/buildings")["ITEMS"]:
		var r: Dictionary = it["rect"]
		var rect := Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])
		if rect.grow(0.4).has_point(at) and rect.get_area() < area:
			area = rect.get_area()
			best = String(it["id"])
	return best

# The most valuable 20 kg of the whole depot (0/1 knapsack in 50 g steps).
func _best_bag(spots: Array) -> float:
	var cap := int(round(BAG_KG / 0.05))
	var best := PackedFloat64Array()
	best.resize(cap + 1)
	for s in spots:
		var w := int(round(float(_items[s[1]]["weightKg"]) / 0.05))
		var v := _value(s[1])
		for c in range(cap, w - 1, -1):
			best[c] = maxf(best[c], best[c - w] + v)
	return best[cap]

func _run() -> void:
	var group_of := {}
	var value := {}
	var kg := {}
	var count := {}
	var seen := {}
	for g: String in GROUPS:
		value[g] = 0.0
		kg[g] = 0.0
		for b: String in GROUPS[g][1]:
			group_of[b] = g
	var spots := _spots()
	var total := 0.0
	var total_kg := 0.0
	for s in spots:
		var g: String = group_of.get(_building(s[2]), "")
		var v := _value(s[1])
		var w := float(_items[s[1]]["weightKg"])
		total += v
		total_kg += w
		count[s[1]] = int(count.get(s[1], 0)) + 1
		if seen.has(s[0]):
			_fails.append("two spots with the id " + String(s[0]))
		seen[s[0]] = true
		if g == "":
			_fails.append("spot %s is in no area of the plan" % s[0])
			continue
		value[g] += v
		kg[g] += w
	for g: String in GROUPS:
		var share := 100.0 * float(value[g]) / total
		var want := float(GROUPS[g][0])
		print("DEPOT6 BALANCE %-10s %5.1f %% (want %2.0f)  %6.1f kg  %5.0f rub" % [g, share, want, kg[g], value[g]])
		if absf(share - want) > SLACK:
			_fails.append("%s has %.1f %% of the value, want %.0f +-%.0f" % [g, share, want, SLACK])
	var bag := _best_bag(spots)
	print("DEPOT6 BALANCE total %d pieces, %.1f kg, %.0f rub, best %.0f kg bag %.0f rub" % [spots.size(), total_kg, total, BAG_KG, bag])
	print("DEPOT6 BALANCE count %s" % str(count))
	if total_kg < MIN_KG:
		_fails.append("only %.1f kg of loot (want %.0f or more)" % [total_kg, MIN_KG])
	if bag < BEST_BAG[0] or bag > BEST_BAG[1]:
		_fails.append("best bag %.0f rub, want %.0f-%.0f" % [bag, BEST_BAG[0], BEST_BAG[1]])
	for id: String in MOST:
		if int(count.get(id, 0)) != int(MOST[id]):
			_fails.append("%d x %s, want %d" % [int(count.get(id, 0)), id, MOST[id]])
