# The watchman's hut on the allotments (#833): the player walks from the gate through its door and out again and its walls stop him; E at
# the telephone opens it and every number of data/phone.json answers with the same as in the cellar; E at the wall map opens it, never
# through the wall and never together with the telephone, a place picked there starts the trip (the cellar, a raid), and the
# cellar's map leads back; from a raid you come home to Places.home_id, which is the cellar until #836; E at the radio under the lean-to turns it on and off with the same news as in the cellar; the walk-up cameras
# stay inside the hut; the bulb burns from dusk to dawn; the picture keeps the rules (512 px, 24 colours).
#   godot --headless --path godot --fixed-fps 60 -s res://test/plots_guardhouse_test.gd        prints "PLOTS_GUARDHOUSE OK"
extends SceneTree

const Sheds := preload("res://scripts/plots/plots_sheds.gd")
const Shelter := preload("res://scripts/plots/plots_shelter.gd")
const Layers := preload("res://scripts/plots/plots_layers.gd")
const PlacesScript := preload("res://scripts/places.gd")
const TravelScript := preload("res://scripts/travel.gd")
const MAX_TRIANGLES := 7000

var _bad := 0
var _gs: Node
var _cfg: Dictionary
var _place: Node3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_GUARDHOUSE FAIL: " + what)

func _go(id: String) -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", id)
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame

