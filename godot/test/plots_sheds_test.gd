# The two working sheds on the allotments (#832): they stand apart from each other, the lean-to and the elevator; the player walks from
# the path through each door to the station and back, and the walls stop him; E opens the same station as in the cellar; the same cables
# give the same copper as there, in the same stash; the lamp burns from dusk to dawn, the pipe smokes while the stove works; the
# pictures keep the rules (512 px, 24 colours).
#   godot --headless --path godot --fixed-fps 60 -s res://test/plots_sheds_test.gd        prints "PLOTS_SHEDS OK"
extends SceneTree

const Sheds := preload("res://scripts/plots/plots_sheds.gd")
const Shelter := preload("res://scripts/plots/plots_shelter.gd")
const Minigame := preload("res://scripts/strip_minigame.gd")
const MAX_TRIANGLES := 7000
const CABLES := {"extension_cord": 2, "telephone_cable": 1}  # as in stove_test.gd

var _bad := 0
var _gs: Node
var _cfg: Dictionary
var _place: Node3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_SHEDS FAIL: " + what)

func _go(id: String) -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", id)
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	root.get_node("Places").set("autostart", false)
	root.get_node("WorldClock").set_process(false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/sheds.json"))
	await process_frame

	await _go("cellar")
	_fill()
	_place.get_node("Stove").call("_on_used")
	var burnt := await _burn()
	_fill()
	_place.get_node("StripBench").call("_on_used")
	var stripped := await _strip()

	_gs.state["minutes"] = 23.0 * 60.0
	await _go("plots")
	_look()
	_apart()
	_walls()
	_fill()
	await _walk("stove", [Vector3(3.8, 0, 18.4), Vector3(1.2, 0, 18.2), _at("stove", -0.59, 2.4), _at("stove", -0.59, 0.42)], _at("stove", -0.62, -0.62, 0.6))
	_check(_place.get_node("Stove").get("burning"), "E does not light the stove")
	var here := await _burn(true)
	print("PLOTS_SHEDS: burning, cellar %s, plots %s" % [burnt, here])
	_check(here == burnt and float(burnt["copper_burnt"]) > 0.0, "a burn differs: cellar %s, plots %s" % [burnt, here])
	await _walk("", [_at("stove", -0.59, 2.4), Vector3(1.5, 0, 16.9)], Vector3(1.5, 1.6, 10.0))

	_fill()
	(_place.get_node("Player") as Node3D).position = Vector3(16.5, 0.05, 6.6)
	await _walk("bench", [Vector3(20.4, 0, 7.8), _at("bench", -0.35, 2.2), _at("bench", -0.35, 0.0)], _at("bench", -0.35, -0.8, 0.9))
	var bench := _place.get_node("StripBench")
	_check(not (bench.get("job") as Dictionary).is_empty() and bench.get("_game") != null, "E does not open the bench")
	here = await _strip()
	print("PLOTS_SHEDS: stripping, cellar %s, plots %s" % [stripped, here])
	_check(here == stripped and float(stripped["copper_bright"]) > 0.0, "stripping differs: cellar %s, plots %s" % [stripped, here])
	_check(not paused, "the game stands still after the bench")
	await _walk("", [_at("bench", -0.35, 2.2), Vector3(20.4, 0, 7.8)], Vector3(10.0, 1.6, 7.0))
	await _lamp()

	# The copper is in the save, so the cellar has it too.
	var kg: Dictionary = (_gs.state["metals"] as Dictionary).duplicate()
	await _go("cellar")
	_gs.state = {}
	_gs.load_game()
	_check(absf(float(_gs.state["metals"].get("copper_bright", 0.0)) - float(kg["copper_bright"])) < 1e-6, "the cellar does not have the copper from the plots: %s" % [_gs.state["metals"]])
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_SHEDS %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

# The same few cables in the stash and no metal yet.
func _fill() -> void:
	_gs.state["inventory"] = []
	_gs.state["metals"] = {}
	_gs.state["heat"] = 0.0
	for id: String in CABLES:
		_gs.add_item(id, CABLES[id])

func _got() -> Dictionary:
	var out := {"heat": roundf(_gs.state["heat"])}
	for m: String in _gs.state["metals"]:
		out[m] = snappedf(_gs.state["metals"][m], 0.0001)
	return out

func _burn(look := false) -> Dictionary:
	var stove := _place.get_node("Stove")
	var smoked := false
	var bright := 0.0
	var left := 1200
	while stove.get("burning") and left > 0:
		await process_frame
		left -= 1
		bright = maxf(bright, (stove.get("fire").light as Light3D).light_energy)
		smoked = smoked or look and (_place.get_node("Sheds").get("smoke") as CPUParticles3D).emitting
	_check(left > 0, "the stove never finishes")
	if look:
		_check(smoked, "no smoke from the pipe while the stove burns")
		_check(bright > 1.0, "no fire light in the shed: %.2f" % bright)
	return _got()

# Every cable cut dead on the good band, as strip_test.gd does it.
func _strip() -> Dictionary:
	var bench := _place.get_node("StripBench")
	var left := 20000
	while not (bench.get("job") as Dictionary).is_empty() and left > 0:
		var g: Node = bench.get("_game")
		if g != null and is_instance_valid(g) and g.get("is_open"):
			if not g.get("ended"):
				var f := clampf((float(g.get("knife_x")) - Minigame.X0) / (Minigame.X1 - Minigame.X0), 0.0, 1.0)
				g.set("held", true)
				g.call("set_pointer", Minigame.X1, Minigame.Y_MIN + float(g.call("centre", f)) * (Minigame.Y_MAX - Minigame.Y_MIN))
		await process_frame
		left -= 1
	_check(left > 0, "the stripping never finishes")
	return _got()

func _at(shed: String, x: float, z: float, y := 0.0) -> Vector3:
	return Sheds.place(_cfg[shed]) * Vector3(x, y, z)

func _look() -> void:
	for shed: String in ["stove", "bench"]:
		var node := _place.get_node("Sheds/" + shed.capitalize())
		_check(node.find_children("*", "StaticBody3D", false, false).size() == (_cfg[shed]["bodies"] as Array).size(), "%s has no colliders" % shed)
		var tris := 0
		for mi: MeshInstance3D in node.get_node("Look").get_children():
			tris += mi.mesh.get_faces().size() / 3
		_check(tris > 0 and tris < MAX_TRIANGLES, "%s: %d triangles" % [shed, tris])
		var img := (load("res://materials/plots/site_shed_%s.png" % shed) as Texture2D).get_image()
		var colours := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					colours[c.to_rgba32()] = true
		print("PLOTS_SHEDS: %s, %d triangles, picture %s, %d colours" % [shed, tris, img.get_size(), colours.size()])
		_check(maxi(img.get_width(), img.get_height()) <= 512 and img.has_mipmaps() and colours.size() <= 24, "%s: %s, %d colours" % [shed, img.get_size(), colours.size()])

# Corners of a w x d box round a frame's middle, seen from above.
func _corners(t: Transform3D, w: float, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := t * Vector3(c.x * w * 0.5, 0, c.y * d * 0.5)
		out.append(Vector2(p.x, p.z))
	return out

func _gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var least := INF
	for i in 4:
		for k in 4:
			var q := Geometry2D.get_closest_points_between_segments(a[i], a[(i + 1) % 4], b[k], b[(k + 1) % 4])
			least = minf(least, q[0].distance_to(q[1]))
	return least

func _apart() -> void:
	var s := _corners(Sheds.place(_cfg["stove"]), _cfg["stove"]["size"][0], _cfg["stove"]["size"][1])
	var b := _corners(Sheds.place(_cfg["bench"]), _cfg["bench"]["size"][0], _cfg["bench"]["size"][1])
	var sh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/shelter.json"))
	var home := _corners(Shelter.place(sh), sh["size"][0], sh["size"][1])
	var r: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))["flat"]["rect"]
	var tower := PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])])
	print("PLOTS_SHEDS: metres between them %.1f; to the lean-to %.1f and %.1f; to the elevator's plot %.1f and %.1f" % [_gap(s, b), _gap(s, home), _gap(b, home), _gap(s, tower), _gap(b, tower)])
	_check(_gap(s, b) >= 6.0, "the sheds stand too close to each other")
	for one: PackedVector2Array in [s, b]:
		_check(_gap(one, home) >= 5.0 and _gap(one, tower) >= 5.0, "a shed stands too close to the lean-to or the elevator")

