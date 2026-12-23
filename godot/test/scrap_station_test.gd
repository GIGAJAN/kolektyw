# Headless test of the torch and anvil (#1033): scrap_minigame.gd (a timed action, as the old game), the scrap functions of
# cellar_processing.gd and scrap_station.gd in the baked cellar. The yields are worked out by hand from items.json.
#   godot --headless --path godot -s res://test/scrap_station_test.gd
# Prints "SCRAP_STATION OK" (exit 0) or "SCRAP_STATION FAIL: <reason>" (exit 1).
extends SceneTree

const Proc := preload("res://scripts/cellar_processing.gd")
const Sounds := preload("res://scripts/scrap_sounds.gd")
const GameData := preload("res://scripts/game_data.gd")

# Grams of metal from ONE piece at level 1 (share 0.85) and level 2 (0.92).
const ONE := {
	"scrap_rod": {"steel": [3400.0, 3680.0]},
	"scrap_radiator": {"steel": [10200.0, 11040.0]},
	"scrap_rim": {"steel": [5950.0, 6440.0]},
	"scrap_beam": {"steel": [15300.0, 16560.0]},
	"milk_can": {"aluminium": [2380.0, 2576.0]},
	"battery_plates": {"lead": [1190.0, 1288.0]},
}

var _frames := 0
var _place: Node
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	print("SCRAP_STATION FAIL: ", why)
	quit(1)
	return true

func _empty(level := 1) -> void:
	_gs.reset_state()
	_gs.state["inventory"].clear()
	_gs.state["bag"].clear()
	_gs.state["metals"].clear()
	_gs.state["heat"] = 0.0
	_gs.state["upgrades"]["scrapStation"] = level

func _grams(metals: Dictionary, m: String) -> float:
	return float(metals.get(m, 0.0)) * 1000.0

