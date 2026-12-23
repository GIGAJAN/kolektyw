# The shed you put up yourself on the allotments (#834): at the ruin E with too little builds nothing, takes nothing and says what
# is missing; with enough it takes the price once, the ruin and its board go, the shed stands with its walls; the real player walks
# in and up to the table; a saved game keeps it and does not charge again; a friend in the room sees it go up and pays nothing; an
# old save without "sheds" loads; what stood there before is untouched; the pictures keep the rules (512 px, 24 colours).
# There is no electronics bench before that; after it E opens it and a perfect run on a radio gives what dismantle_test.gd expects.
#   godot --headless --path godot --fixed-fps 60 -s res://test/plots_build_test.gd        prints "PLOTS_BUILD OK"
extends SceneTree

const Build := preload("res://scripts/plots/plots_build.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const GameData := preload("res://scripts/game_data.gd")
const Minigame := preload("res://scripts/dismantle_minigame.gd")
const RADIO := {"gold": 0.0001, "palladium": 0.0001, "silver": 0.006, "copper_burnt": 0.3, "steel": 0.6, "aluminium": 0.25}  # as in dismantle_test.gd
const LEVEL_1 := 0.85
const MAX_TRIANGLES := {"shed": 7000, "ruin": 1700}
const NEIGHBOURS := ["sheds:stove", "sheds:bench", "guardhouse:", "shelter:"]

var _bad := 0
var _gs: Node
var _cfg: Dictionary
var _shed: Dictionary
var _place: Node3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_BUILD FAIL: " + what)

func _json(title: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/%s.json" % title))

func _go() -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", "plots")
	_place = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame

func _top(place: Node) -> Node3D:
	return place.get_node("Build/Electronics") as Node3D

func _stands(place: Node) -> bool:
	return _top(place).has_node("LeftWall")

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	root.get_node("Places").set("autostart", false)
	root.get_node("WorldClock").set_process(false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = _json("build")
	_shed = _cfg["sheds"][0]
	await process_frame
	_look()
	_apart()
	_gs.state["minutes"] = 23.0 * 60.0
	await _go()

	# too little: nothing happens but words
	_check(not _stands(_place) and _top(_place).has_node("Offer"), "no ruin with a board at the start of a game")
	_check(_bench() == null, "an electronics bench before anything is paid for")
	_gs.state["money"] = 370
	_gs.state["metals"] = {"steel": 11.0, "copper_bright": 3.0}
	(_place.get_node("Player") as Node3D).position = Vector3(1.2, 0.05, -6.2)
	await _walk([Vector3(-3.0, 0, -7.9), _at(0.72, 4.0)], _at(0.72, 2.12, 1.25))
	_check(_said() == "Brakuje: 230 rub., 4 kg stali", "with 370 rub. and 11 kg E says: '%s'" % _said())
	_check(not _stands(_place) and int(_gs.state["money"]) == 370 and _gs.state["metals"]["steel"] == 11.0 and (_gs.state["sheds"] as Dictionary).is_empty(), "something was taken or built without the full price")
	for c: Array in [[600, 14.96, "Brakuje: 0,1 kg stali"], [599, 15.0, "Brakuje: 1 rub."], [0, 0.0, "Brakuje: 600 rub., 15 kg stali"]]:
		_gs.state["money"] = c[0]
		_gs.state["metals"] = {"steel": c[1]}
		await _press_e()
		_check(_said() == c[2] and not _stands(_place) and int(_gs.state["money"]) == c[0], "%s rub. and %s kg: '%s'" % [c[0], c[1], _said()])

	# enough
	_gs.state["money"] = 1000
	_gs.state["metals"] = {"steel": 40.5, "copper_bright": 3.0}
	var others := _fingerprint()
	await _press_e()
	print("PLOTS_BUILD: after paying %s rub., %s" % [_gs.state["money"], _gs.state["metals"]])
	_check(int(_gs.state["money"]) == 400 and absf(float(_gs.state["metals"]["steel"]) - 25.5) < 1e-6 and _gs.state["metals"]["copper_bright"] == 3.0, "the price is not 600 rub. and 15 kg of steel")
	_check(int(_gs.state["sheds"].get("electronics", 0)) == 1, "the save does not know the shed")
	_check(_top(_place).has_node("Growth"), "the shed does not rise part by part")
	_check(_bench() == null, "the bench works before the shed stands")
	_check(not (_top(_place).get_node("Lamp") as Light3D).visible, "the lamp burns before the shed stands")
	await _press_e()
	_check(not Build.pay(_gs, _shed) and int(_gs.state["money"]) == 400, "it can be paid for twice")
	await _grown(_place)
	_check(not _top(_place).has_node("Offer") and not _top(_place).has_node("PostFront") and not _top(_place).has_node("Board"), "the ruin or its board still stands")
	_check(_top(_place).find_children("*", "StaticBody3D", false, false).size() == (_shed["bodies"] as Array).size(), "the shed has no colliders")
	_check(_fingerprint() == others, "something else on the allotments changed with it")
	_walls()
	_gs.state["bag"] = ["old_radio"]
	await _walk([_at(-0.60, 3.2), _at(-0.60, 0.9), _at(0.12, -0.22)], _at(0.88, -0.22, 0.85))
	var p := _place.get_node("Player") as Node3D
	print("PLOTS_BUILD: the player at the table at %s, %.2f m from its middle" % [p.position, Vector2(p.position.x - _at(0.88, -0.22).x, p.position.z - _at(0.88, -0.22).z).length()])
	_bench_place()
	await _dismantle()
	await _walk([_at(-0.60, 0.9), _at(-0.60, 3.2)], _at(-0.60, 6.0, 1.6))
	await _lamp()

	# saved, loaded, and an old save
	_gs.state = {}
	_check(_gs.load_game() and Build.is_built(_gs, "electronics") and int(_gs.state["money"]) == 400, "the saved game lost the shed or charged again: %s, %s rub." % [_gs.state["sheds"], _gs.state["money"]])
	await _go()
	_check(_stands(_place) and _bench() != null and not _top(_place).has_node("Growth") and not _top(_place).has_node("Offer"), "after loading the shed does not just stand, with its bench")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	old.erase("sheds")
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	_check(_gs.load_game() and _gs.state["sheds"] is Dictionary and not Build.is_built(_gs, "electronics"), "a save from before the sheds does not load")
	for i in 5:
		await physics_frame
	_check(not _stands(_place) and _bench() == null and _top(_place).has_node("Offer"), "the ruin does not come back with a game in which it was never paid")

	await _two_peers()
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_BUILD %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

func _said() -> String:
	return String(_place.get_node("Build").get("_hud").get("_text"))

func _grown(place: Node) -> void:
	var left := 900
	while _top(place).has_node("Growth") and left > 0:
		await physics_frame
		left -= 1
	_check(left > 0, "the shed never finishes")
	await physics_frame
	await physics_frame

func _at(x: float, z: float, y := 0.0) -> Vector3:
	return Build.place(_shed) * Vector3(x, y, z)

# Where everything else that is solid stands.
func _fingerprint() -> int:
	var out := []
	for b: Node in _place.find_children("*", "StaticBody3D", true, false):
		if not _place.get_node("Build").is_ancestor_of(b):
			out.append([String(_place.get_path_to(b)), (b as Node3D).global_transform])
	return hash(out)

func _look() -> void:
	for id: String in _shed["price"]:
		var there := false
		for line: String in _shed["board"]:
			there = there or line.split(" ").has(str(int(_shed["price"][id])))
		_check(there, "the board does not name the price in %s" % id)
	for part: String in MAX_TRIANGLES:
		var name_of := "build_electronics_%s" % part
		var look := (load("res://places/plots/%s_look.scn" % name_of) as PackedScene).instantiate()
		var tris := 0
		for mi: MeshInstance3D in look.get_children():
			tris += mi.mesh.get_faces().size() / 3
		look.free()
		var img := (load("res://materials/plots/site_%s.png" % name_of) as Texture2D).get_image()
		var colours := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					colours[c.to_rgba32()] = true
		print("PLOTS_BUILD: %s, %d triangles, picture %s, %d colours" % [part, tris, img.get_size(), colours.size()])
		_check(tris > 0 and tris < MAX_TRIANGLES[part], "%s: %d triangles" % [part, tris])
		_check(maxi(img.get_width(), img.get_height()) <= 512 and img.has_mipmaps() and colours.size() <= 24, "%s: %s, %d colours" % [part, img.get_size(), colours.size()])

func _corners(at: Array, ry: float, w: float, d: float) -> PackedVector2Array:
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), Vector3(at[0], 0, at[1]))
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := t * Vector3(c.x * w * 0.5, 0, c.y * d * 0.5)
		out.append(Vector2(p.x, p.z))
	return out

func _apart() -> void:
	var mine := _corners(_shed["at"], _shed["ry"], _shed["size"][0], _shed["size"][1])
	var r: Array = _json("site")["flat"]["rect"]
	var all := {"elevator": PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])])}
	for key: String in NEIGHBOURS:
		var c := _json(key.get_slice(":", 0))
		if key.get_slice(":", 1) != "":
			c = c[key.get_slice(":", 1)]
		all[key] = _corners(c["at"], c["ry"], c["size"][0], c["size"][1])
	for t: Dictionary in _json("site")["things"]:
		if t.has("body") and (t["body"] as Dictionary).has("box") and String(t.get("piece", t["set"])) in ["shed", "tinshed", "ruin", "privy", "greenhouse"]:
			all["%s %s" % [t.get("piece", t["set"]), t["at"]]] = _corners(t["at"], float(t.get("ry", 0.0)), t["body"]["box"][0], t["body"]["box"][2])
	for key: String in all:
		var least := INF
		for i in 4:
			for k in 4:
				var q := Geometry2D.get_closest_points_between_segments(mine[i], mine[(i + 1) % 4], all[key][k], all[key][(k + 1) % 4])
				least = minf(least, q[0].distance_to(q[1]))
		_check(least >= 6.0, "only %.1f m to %s" % [least, key])