# A box 0.9 m wide and 1.95 m high goes in through each door; every wall holds from both sides, also in a jump.
func _walls() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var space := p.get_world_3d().direct_space_state
	for d: Array in [["stove", -0.59, 1.5], ["bench", -0.46, 1.2]]:
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 1.90, 1.4)
		q.shape = box
		q.transform = Sheds.place(_cfg[d[0]]) * Transform3D(Basis.IDENTITY, Vector3(d[1], 1.0, d[2]))
		q.exclude = [p.get_rid()]
		var hits := space.intersect_shape(q, 4)
		_check(hits.is_empty(), "the door of %s is not free: %s" % [d[0], hits.map(func(h: Dictionary) -> String: return (h["collider"] as Node).name)])
	for y: float in [0.05, 0.7]:
		for w: Array in [["stove", Vector3(-0.6, y, 0.6), Vector3(-3, 0, 0)], ["stove", Vector3(0.3, y, -0.1), Vector3(3, 0, 0)], ["stove", Vector3(0.4, y, 0.2), Vector3(0, 0, -3)], ["stove", Vector3(0.45, y, 0.6), Vector3(0, 0, 3)],
				["stove", Vector3(-2.6, y, 0.2), Vector3(3, 0, 0)], ["stove", Vector3(0.0, y, -3.0), Vector3(0, 0, 3)], ["stove", Vector3(2.6, y, 0.9), Vector3(-3, 0, 0)],
				["bench", Vector3(-0.9, y, 0.2), Vector3(-3, 0, 0)], ["bench", Vector3(0.9, y, 0.4), Vector3(3, 0, 0)], ["bench", Vector3(1.1, y, 0.4), Vector3(0, 0, 3)], ["bench", Vector3(0.0, y, 0.2), Vector3(0, 0, -3)],
				["bench", Vector3(-3.0, y, 0.2), Vector3(3, 0, 0)], ["bench", Vector3(3.0, y, 0.2), Vector3(-3, 0, 0)], ["bench", Vector3(0.0, y, -2.8), Vector3(0, 0, 3)]]:
			var t := Sheds.place(_cfg[w[0]])
			_check(p.test_move(t * Transform3D(Basis.IDENTITY, w[1]), t.basis * (w[2] as Vector3)), "%s: a way through the wall from %s" % [w[0], w[1]])

