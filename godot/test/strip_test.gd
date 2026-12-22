# Headless test of the cable stripping bench (cellar_processing.gd strip functions, strip_minigame.gd, strip_station.gd):
# next cable = most copper, clean cut = copper_bright, nicked = copper_burnt, shallow = less copper, Esc consumes nothing,
# a better tool widens the band, and the baked cellar has a StripBench with an Interactable. The picture of the bench (#684)
# builds, its blade sits where the depth says, and each verdict looks different.
#   godot --headless --path godot -s res://test/strip_test.gd
# Prints "STRIP OK" (exit 0) or "STRIP FAIL: <reason>" (exit 1).
extends SceneTree

const Proc := preload("res://scripts/cellar_processing.gd")
const Minigame := preload("res://scripts/strip_minigame.gd")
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
	print("STRIP FAIL: ", why)
	quit(1)
	return true

var _orphans: Array = []

# Drags the knife along the whole cable holding `depth_of(t)`; returns the finished minigame.
func _cut(item: String, depth_of: Callable) -> Node:
	var g: Node = Minigame.new()
	_orphans.append(g)
	g.setup(_gs, item, 0.0)
	g.held = true
	var t := 0.0
	while not g.ended and t < 60.0:
		var frac: float = clampf((g.knife_x - Minigame.X0) / (Minigame.X1 - Minigame.X0), 0.0, 1.0)
		var d: float = depth_of.call(g, frac)
		g.set_pointer(Minigame.X1, Minigame.Y_MIN + d * (Minigame.Y_MAX - Minigame.Y_MIN))
		g.step(0.02)
		t += 0.02
	return g

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var bench := _place.get_node_or_null("StripBench")
	if bench == null:
		return _fail("StripBench missing in cellar.tscn")
	var has_it := false
	for c in bench.get_children():
		if c is Interactable:
			has_it = true
	if not has_it:
		return _fail("StripBench has no Interactable")
	# Next cable = most copper first (power_cable_copper over extension_cord).
	_gs.add_item("extension_cord", 1)
	_gs.add_item("power_cable_copper", 1)
	if Proc.next_cable_to_strip(_gs) != "power_cable_copper":
		return _fail("next cable is not the copper-richest: " + Proc.next_cable_to_strip(_gs))
	# Clean cut: dead on the band centre all the way -> bright, full kilos.
	var g := _cut("extension_cord", func(gm, frac): return gm.centre(frac))
	var v: Dictionary = g.verdict
	if v["grade"] != "bright" or not is_equal_approx(float(v["yieldMult"]), 1.0) or float(v["quality"]) < 0.99:
		return _fail("clean cut verdict wrong: " + str(v))
	var cu := float(_items()["extension_cord"]["contains"]["copper"])
	var got := Proc.strip_with_result(_gs, "extension_cord", v)
	if absf(float(got.get("copper_bright", 0.0)) - cu) > 1e-6 or _gs.state["metals"].has("copper_burnt"):
		return _fail("clean strip gave " + str(got))
	# Too deep everywhere -> nicked -> copper_burnt.
	g = _cut("extension_cord", func(_gm, _f): return 1.0)
	if g.verdict["grade"] != "nicked":
		return _fail("deep cut not nicked: " + str(g.verdict))
	_gs.add_item("extension_cord", 1)
	var burnt := Proc.strip_with_result(_gs, "extension_cord", g.verdict)
	if not burnt.has("copper_burnt") or burnt.has("copper_bright"):
		return _fail("nicked strip gave " + str(burnt))
	# Too shallow everywhere -> less copper (1 - shallowLoss = 0.2).
	g = _cut("extension_cord", func(_gm, _f): return 0.0)
	if absf(float(g.verdict["yieldMult"]) - 0.2) > 1e-6 or g.verdict["grade"] != "bright":
		return _fail("shallow verdict wrong: " + str(g.verdict))
	_gs.add_item("extension_cord", 1)
	var shallow := Proc.strip_with_result(_gs, "extension_cord", g.verdict)
	if absf(float(shallow["copper_bright"]) - cu * 0.2) > 1e-6:
		return _fail("shallow strip gave " + str(shallow))
	# Esc: cancelled, nothing consumed.
	var before: int = Proc.count_cables(_gs)
	var metals_before: Dictionary = (_gs.state["metals"] as Dictionary).duplicate()
	var cancelled := []
	var gc: Node = Minigame.new()
	_orphans.append(gc)
	gc.setup(_gs, "extension_cord", 0.0)
	gc.finished.connect(func(r): cancelled.append(r))
	gc.cancel()
	if cancelled.size() != 1 or not (cancelled[0] as Dictionary).is_empty() or Proc.count_cables(_gs) != before or _gs.state["metals"] != metals_before:
		return _fail("Esc consumed something or did not report cancel")
	# A better tool widens the band and speeds the knife up.
	var base := Proc.strip_config(_gs, "extension_cord")
	_gs.state["upgrades"]["strippingBench"] = 2
	var better := Proc.strip_config(_gs, "extension_cord")
	if float(better["sweetWidth"]) <= float(base["sweetWidth"]) or float(better["seconds"]) >= float(base["seconds"]) or float(better["sweetWidth"]) > 0.6:
		return _fail("upgrade did not widen the band: %s vs %s" % [base, better])
	_gs.state["upgrades"]["strippingBench"] = 1
	# Station: no cables -> nothing starts; with a cable the minigame opens (and unpauses on Esc).
	_gs.reset_state()
	bench._on_used()
	if not bench.job.is_empty():
		return _fail("job started with no cables")
	_gs.add_item("telephone_cable", 1)
	bench._on_used()
	if bench.job.is_empty() or bench._game == null or not bench._game.is_open:
		return _fail("minigame did not open")
	var bad := _picture(bench._game)
	if bad != "":
		return _fail(bad)
	bench._game.cancel()
	if not bench.job.is_empty() or paused or Proc.count_cables(_gs) != 1:
		return _fail("cancel left the job open or consumed the cable")
	# Minigames made outside the tree are freed by hand, or Godot reports them as leaked at exit (CI greps ERROR:).
	for o in _orphans:
		o.free()
	print("STRIP OK")
	quit(0)
	return true

