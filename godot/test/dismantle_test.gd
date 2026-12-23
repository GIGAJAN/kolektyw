# Headless test of the electronics bench (#1032): dismantle_minigame.gd rules, cellar_processing.gd dismantle functions,
# electronics_station.gd in the baked cellar. The worked yields are computed by hand from items.json (perfect run at par).
#   godot --headless --path godot -s res://test/dismantle_test.gd
# Prints "DISMANTLE OK" (exit 0) or "DISMANTLE FAIL: <reason>" (exit 1).
extends SceneTree

const Proc := preload("res://scripts/cellar_processing.gd")
const Minigame := preload("res://scripts/dismantle_minigame.gd")
const Sounds := preload("res://scripts/electronics_sounds.gd")

var _frames := 0
var _place: Node
var _gs: Node
var _orphans: Array = []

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
	print("DISMANTLE FAIL: ", why)
	quit(1)
	return true

# Plays one item through. poor: every screw in the wrong order where possible, first chip burnt, everything in the gold tin.
func _play(item: String, poor := false, at_seconds := -1.0) -> Node:
	var g: Node = Minigame.new()
	_orphans.append(g)
	g.setup(_gs, item, 7)
	var order: Array = g.screws.duplicate()
	order.sort_custom(func(a, b): return a["order"] > b["order"] if poor else a["order"] < b["order"])
	for s: Dictionary in order:
		g.press(s["pos"])
	for i in g.chips.size():
		if g.phase != "chips":
			break
		g.press((g.chips[i]["rect"] as Rect2).get_center())
		var target: float = 2.0 if poor and i == 0 else (g.zone[0] + g.zone[1]) / 2.0
		var guard := 0
		while g.heating >= 0 and g.heat < target and guard < 2000:
			g.step(0.01)
			guard += 1
		g.release(g.pointer)
	g.elapsed = float(g.cfg["par"]) if at_seconds < 0.0 else at_seconds
	for p: Dictionary in g.parts:
		if p["state"] != "tray" or g.phase != "sort":
			continue
		g.press(p["pos"])
		var held: Dictionary = g.parts[g.drag]
		var tin: int = 0 if poor else Minigame.BINS.find(held["type"])
		g.release(g.bin_rect(tin).get_center())
	while g.phase == "sort":  # parts that were under another one
		var left: Array = g.parts.filter(func(p): return p["state"] == "tray")
		g.press(left[0]["pos"])
		var tin: int = 0 if poor else Minigame.BINS.find(g.parts[g.drag]["type"])
		g.release(g.bin_rect(tin).get_center())
	return g