func _turn_to(target: Vector3) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var head := p.get_node("Head") as Node3D
	var to := target - head.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

# On foot from goal to goal, then a look at `at`; with a shed's name also E.
func _walk(shed: String, goals: Array, at: Vector3) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	Input.action_press("move_forward")
	for goal: Vector3 in goals:
		var left := 1500
		while left > 0 and Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() > 0.25:
			_turn_to(Vector3(goal.x, p.global_position.y + 1.6, goal.z))
			await physics_frame
			left -= 1
		_check(left > 0, "%s: stuck at %s on the way to %s" % [shed, p.global_position, goal])
	Input.action_release("move_forward")
	for i in 30:
		_turn_to(at)
		await physics_frame
	if shed == "":
		return
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = on
		Input.parse_input_event(e)
		await physics_frame
		await physics_frame

func _lamp() -> void:
	var lamps := _place.get_node("Sheds").find_children("*", "Light3D", true, false)
	_check(lamps.size() == 1, "%d lamps in the sheds, not one" % lamps.size())
	for part: String in ["AnvilProp", "Lantern"]:  # the one must not swallow the other when meshes are merged (#1050)
		var look := _place.get_node("ScrapStation/" + part).find_children("*", "MeshInstance3D", true, false)
		_check(look.size() == 1 and (look[0] as MeshInstance3D).get_aabb().size.y > 0.25, "ScrapStation/%s: nothing to be seen" % part)
	for h: Array in [[13.0, false], [18.0, true], [23.0, true], [8.0, false]]:
		_gs.state["minutes"] = h[0] * 60.0
		for i in 40:
			await process_frame
		_check((lamps[0] as Light3D).visible == h[1], "the lamp over the bench at %s: lit = %s" % [h[0], not h[1]])
		_check((_place.get_node("ScrapStation/WorkLamp") as Light3D).visible == h[1], "the lantern over the anvil at %s: lit = %s" % [h[0], not h[1]])  # #1049