# Holds the button on heap i and lets the torch run to the end.
func _work(g: Node, i: int) -> void:
	g.press(i)
	var guard := 0
	while g.phase == "pick" and guard < 100:
		g.step(0.1)
		guard += 1
	guard = 0
	while g.phase == "work" and guard < 10000:
		g.step(0.05)
		guard += 1

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var station := _place.get_node_or_null("ScrapStation")
	if station == null or station.get_children().filter(func(c): return c is Interactable).is_empty():
		return _fail("no ScrapStation with an Interactable in cellar.tscn")
	for s: String in Sounds.SECONDS:
		if Sounds.stream(s) == null or Sounds.stream(s).data.is_empty():
			return _fail("no sound " + s)
	# Every scrap item in the data works and gives exactly the hand-worked grams.
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	for id: String in items:
		if Proc.is_scrap(id) != (String(items[id]["kind"]) == "scrap"):
			return _fail("is_scrap wrong for " + id)
		if Proc.is_scrap(id) and not ONE.has(id):
			return _fail("new scrap item without a worked example: " + id)
	for level: int in [1, 2]:
		for id: String in ONE:
			_empty(level)
			_gs.add_item(id, 1)
			var got := Proc.process_scrap(_gs, [{"item": id, "count": 1}])
			if got.is_empty() or _gs.count_item(id) != 0:
				return _fail(id + " was not used up")
			if (_gs.state["metals"] as Dictionary).size() != 1:
				return _fail("%s gave %s" % [id, _gs.state["metals"]])
			for m: String in ONE[id]:
				if absf(_grams(_gs.state["metals"], m) - float(ONE[id][m][level - 1])) > 0.001:
					return _fail("%s level %d gave %s" % [id, level, _gs.state["metals"]])
			var w := float(items[id]["weightKg"])
			var heat := w * 0.4 * (1.0 if level == 1 else 0.5)
			var secs := (4.0 + 0.1 * w) if level == 1 else (3.0 + 0.08 * w)
			if absf(float(_gs.state["heat"]) - heat) > 1e-6 or absf(Proc.scrap_seconds(_gs, [{"item": id, "count": 1}]) - secs) > 1e-6:
				return _fail("%s level %d heat %s seconds %s" % [id, level, _gs.state["heat"], Proc.scrap_seconds(_gs, [{"item": id, "count": 1}])])
			print("  level %d %s: %s, heat %.2f, %.2f s" % [level, id, _gs.state["metals"], heat, secs])
	# The whole PGR pool: every scrap find, at level 1 and 2.
	var loot: Array = GameData.load_data("pgr/loot")["kolkhoz"]
	for level: int in [1, 2]:
		_empty(level)
		var kg := 0.0
		var n := 0
		for p: Dictionary in loot:
			var id := String(p["item"])
			if Proc.is_scrap(id):
				_gs.add_item(id, 1)
				kg += float(items[id]["weightKg"])
				n += 1
		var got := Proc.process_scrap(_gs, Proc.scrap_options(_gs))
		var total := 0.0
		for m: String in got["metals"]:
			total += float(got["metals"][m])
		print("  PGR level %d: %d finds, %.1f kg of scrap -> %.3f kg metal %s, heat %.1f" % [level, n, kg, total, got["metals"], got["heat"]])
		if n != 15 or absf(kg - 57.6) > 0.001 or not Proc.scrap_options(_gs).is_empty():
			return _fail("PGR scrap pool: %d finds %.1f kg" % [n, kg])
	# Non-scrap is refused; with none the station says so and does not open.
	_empty()
	_gs.add_item("old_tv", 1)
	_gs.add_item("extension_cord", 1)
	if not Proc.process_scrap(_gs, [{"item": "old_tv", "count": 1}]).is_empty() or _gs.count_item("old_tv") != 1:
		return _fail("the anvil took a television")
	station._on_used()
	if station._game != null or paused or not station._hud._text.begins_with("Nie masz złomu"):
		return _fail("opened with no scrap, or no plain line: " + station._hud._text)
	# The view: opens paused, a short tap does nothing, Esc mid-run returns everything, the game runs again.
	_empty()
	_gs.add_item("scrap_radiator", 2)
	_gs.state["bag"].append("milk_can")
	station._on_used()
	var g: Node = station._game
	if g == null or not g.is_open or not paused:
		return _fail("the anvil view did not open")
	var bad := _picture(g)
	if bad != "":
		return _fail(bad)
	g.press(0)
	g.step(0.3)
	g.release()
	g.step(2.0)
	if g.phase != "pick":
		return _fail("a tap started the torch")
	g.press(0)
	g.step(0.7)
	g.step(1.0)
	if g.phase != "work":
		return _fail("holding did not start the torch: " + g.phase)
	g.cancel()
	if station._game != null or paused or _gs.count_item("scrap_radiator") != 2 or _gs.state["bag"] != ["milk_can"] or not _gs.state["metals"].is_empty() or float(_gs.state["heat"]) != 0.0:
		return _fail("Esc mid-run consumed something or left the game paused")
	# A finished run: one kind leaves the store, then the other leaves the bag; the upgrade counts at once.
	station._on_used()
	g = station._game
	_work(g, 0)
	if _gs.count_item("scrap_radiator") != 0 or absf(_grams(_gs.state["metals"], "steel") - 20400.0) > 0.001 or _gs.state["bag"] != ["milk_can"]:
		return _fail("radiators: %s %s" % [_gs.state["metals"], _gs.state["bag"]])
	g.step(3.0)
	_gs.state["upgrades"]["scrapStation"] = 2
	_work(g, 0)
	if not _gs.state["bag"].is_empty() or absf(_grams(_gs.state["metals"], "aluminium") - 2576.0) > 0.001:
		return _fail("the can from the bag at level 2: %s %s" % [_gs.state["metals"], _gs.state["bag"]])
	g.step(3.0)
	if station._game != null or paused:
		return _fail("the view stayed open with nothing left")
	# "Everything" (the sack), as the old game: all kinds in one run.
	_empty()
	_gs.add_item("scrap_rod", 2)
	_gs.add_item("battery_plates", 1)
	station._on_used()
	g = station._game
	if g.options.size() != 3 or g.batch_of(2).size() != 2:
		return _fail("no 'everything' heap: %s" % [g.options])
	_work(g, 2)
	if absf(_grams(_gs.state["metals"], "steel") - 6800.0) > 0.001 or absf(_grams(_gs.state["metals"], "lead") - 1190.0) > 0.001:
		return _fail("everything gave " + str(_gs.state["metals"]))
	g.cancel()
	var hosted: Node = (load("res://scripts/scrap_station.gd") as GDScript).new()
	hosted.with_model = true
	root.add_child(hosted)
	if hosted.get_node_or_null("AnvilProp") == null:
		return _fail("a hosted station brings no anvil")
	hosted.free()
	print("SCRAP_STATION OK")
	quit(0)
	return true

# Every heap is on the screen and the mouse on it picks it.
func _picture(g: Node) -> String:
	var v: Control = g._view
	v.vp.size = Vector2i(768, 432)
	v.camera.fov = float(v._cfg["camera"]["fov"])
	v._intro = 1.0
	v.sync(0.0)
	for i in g.options.size():
		var p: Vector2 = v.camera.unproject_position(v.option_pos(i) + Vector3(0, 0.08, 0))
		if p.x < 30.0 or p.y < 30.0 or p.x > 738.0 or p.y > 402.0:
			return "heap %d is off the picture (%s)" % [i, p]
		if v.option_at(p / Vector2(768, 432)) != i:
			return "the mouse on heap %d picks %d" % [i, v.option_at(p / Vector2(768, 432))]
	return ""