# A box 0.9 m wide and 1.95 m high goes in through the door; every wall holds from both sides, also in a jump.
func _walls() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var space := p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.95, 1.95, 1.4)
	q.shape = box
	q.transform = Build.place(_shed) * Transform3D(Basis.IDENTITY, Vector3(-0.60, 1.0, 1.6))
	q.exclude = [p.get_rid()]
	var hits := space.intersect_shape(q, 4)
	_check(hits.is_empty(), "the door is not free: %s" % [hits.map(func(h: Dictionary) -> String: return (h["collider"] as Node).name)])
	var t := Build.place(_shed)
	for y: float in [0.05, 0.7]:
		for w: Array in [[Vector3(-0.5, y, 0.5), Vector3(-3, 0, 0)], [Vector3(0.2, y, 0.9), Vector3(3, 0, 0)], [Vector3(-0.1, y, 0.2), Vector3(0, 0, -3)], [Vector3(0.45, y, 0.8), Vector3(0, 0, 3)],
				[Vector3(-3.0, y, 0.2), Vector3(3, 0, 0)], [Vector3(3.0, y, 0.2), Vector3(-3, 0, 0)], [Vector3(0.0, y, -3.2), Vector3(0, 0, 3)], [Vector3(0.7, y, 3.4), Vector3(0, 0, -3)]]:
			_check(p.test_move(t * Transform3D(Basis.IDENTITY, w[0]), t.basis * (w[1] as Vector3)), "a way through the wall from %s" % w[0])