func _near(got: Dictionary, want: Dictionary) -> bool:
	if got.size() != want.size():
		return false
	for m in want:
		if absf(float(got.get(m, -1.0)) - float(want[m])) > 2e-6:
			return false
	return true

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var bench := _place.get_node_or_null("ElectronicsBench")
	if bench == null or bench.get_children().filter(func(c): return c is Interactable).is_empty():
		return _fail("no ElectronicsBench with an Interactable in cellar.tscn")
	for s: String in Sounds.SECONDS:
		if Sounds.stream(s) == null or Sounds.stream(s).data.is_empty():
			return _fail("no sound " + s)
	# What the bench takes.
	for id: String in ["old_tv", "old_radio", "circuit_board", "military_board", "old_fridge", "relay_silver"]:
		if not Proc.is_dismantlable(id):
			return _fail("refused " + id)
		var g := _play(id)
		if g.phase != "done" or float(g.verdict["quality"]) < (0.99 if id == "relay_silver" else 0.999):  # relay brass has no tin, as the old game
			return _fail("%s cannot be finished cleanly: %s %s" % [id, g.phase, g.verdict])
	for id: String in ["catalytic_converter", "extension_cord", "silver_spoons"]:
		if Proc.is_dismantlable(id):
			return _fail("accepted " + id)
	# The worked examples: perfect at par, level 1 (yield 0.85) and level 3 (1.0). Metals in kg.
	var examples := {
		"old_tv": {"silver": 0.004, "copper_burnt": 1.2, "steel": 4.0, "aluminium": 0.8},
		"old_radio": {"gold": 0.0001, "palladium": 0.0001, "silver": 0.006, "copper_burnt": 0.3, "steel": 0.6, "aluminium": 0.25},
		"military_board": {"gold": 0.0015, "palladium": 0.001, "silver": 0.02, "copper_burnt": 0.12, "steel": 0.1, "aluminium": 0.2},
	}
	for lvl: int in [1, 3]:
		_gs.state["upgrades"]["electronicsBench"] = lvl
		for id: String in examples:
			var want := {}
			for m: String in examples[id]:
				want[m] = float(examples[id][m]) * (0.85 if lvl == 1 else 1.0)
			var g := _play(id)
			if not _near(g.verdict["yields"], want):
				return _fail("%s level %d gave %s, want %s" % [id, lvl, g.verdict["yields"], want])
			print("  level %d %s: %s" % [lvl, id, Proc.yields_text(g.verdict["yields"])])
	# Level changes the green zone and the heating speed as upgrades.json says.
	var zones: Array = []
	var times: Array = []
	for lvl: int in [1, 2, 3]:
		_gs.state["upgrades"]["electronicsBench"] = lvl
		var g: Node = Minigame.new()
		_orphans.append(g)
		g.setup(_gs, "old_radio", 7)
		zones.append(g.zone[1] - g.zone[0])
		g.phase = "chips"
		g.press((g.chips[0]["rect"] as Rect2).get_center())
		g.step(0.1)
		times.append(g.heat)
	if absf(zones[0] - 0.22) > 1e-6 or absf(zones[1] - 0.275) > 1e-6 or absf(zones[2] - 0.33) > 1e-6:
		return _fail("green zone widths " + str(zones))
	if absf(times[1] / times[0] - 1.15) > 1e-6 or absf(times[2] / times[0] - 1.3) > 1e-6:
		return _fail("heating " + str(times))
	_gs.state["upgrades"]["electronicsBench"] = 1
	# Speed: at once = +10 %.
	var fast := _play("old_tv", false, 0.0)
	if absf(float(fast.verdict["yields"]["steel"]) - 4.0 * 1.1 * 0.85) > 2e-6:
		return _fail("speed bonus: " + str(fast.verdict))
	# A poor run: 6 screws backwards (the sixth-highest first) on the military board.
	var poor := _play("military_board", true, 110.0)
	var strips: int = poor.strips
	var frame := maxf(0.5, 1.0 - strips * 0.06)
	var mixed := 0.0
	var gold := 0.0
	for p: Dictionary in poor.parts:
		if p["state"] != "sorted" or p["type"] == "trash":
			continue
		if p["ok"]:
			gold += float(p["kg"])
		else:
			mixed += maxf(0.005, float(p["kg"]) * 0.3)
	var want_poor := {"copper_burnt": 0.12, "steel": 0.1 + mixed}
	if gold > 0.0:
		want_poor["gold"] = gold
	for m: String in want_poor:
		want_poor[m] = snappedf(want_poor[m] * frame * 0.9 * 0.85, 1e-6)
	if strips < 1 or poor.phase != "done" or float(poor.verdict["quality"]) > 0.6 or not _near(poor.verdict["yields"], want_poor):
		return _fail("poor run: strips %d %s want %s" % [strips, poor.verdict, want_poor])
	print("  poor military board: %d stripped, quality %d%%, %s" % [strips, int(roundf(float(poor.verdict["quality"]) * 100.0)), Proc.yields_text(poor.verdict["yields"])])
	# Station: nothing -> nothing opens; an item in the bag or wardrobe -> the view opens, the game is paused.
	_gs.reset_state()
	_gs.state["inventory"].clear()
	_gs.state["bag"].clear()
	bench._on_used()
	if not bench.job.is_empty() or paused:
		return _fail("job started with nothing to open")
	_gs.state["bag"].append("old_radio")
	_gs.add_item("circuit_board", 1)
	bench._on_used()
	if bench.job.is_empty() or bench._game == null or not bench._game.is_open or not paused:
		return _fail("the bench view did not open")
	var bad := _picture(bench._game)
	if bad != "":
		return _fail(bad)
	# Esc in the middle: nothing used up, the game runs again.
	bench._game.press(bench._game.option_pos(0))
	bench._game.step(1.0)
	bench._game.cancel()
	if not bench.job.is_empty() or paused or _gs.count_item("circuit_board") != 1 or _gs.state["bag"] != ["old_radio"] or not _gs.state["metals"].is_empty():
		return _fail("Esc consumed something or left the job open")
	# A finished piece leaves the bag and the metals reach the shared stock.
	bench._on_used()
	bench._on_result({"item": "old_radio", "yields": {"steel": 0.5}, "quality": 1.0, "seconds": 40.0})
	if not _gs.state["bag"].is_empty() or absf(float(_gs.state["metals"].get("steel", 0.0)) - 0.5) > 1e-9:
		return _fail("the radio did not leave the bag into the stock: %s %s" % [_gs.state["bag"], _gs.state["metals"]])
	if Proc.dismantle(_gs, "old_radio", {"steel": 1.0}):
		return _fail("an item that is gone still gave metal")
	var hosted: Node = (load("res://scripts/electronics_station.gd") as GDScript).new()
	hosted.with_model = true
	root.add_child(hosted)
	if hosted.get_node_or_null("BenchProp") == null:
		return _fail("a hosted bench brings no table")
	hosted.free()
	for o in _orphans:
		o.free()
	print("DISMANTLE OK")
	quit(0)
	return true

# The view builds for every phase and the mouse lands where the bench is drawn.
func _picture(g: Node) -> String:
	var v: Control = g._view
	if v == null:
		return "no bench picture"
	v.vp.size = Vector2i(768, 432)
	v.camera.fov = float(v._cfg["camera"]["fov"])
	v._intro = 1.0
	v.sync(0.0)
	for at: Vector2 in [Vector2(40, 64), Vector2(320, 190), Vector2(600, 320)]:
		var p: Vector2 = v.camera.unproject_position(v.on_bench(at, v.WORK_Y))
		if p.x < 0.0 or p.y < 0.0 or p.x > 768.0 or p.y > 432.0:
			return "%s is off the picture (%s)" % [at, p]
		if (v.to_board(p / Vector2(768, 432)) as Vector2).distance_to(at) > 1.0:
			return "the mouse at %s lands on %s" % [at, v.to_board(p / Vector2(768, 432))]
	var was: String = g.phase
	g.setup(_gs, "old_tv", 3)
	for phase: String in ["screws", "chips", "sort"]:
		g.phase = phase
		v.sync(0.05)
	g.phase = was
	v.sync(0.05)
	return ""
