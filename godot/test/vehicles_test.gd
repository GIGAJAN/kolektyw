# Headless test of vehicles (vehicle_logic.gd, garage_panel.gd, save_state.gd bag_capacity): the bicycle locks the far pins,
# buying a Lada unlocks them and raises the bag limit, too little money refuses, a heavier bag after a switch leaves overflow behind.
#   godot --headless --path godot -s res://test/vehicles_test.gd
# Prints "VEHICLES OK" (exit 0) or "VEHICLES FAIL: <reason>" (exit 1).
extends SceneTree

const V := preload("res://scripts/vehicle_logic.gd")
const GarageScript := preload("res://scripts/garage_panel.gd")

var _panel: Node
var _done := false

func _initialize() -> void:
	if _run():
		return

func _run() -> bool:
	DirAccess.remove_absolute("user://save.json")
	var gs := root.get_node("GameState")
	gs.reset_state()
	var places: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/travel_places.json"))["places"]
	var by := {}
	for p in places:
		by[String(p["id"])] = p
	if V.access_of(gs, by["phoneExchange"])["locked"] != true or V.access_of(gs, by["radarBase"])["locked"] != true:
		return _fail("bicycle should lock the phone exchange and radar base")
	if V.access_of(gs, by["kolkhoz"])["locked"] or V.access_of(gs, by["depot"])["locked"]:
		return _fail("bicycle should open tier 1 and the depot")
	if String(V.access_of(gs, by["phoneExchange"])["need"]) != "Łada 2105":
		return _fail("need text wrong: %s" % V.access_of(gs, by["phoneExchange"])["need"])
	if absf(gs.bag_capacity() - 20.0) > 0.01:
		return _fail("bicycle capacity %s" % gs.bag_capacity())
	gs.state["money"] = 1999
	var r: Dictionary = V.buy(gs, "lada")
	if r["ok"] or String(gs.state["vehicle"]) != "bicycle" or int(gs.state["money"]) != 1999:
		return _fail("buying without enough money should refuse and change nothing")
	gs.state["money"] = 2500
	r = V.buy(gs, "lada")
	if not r["ok"] or int(gs.state["money"]) != 500 or String(gs.state["vehicle"]) != "lada":
		return _fail("buying the Lada failed: %s" % r)
	if V.access_of(gs, by["phoneExchange"])["locked"] or not V.access_of(gs, by["radarBase"])["locked"]:
		return _fail("Lada should open tier 2 but not the radar base (tier 4)")
	if absf(gs.bag_capacity() - 40.0) > 0.01:
		return _fail("Lada capacity %s, want 40" % gs.bag_capacity())
	if V.buy(gs, "lada")["ok"]:
		return _fail("buying twice should refuse")
	# 35 kg in the bag (three 10 kg pieces... use whatever heavy item exists), then back to the bicycle: overflow stays behind.
	var items: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")))["ITEMS"]
	var heavy := ""
	for id in items:
		var w := float(items[id]["weightKg"])
		if w >= 5.0 and w <= 10.0:
			heavy = String(id)
			break
	if heavy == "":
		return _fail("no 5-10 kg item to test with")
	while gs.bag_weight() + float(items[heavy]["weightKg"]) <= 39.0:
		gs.bag_add(heavy)
	var before: int = (gs.state["bag"] as Array).size()
	var note: String = V.select(gs, "bicycle")
	if note == "" or not note.begins_with("Nie zmieści się"):
		return _fail("no overflow note when going back to the bicycle: '%s'" % note)
	if gs.bag_weight() > 20.0 + 1e-6 or (gs.state["bag"] as Array).size() >= before or gs.count_item(heavy) == 0:
		return _fail("overflow was not left behind in the cellar")
	_panel = GarageScript.new()
	root.add_child(_panel)  # its _ready runs next frame, so the panel part is in _process
	return false

func _process(_delta: float) -> bool:
	if _panel == null or _done:
		return false
	_done = true
	var gs := root.get_node("GameState")
	_panel.open()
	if not _panel.is_open:
		return _fail("garage panel did not open")
	gs.state["money"] = 9000
	if not _panel.buy("uaz") or absf(gs.bag_capacity() - 70.0) > 0.01:
		return _fail("buying the UAZ through the panel failed")
	_panel.close()
	DirAccess.remove_absolute("user://save.json")
	print("VEHICLES OK")
	quit(0)
	return true

func _fail(reason: String) -> bool:
	print("VEHICLES FAIL: ", reason)
	quit(1)
	return true