# 0.9 m of free floor before the table.
func _bench_place() -> void:
	var spot := _top(_place).get_node_or_null("BenchPlace") as Node3D
	_check(spot != null, "no place for the bench")
	if spot == null:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.8, 0.9)
	q.shape = box
	q.transform = _top(_place).global_transform * Transform3D(Basis.IDENTITY, Vector3(float(_shed["bench"]["at"][0]) - 0.75, 1.0, float(_shed["bench"]["at"][1])))
	q.exclude = [(_place.get_node("Player") as CharacterBody3D).get_rid()]
	var hits := (_place.get_node("Player") as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 4)
	_check(hits.is_empty(), "no room to stand before the table: %s" % [hits.map(func(h: Dictionary) -> String: return (h["collider"] as Node).name)])

func _bench() -> Node:
	return _place.get_node_or_null("Build/Electronics/BenchPlace/ElectronicsBench")

# The E of the walk has opened the bench on the one radio in the bag: a perfect run at par time.
func _dismantle() -> void:
	var b := _bench()
	_check(b != null and not (b.get("job") as Dictionary).is_empty() and b.get("_game") != null and paused, "E does not open the electronics bench")
	if b == null or b.get("_game") == null:
		return
	var before: Dictionary = (_gs.state["metals"] as Dictionary).duplicate()
	var g: Node = b.get("_game")
	g.press(g.option_pos(0))
	g.release(g.pointer)
	_check(g.phase == "screws" and g.item == "old_radio", "the radio cannot be picked: %s '%s'" % [g.phase, g.item])
	var order: Array = g.screws.duplicate()
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["order"] < y["order"])
	for s: Dictionary in order:
		g.press(s["pos"])
	for i: int in g.chips.size():
		g.press((g.chips[i]["rect"] as Rect2).get_center())
		var guard := 0
		while g.heating >= 0 and g.heat < (g.zone[0] + g.zone[1]) / 2.0 and guard < 2000:
			g.step(0.01)
			guard += 1
		g.release(g.pointer)
	g.elapsed = float(g.cfg["par"])
	var left := 200
	while g.phase == "sort" and left > 0:
		left -= 1
		var tray: Array = g.parts.filter(func(p: Dictionary) -> bool: return p["state"] == "tray")
		g.press(tray[0]["pos"])
		g.release(g.bin_rect(Minigame.BINS.find(g.parts[g.drag]["type"])).get_center())
	_check(g.phase == "done", "the run does not end: %s" % g.phase)
	_check(await _until(func() -> bool: return (b.get("job") as Dictionary).is_empty(), 15000), "the bench does not close after the last piece")
	var got := {}
	for m: String in _gs.state["metals"]:
		var kg := float(_gs.state["metals"][m]) - float(before.get(m, 0.0))
		if kg > 0.0:
			got[m] = snappedf(kg, 1e-6)
	print("PLOTS_BUILD: a radio taken apart in the shed gave %s" % got)
	var good := got.size() == RADIO.size()
	for m: String in RADIO:
		good = good and absf(float(got.get(m, -1.0)) - float(RADIO[m]) * LEVEL_1) < 2e-6
	_check(good, "that is not what the cellar's bench gives")
	_check((_gs.state["bag"] as Array).is_empty() and not paused, "the radio is still in the bag, or the game stands still")