# The bench picture: the blade follows set_pointer, the marking stripe is the good band, three endings, baked pictures up to date.
func _picture(open_game: Node) -> String:
	if open_game._view == null or open_game._view.bench.knife == null:
		return "the bench picture was not built"
	var v: Control = open_game._view
	v._intro = 1.0
	v.vp.size = Vector2i(768, 432)  # --headless has a tiny window
	v.camera.fov = float(v._cfg["camera"]["fov"])
	v._place_camera()
	var share := float(v._cfg["mouse"]["depthShare"])
	for want: Vector2 in [Vector2(0.0, 0.2), Vector2(0.5, 0.5), Vector2(1.0, 0.8)]:  # window -> board: there and back
		var ab: Array[Vector2] = v._track()
		var p: Vector2 = ab[0].lerp(ab[1], want.x) + Vector2(0.0, (want.y - 0.5) * share * 432.0)
		var b: Vector2 = v.to_board(p / Vector2(768.0, 432.0))
		var d: float = (b.y - Minigame.Y_MIN) / (Minigame.Y_MAX - Minigame.Y_MIN)
		if absf((b.x - Minigame.X0) / (Minigame.X1 - Minigame.X0) - want.x) > 0.02 or absf(d - want.y) > 0.02:
			return "the mouse at %s lands on %s" % [want, b]
	var ends := {}
	for off: float in [0.0, -1.0, 1.0]:
		var g := _cut("extension_cord", func(gm, frac): return clampf(gm.centre(frac) + off, 0.0, 1.0))
		var pic: Control = Minigame.View.new()
		_orphans.append(pic)
		g.ended = false
		g.held = true
		g.knife_x = lerpf(Minigame.X0, Minigame.X1, 0.5)
		pic.setup(g, "extension_cord", false)
		var tall: Array[float] = []
		for d: float in [g.centre(0.5) - 0.3, g.centre(0.5), g.centre(0.5) + 0.3]:  # shallow, good, deep: the blade really goes down
			g.set_pointer(Minigame.X1, Minigame.Y_MIN + d * (Minigame.Y_MAX - Minigame.Y_MIN))
			for i in 60:
				pic.sync(0.05)
			tall.append(pic.bench.knife.position.y)
		var top: float = pic.cable.axis(0.5).y + pic.cable.radius
		var metal: float = pic.cable.axis(0.5).y + pic.cable.core_r
		if tall[0] < top - 0.002 or tall[1] > top - 0.002 or tall[1] < metal or tall[2] > metal - 0.002:
			return "blade heights %s do not match sheath %.4f .. copper %.4f" % [tall, top, metal]
		g.ended = true
		g.held = false
		g.knife_x = Minigame.X1
		pic.sync(0.05)
		ends[pic.outcome] = pic.cable.drawn.duplicate()
		print("  bench picture: %s, blade at %.1f / %.1f / %.1f mm, sheath top %.1f, copper top %.1f" % [pic.outcome, tall[0] * 1000.0, tall[1] * 1000.0, tall[2] * 1000.0, top * 1000.0, metal * 1000.0])
	if ends.size() != 3 or not ends.has_all(["clean", "stuck", "ruined"]) or int(ends["clean"]["good"]) < 28 or int(ends["stuck"]["shallow"]) < 28 or int(ends["ruined"]["deep"]) < 28:
		return "the three endings do not look different: %s" % [ends]
	var art := load("res://scripts/strip_bench_art.gd") as GDScript
	for n: String in ["blade", "tin", "stone", "sheath_extension_cord"]:
		var file := Image.load_from_file(ProjectSettings.globalize_path("res://materials/strip/%s.png" % n))
		file.convert(Image.FORMAT_RGBA8)
		if art.paint(n).get_data() != file.get_data():
			return "materials/strip/%s.png is not a fresh bake (tools/bake_strip_bench.gd)" % n
	return ""

func _items() -> Dictionary:
	return (load("res://scripts/game_data.gd") as GDScript).load_data("items")["ITEMS"]