func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % path))

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	root.get_node("Places").set("autostart", false)
	root.get_node("WorldClock").set_process(false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = _json("plots/guardhouse")
	await process_frame

	await _go("cellar")
	var calls := await _calls()
	var news := _news()

	_gs.state["minutes"] = 23.0 * 60.0
	await _go("plots")
	_look()
	_layers()
	_apart()
	_walls()
	_cameras()
	await _map_and_walls()
	# On foot, from where you arrive: to the telephone
	await _walk([_at(-0.59, 2.6), _at(-0.59, 0.6), _at(0.0, -0.3)], _v(_cfg["phone"]["at"]))
	await _press(KEY_E)
	var phone := _place.get_node("Phone")
	_check(phone.get("view").on() and paused, "E at the telephone does not open it")
	_check(not _place.get_node("MapBoard").get("_open"), "E at the telephone opens the map too")
	phone.get("view").hang_up(true)
	_check(not paused, "the game stands still after hanging up")
	var here := await _calls()
	print("PLOTS_GUARDHOUSE: calls, cellar %s, plots %s" % [calls, here])
	_check(here == calls and calls.size() == (_json("phone")["PHONE"]["calls"] as Array).size(), "a call differs: cellar %s, plots %s" % [calls, here])
	await _walk([_at(-0.59, 0.6), _at(-0.59, 2.6), Vector3(2.0, 0, 20.0)], Vector3(2.0, 1.6, 10.0), true)

	# The radio under the lean-to
	var sh := Shelter.place(_json("plots/shelter"))
	var r: Dictionary = _cfg["radio"]
	var set_at := sh * Vector3(r["at"][0], float(r["high"]) + 0.15, r["at"][1])
	await _walk([Vector3(2.0, 0, 16.0), sh * Vector3(-0.9, 0, 2.6), sh * Vector3(0.9, 0, 0.1)], set_at, true)
	await _press(KEY_E)
	var radio := _place.get_node("Radio")
	_check(radio.get("is_open") and radio.get("is_on"), "E at the radio does not turn it on")
	_check(radio.get("shown_text") == news and news != "", "other news than in the cellar: %s" % radio.get("shown_text"))
	var eye: Vector3 = radio.global_transform * (radio.get_node("RadioSet") as Node3D).transform * Vector3(0, 0.2, 0.74)
	_check(_free(eye), "something stands where you look at the radio from")
	await _press(KEY_E)
	_check(await _until(func() -> bool: return not radio.get("_view").is_open()) and not radio.get("is_on") and not paused, "E does not turn the radio off")
	await _bed_and_stash(sh)
	await _lamp()
	await _trip()
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_GUARDHOUSE %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _at(x: float, z: float, y := 0.0) -> Vector3:
	return Sheds.place(_cfg) * Vector3(x, y, z)

func _until(done: Callable, frames := 900) -> bool:
	for i in frames:
		if done.call():
			return true
		await process_frame
	return false

func _news() -> String:
	var radio := _place.get_node("Radio")
	radio.call("open", true)
	var said: String = radio.get("shown_text")
	radio.call("close", true)
	return said

# Every number of the card dialled with its own key, through the ringing: number -> what answered.
func _calls() -> Dictionary:
	var phone := _place.get_node("Phone")
	var view: Node = phone.get("view")
	var out := {}
	var list: Array = _json("phone")["PHONE"]["calls"]
	_gs.state["health"] = {"legs": 20, "arms": 10}
	_gs.state["money"] = 500
	for i in list.size():
		phone.call("open")
		await process_frame
		await _press((KEY_1 + i) as Key)
		var key := String(list[i]["key"])
		var before := _place.get_children()
		match key:
			"scrapyard", "pawnshop", "shop":
				var screen: Node = phone.get("lombard" if key == "pawnshop" else key)
				var came := await _until(func() -> bool: return screen.get("is_open"))
				out[key] = screen.get_script().resource_path if came and not view.is_open() else "nothing"
				if came:
					screen.call("close")
			"feldsher":
				if await _until(func() -> bool: return view.offer > 0):
					var price: int = view.offer
					view.agreed.emit()
					out[key] = "%d rub., %d left, %.0f HP missing" % [price, _gs.state["money"], _place.get_node("Player/Health").call("missing_hp")]
				view.hang_up(true)
			"upgrades":  # he waits on the line for a choice (#1036): you have to hang up yourself
				out[key] = await _hang_ups(phone, view)
			"garage":
				if await _until(func() -> bool: return not view.is_open()):
					for n: Node in _place.get_children():
						if not before.has(n) and n.has_method("close"):
							out[key] = n.get_script().resource_path
							n.call("close")
		await process_frame
		_check(not paused, "the game stands still after calling " + key)
	return out

# Every way of ending Kuźmicz's call gives the game back: Esc, a click on the telephone, Esc after buying, Esc when he has
# nothing left. Money and levels are put back, so the cellar and the plots answer alike.
func _hang_ups(phone: Node, view: Node) -> String:
	var was: Dictionary = (_gs.state["upgrades"] as Dictionary).duplicate()
	var money: int = _gs.state["money"]
	var done := []
	var size := root.size
	root.size = Vector2i(1280, 720)  # the headless window is too small to click in
	for way: String in ["esc", "click", "bought", "nothing"]:
		if not view.is_open():
			phone.call("open")
			await process_frame
			await _press((KEY_1 + _number("upgrades")) as Key)
		_check(await _until(func() -> bool: return view.talk != null) and paused, way + ": he does not pick up")
		if way == "bought":
			_gs.state["money"] = 600
			await _press(KEY_E)
			_check(_gs.state["upgrades"]["stove"] == 2 and view.talk != null, "buying did not keep him on the line")
		elif way == "nothing":
			for id: String in was:
				_gs.state["upgrades"][id] = maxi(2, int(was[id]))
			await _press(KEY_E)  # nothing to take
			_check(view.talk.words()[1] == "", "he still offers something")
		if way == "click":
			_check(await _until(func() -> bool: return view.screen.k >= 1.0 and not view.screen.is_moving()), "never arrived at the telephone")
			await process_frame
			_click(view.screen.on_picture("hang"))
		else:
			await _press(KEY_ESCAPE)
		var back := await _until(func() -> bool: return not view.is_open())
		_check(back and not paused and view.talk == null and (_place.get_node("Player/Head/Camera3D") as Camera3D).current, "the game stands still after hanging up on Kuźmicz (%s)" % way)
		_gs.state["upgrades"] = was.duplicate()
		done.append(way)
	root.size = size
	_gs.state["money"] = money
	return ", ".join(PackedStringArray(done))

func _number(key: String) -> int:
	var list: Array = _json("phone")["PHONE"]["calls"]
	return list.map(func(c: Dictionary) -> String: return c["key"]).find(key)

func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		root.push_input(click, true)

func _look() -> void:
	var hut := _place.get_node("Guardhouse")
	_check(hut.find_children("*", "StaticBody3D", false, false).size() == (_cfg["bodies"] as Array).size(), "the hut has no colliders")
	var tris := 0
	for mi: MeshInstance3D in hut.get_node("Look").get_children():
		tris += mi.mesh.get_faces().size() / 3
	var img := (load("res://materials/plots/site_guardhouse.png") as Texture2D).get_image()
	var colours := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				colours[c.to_rgba32()] = true
	print("PLOTS_GUARDHOUSE: %d triangles, picture %s, %d colours" % [tris, img.get_size(), colours.size()])
	_check(tris > 0 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	_check(maxi(img.get_width(), img.get_height()) <= 512 and img.has_mipmaps() and colours.size() <= 24, "picture %s, %d colours" % [img.get_size(), colours.size()])

# #1008: no building may sit on the hands' layer (or the station photo's), each lamp is shadowed by its own building only,
# the eyes see all four building layers and the hands camera none.
func _layers() -> void:
	var player := _place.get_node("Player")
	var wrong: Array[String] = []
	for n in _place.find_children("*", "VisualInstance3D", true, false):
		if not (n is Light3D or player.is_ancestor_of(n)) and (n as VisualInstance3D).layers & ((1 << 18) | (1 << 19)) != 0:
			wrong.append(String(_place.get_path_to(n)))
	_check(wrong.is_empty(), "on the hands' or the station photo's layer: %s" % [wrong])
	var lamps := {"Shelter": [Layers.LEAN_TO, "lamp"], "Sheds": [Layers.BENCH_SHED, "lamp"], "Guardhouse": [Layers.GUARDHOUSE, "lamp"], "ElevatorSite": [Layers.ELEVATOR, "_work"]}
	_gate_lamp()
	var all := 0
	for title: String in lamps:
		var lamp := _place.get_node(title).get(lamps[title][1]) as Light3D
		_check(lamp.shadow_caster_mask == lamps[title][0], "%s lamp's shadow mask is %d, not its own %d" % [title, lamp.shadow_caster_mask, lamps[title][0]])
		all |= int(lamps[title][0])
	var eyes := player.get("_camera") as Camera3D
	var hands := player.get("_hands_cam") as Camera3D
	_check(eyes.cull_mask & all == all, "the eyes do not see every building layer")
	_check(hands != null and hands.cull_mask & all == 0, "the hands camera sees a building layer")

# #1010: the lamp by the gate draws the shadows of what stands in its light (site.json lamp.shadowOf), not of the garden.
func _gate_lamp() -> void:
	var lamp := _place.get_node("LampPost/Light") as SpotLight3D
	_check(lamp.shadow_enabled and lamp.shadow_caster_mask == Layers.GATE_LAMP, "the gate lamp's shadow mask is %d" % lamp.shadow_caster_mask)
	var throws := func(n: Node) -> bool: return n is GeometryInstance3D and (n as GeometryInstance3D).layers & Layers.GATE_LAMP != 0
	for path: String in ["LampPost/Post", "Look/SiteGate11", "Look/SiteGateCut11"]:
		_check(throws.call(_place.get_node(path)), "%s throws no shadow from the gate lamp" % path)
	for path: String in ["VehicleLook", "Guardhouse/Look", "Sheds/Stove/Look"]:
		_check(_place.get_node(path).find_children("*", "GeometryInstance3D", true, false).all(throws), "%s throws no shadow from the gate lamp" % path)
	var casters := _place.find_children("*", "GeometryInstance3D", true, false).filter(func(n: GeometryInstance3D) -> bool: return throws.call(n) and n.cast_shadow != 0)
	print("PLOTS_GUARDHOUSE: %d meshes throw the gate lamp's shadow" % casters.size())
	_check(casters.size() <= 30, "%d meshes throw the gate lamp's shadow, 30 is plenty" % casters.size())
	for path: String in ["Shelter", "ElevatorSite", "Sheds/Bench"]:
		_check(not _place.get_node(path).find_children("*", "GeometryInstance3D", true, false).any(throws), "%s is out of the gate lamp's light, yet it throws its shadow" % path)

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
	var hut := _corners(Sheds.place(_cfg), _cfg["size"][0], _cfg["size"][1])
	var st: Dictionary = _json("plots/sheds")["stove"]
	var sh := _json("plots/shelter")
	var stove := _gap(hut, _corners(Sheds.place(st), st["size"][0], st["size"][1]))
	var home := _gap(hut, _corners(Shelter.place(sh), sh["size"][0], sh["size"][1]))
	var half: Array = _json("plots/site")["fence"]["half"]
	var wire := INF
	for c in hut:
		wire = minf(wire, minf(float(half[0]) - absf(c.x), float(half[1]) - absf(c.y)))
	print("PLOTS_GUARDHOUSE: metres to the stove shed %.1f, to the lean-to %.1f, to the fence %.1f" % [stove, home, wire])
	_check(stove >= 4.0 and home >= 1.5 and wire >= 0.7, "the hut stands too close to something")

# A box 0.9 m wide and 1.95 m high goes in through the door; every wall holds from both sides, also in a jump.
func _walls() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var t := Sheds.place(_cfg)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.92, 1.4)
	q.shape = box
	q.transform = t * Transform3D(Basis.IDENTITY, Vector3(-0.59, 0.99, 1.5))
	q.exclude = [p.get_rid()]
	var hits := p.get_world_3d().direct_space_state.intersect_shape(q, 4)
	_check(hits.is_empty(), "the door is not free: %s" % [hits.map(func(h: Dictionary) -> String: return (h["collider"] as Node).name)])
	for y: float in [0.05, 0.7]:
		for w: Array in [[Vector3(-0.4, y, 0.2), Vector3(-3, 0, 0)], [Vector3(0.3, y, 0.5), Vector3(3, 0, 0)], [Vector3(-0.4, y, 0.2), Vector3(0, 0, -3)], [Vector3(0.5, y, 0.4), Vector3(0, 0, 3)],
				[Vector3(-3.0, y, 0.2), Vector3(3, 0, 0)], [Vector3(3.0, y, -0.4), Vector3(-3, 0, 0)], [Vector3(0.0, y, -3.0), Vector3(0, 0, 3)], [Vector3(0.5, y, 3.0), Vector3(0, 0, -3)]]:
			_check(p.test_move(t * Transform3D(Basis.IDENTITY, w[0]), t.basis * (w[1] as Vector3)), "a way through the wall from %s" % [w[0]])

# Where the pictures of the telephone and the map are taken from: in the room, nothing in the way.
func _cameras() -> void:
	var hut := _place.get_node("Guardhouse")
	var inner := AABB(Vector3(-1.14, 0.02, -1.34), Vector3(2.28, 2.1, 2.68))
	var model := _place.get_node("Phone/PhoneModel") as Node3D
	var board := _place.get_node("MapBoard") as Node3D
	for c: Array in [["telephone", model.global_transform * _v(_json("phone")["PHONE"]["pose"]["pos"])], ["map", board.global_transform * _v(_json("wall_map")["WALL_MAP"]["pose"]["pos"])]]:
		var p: Vector3 = hut.to_local(c[1])
		var room := minf(minf(p.x - inner.position.x, inner.end.x - p.x), minf(minf(p.z - inner.position.z, inner.end.z - p.z), inner.end.y - p.y))
		print("PLOTS_GUARDHOUSE: the camera of the %s stands at %s, %.2f m from the nearest wall or ceiling" % [c[0], p.snappedf(0.01), room])
		_check(inner.has_point(p) and room > 0.1 and _free(c[1]), "the camera of the %s is in a wall" % c[0])

func _free(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.06
	q.shape = ball
	q.transform.origin = at
	q.exclude = [(_place.get_node("Player") as CharacterBody3D).get_rid()]
	return _place.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _stand(at: Vector3, look_at: Vector3) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	_turn_to(look_at)

# From outside E never opens the map through a wall. Inside, whoever looks at the telephone does not open the map with the same key.
func _map_and_walls() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	p.set_physics_process(false)
	var board := _place.get_node("MapBoard") as Node3D
	var map_at := board.global_position
	var phone_at := Sheds.place(_cfg) * (_v(_cfg["phone"]["at"]) + Vector3(0, 0.1, 0))
	for at: Vector3 in [_at(0.1, -2.1), _at(-0.8, -2.0), _at(1.9, -1.2), _at(-1.8, -1.0)]:
		_stand(at, map_at)
		await _settle()
		_check(not board.call("can_use"), "the map opens through the wall from %s" % at)
	var worst := 180.0
	for x: float in [-0.75, -0.45, -0.15, 0.15]:
		for z: float in [-0.6, -0.3, 0.0, 0.3, 0.6, 0.9]:
			_stand(_at(x, z), phone_at)
			await _settle()
			var eye := root.get_camera_3d().global_position
			if eye.distance_to(map_at) < float(_cfg["map"]["reach"]):
				worst = minf(worst, rad_to_deg((phone_at - eye).angle_to(map_at - eye)))
			_check(not board.call("can_use"), "looking at the telephone from (%.2f, %.2f) also offers the map" % [x, z])
	print("PLOTS_GUARDHOUSE: telephone and map are at least %.0f degrees apart where both are in reach (the map opens within 35)" % worst)
	_stand(_at(0.0, 0.0), map_at)
	await _settle()
	_check(board.call("can_use"), "the map cannot be used from inside")
	var spawn := _place.get_node("Spawn") as Marker3D
	_stand(spawn.global_position, map_at)
	p.set_physics_process(true)
	await _settle()

func _settle() -> void:
	for i in 3:
		await physics_frame
		await process_frame

func _turn_to(target: Vector3) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var head := p.get_node("Head") as Node3D
	var to := target - head.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

# On foot from goal to goal, then a look at `at` (in the hut's frame, or the site's).
func _walk(goals: Array, at: Vector3, site_axes := false) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	Input.action_press("move_forward")
	for goal: Vector3 in goals:
		var left := 1500
		while left > 0 and Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() > 0.25:
			_turn_to(Vector3(goal.x, p.global_position.y + 1.6, goal.z))
			await physics_frame
			left -= 1
		_check(left > 0, "stuck at %s on the way to %s" % [p.global_position, goal])
	Input.action_release("move_forward")
	for i in 30:
		_turn_to(at if site_axes else Sheds.place(_cfg) * at)
		await physics_frame

func _press(key: Key) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = on
		Input.parse_input_event(e)
		await physics_frame
		await process_frame

# The radio's crate leaves the bed and the wardrobe free: from where he stands before each, the player still aims at it.
func _bed_and_stash(sh: Transform3D) -> void:
	var c := _json("plots/shelter")
	var p := _place.get_node("Player") as CharacterBody3D
	for one: Array in [["Bed", Vector3(-1.0, 0, 0.2), _v(c["bed"]["at"]) + Vector3(0, 0.45, 0)], ["Stash", Vector3(0.9, 0, 0.64), _v(c["stash"]["at"])]]:
		_check(not p.test_move(sh * Transform3D(Basis.IDENTITY, one[1] + Vector3(0, 0.05, 0)), Vector3.ZERO), "no room to stand before the " + one[0])
		_stand(sh * (one[1] + Vector3(0, 0.02, 0)), sh * (one[2] as Vector3))
		for i in 20:
			await physics_frame
		var aimed: Node = p.get("interactor").aimed
		_check(aimed != null and _place.get_node(one[0]).is_ancestor_of(aimed), "%s cannot be used any more, aimed at %s" % [one[0], aimed])

func _lamp() -> void:
	var lamps := _place.get_node("Guardhouse").find_children("*", "Light3D", true, false)
	_check(lamps.size() == 1, "%d lamps in the hut, not one" % lamps.size())
	for h: Array in [[13.0, false], [18.0, true], [23.0, true], [8.0, false]]:
		_gs.state["minutes"] = h[0] * 60.0
		for i in 40:
			await process_frame
		_check((lamps[0] as Light3D).visible == h[1], "the bulb at %s: lit = %s" % [h[0], not h[1]])

func _wait_scene(title: String) -> bool:
	var places := root.get_node("Places")
	return await _until(func() -> bool: return current_scene != null and current_scene.scene_file_path.get_file().get_basename() == title and not places.get("fading"), 3000)

# E at the map, the cellar picked there, Enter: you are in the cellar; its map leads back; then a raid from the hut's map, and home.
func _trip() -> void:
	_gs.state["minutes"] = 13.0 * 60.0
	await _walk([Shelter.place(_json("plots/shelter")) * Vector3(-0.9, 0, 2.6), Vector3(2.4, 0, 16.5), _at(-0.59, 2.6), _at(-0.45, 0.2)], _v(_cfg["map"]["at"]))
	await _press(KEY_E)
	var board := _place.get_node("MapBoard")
	_check(board.get("_open") and not _place.get_node("Phone").get("view").is_open(), "E at the map does not open it (alone)")
	_check(await _until(func() -> bool: return board.get("_view").screen.k >= 1.0), "never arrived at the map")
	var states := {}
	for p: Dictionary in board.get("_places"):
		states[p["id"]] = board.call("state_of", p)
	print("PLOTS_GUARDHOUSE: on the map ", states)
	_check(states["plots"] == "here" and states["cellar"] == "open" and states["depot"] == "open", "the map does not know where it hangs: %s" % states)
	board.call("_select", "cellar")
	await process_frame
	var before: float = _gs.state["minutes"]
	var minutes := TravelScript.minutes_for(board.call("_place", "cellar"))
	await _press(KEY_ENTER)
	_place = null
	if not await _wait_scene("cellar"):
		_check(false, "Enter at the map does not start the trip")
		return
	_check(absf(float(_gs.state["minutes"]) - before - minutes) < 2.0,  # the clock runs meanwhile
			 "the trip took %.1f min, not %d" % [float(_gs.state["minutes"]) - before, minutes])
	# back over the cellar's map
	board = current_scene.get_node("MapBoard")
	board.set("_selected", "plots")
	board.call("_on_go")
	_check(await _wait_scene("plots") and current_scene.has_node("Guardhouse"), "the cellar's map does not lead back to the plots")
	_place = current_scene as Node3D
	_gs.state["minutes"] = 23.0 * 60.0
	board = _place.get_node("MapBoard")
	board.set("_selected", "kolkhoz")
	board.call("_on_go")
	if not await _wait_scene("pgr"):
		_check(false, "the hut's map does not lead to a raid")
		return
	root.get_node("Places").call("go_home")
	_check(await _wait_scene(PlacesScript.home_id), "from the raid you do not come home")
	print("PLOTS_GUARDHOUSE: home from a raid is ", root.get_node("Places").get("current"))
	_place = current_scene as Node3D