func _turn_to(target: Vector3) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var head := p.get_node("Head") as Node3D
	var to := target - head.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

# On foot from goal to goal, then a look at `at` and E.
func _walk(goals: Array, at: Vector3) -> void:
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
		_turn_to(at)
		await physics_frame
	await _press_e()

func _press_e() -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = on
		Input.parse_input_event(e)
		await physics_frame
		await physics_frame

func _lamp() -> void:
	var lamps := _place.get_node("Build").find_children("*", "Light3D", true, false)
	_check(lamps.size() == 1, "%d lamps in the shed, not one" % lamps.size())
	for h: Array in [[13.0, false], [18.0, true], [23.0, true], [8.0, false]]:
		_gs.state["minutes"] = h[0] * 60.0
		for i in 40:
			await process_frame
		_check((lamps[0] as Light3D).visible == h[1], "the lamp at %s: lit = %s" % [h[0], not h[1]])

# ---- a room: the guest pays, the host's allotments get the shed and his store pays once; and the other way round it is there on joining

func _until(cond: Callable, ms := 8000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _two_peers() -> void:
	_gs.reset_state()
	_gs.state["money"] = 700
	_gs.state["metals"] = {"steel": 20.0}
	await _go()  # the host stands on the allotments
	var guest_gs: Node = GameStateScript.new()
	guest_gs.state["sheds"] = {}
	var h := root.get_node("Net")
	h.skip_upnp = true
	h.get_node("NetView").send_local = false
	h.state_sync.autosave = false
	var side := Node.new()
	side.name = "G"
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/G"))
	var g: Node = NetScript.new()
	g.name = "Net"
	g.skip_upnp = true
	side.add_child(g)
	g.get_node("NetView").send_local = false
	g.state_sync.bind(guest_gs)
	h.state_sync.bind(_gs)
	g.state_sync.bind(guest_gs)
	_gs.on_commit = h.state_sync.flush
	var port := int(GameData.load_data("net")["NET"]["port"]) + 41
	_check(h.host("Janek", port) == OK, "host() failed")
	g.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func() -> bool: return h.players.size() == 2 and guest_gs.net_guest), "the room did not fill")
	_check(int(guest_gs.state["money"]) == 700 and not Build.is_built(guest_gs, "electronics"), "the guest does not have the host's store")
	_check(Build.pay(guest_gs, _shed), "the guest cannot pay from the shared store")
	_check(await _until(func() -> bool: return Build.is_built(_gs, "electronics")), "the host never hears of the shed")
	_check(await _until(func() -> bool: return _stands(_place)), "the host does not see the shed")
	_check(int(_gs.state["money"]) == 100 and absf(float(_gs.state["metals"]["steel"]) - 5.0) < 1e-6, "the shared store: %s rub., %s" % [_gs.state["money"], _gs.state["metals"]])
	_check(int(guest_gs.state["money"]) == 100 and not Build.pay(_gs, _shed), "it can be paid for again on the other side")
	g.leave()
	h.leave()
	_check(not Build.is_built(guest_gs, "electronics"), "the guest took the shed home into his own save")
	guest_gs.free()
