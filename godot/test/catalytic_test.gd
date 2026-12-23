# Cutting converters on the real car park (#862, scripts/catalytic_car.gd): E on the free side of each workable car slides the view under
# it (the body stays), nothing at other cars; holding cuts for the data's seconds, a release in the middle and Esc keep the progress; one
# converter in the bag, "Już wycięty" the same day, whole again the next; noise as the data only while cutting; a knock-out throws you out
# on your own feet with everything given back; a full bag leaves the converter beside the car; a friend's flags block and mark a car.
#   godot --headless --path godot --fixed-fps 60 -s res://test/catalytic_test.gd        prints "CATALYTIC OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Knockout := preload("res://scripts/knockout.gd")
const ITEM := "catalytic_converter"

var _bad := 0
var _cfg: Dictionary
var _site: Dictionary
var _sizes: Dictionary
var _gs: Node
var _place: Node3D
var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "carpark"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = GameData.load_data("carpark/cut")
	_site = GameData.load_data("carpark/site")
	_sizes = GameData.load_data("carpark/cars")
	_place = (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await physics_frame
		await process_frame

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.05)

# Stands beside the free side of a car, facing it, a step along it, as one would.
func _stand(c: Dictionary) -> void:
	var s: Dictionary = _sizes[c["id"]]
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(c["ry"]))), Vector3(c["at"][0], 0, c["at"][1]))
	var side := float(c["work"]["side"]) if c.has("work") else 1.0
	var cz: float = s["cat"][2] if s.has("cat") else 0.6
	var spot := at * Vector3(side * (float(s["size"][0]) * 0.5 + 0.55), 0, cz)
	var aim := at * Vector3(side * float(s["size"][0]) * 0.5, 0.65, cz)
	_player.velocity = Vector3.ZERO
	_player.global_position = spot + Vector3.UP * 0.05
	_player.rotation = Vector3(0, atan2(spot.x - aim.x, spot.z - aim.z), 0)
	_player.reset_physics_interpolation()
	await _wait(0.6)
	var head := _player.get_node("Head") as Node3D
	var eye: Vector3 = (_player.get_node("Head/Camera3D") as Node3D).global_position
	head.rotation.x = atan2(aim.y - eye.y, Vector2(aim.x - eye.x, aim.z - eye.z).length())
	_player.get_node("Head/Camera3D").rotation.x = 0.0
	_player.set("_pitch", head.rotation.x)
	await _wait(0.3)

func _press_e() -> void:
	Input.action_press("interact")
	await _wait(0.1)
	Input.action_release("interact")

func _aimed() -> String:
	var a: Variant = _player.get_node("Interactor").get("aimed")
	return "" if a == null else String(a.prompt_text)

func _cut(car: Node3D, seconds: float) -> void:
	Input.action_press("interact")
	await _wait(seconds)
	Input.action_release("interact")
	await _wait(0.1)

func _count() -> int:
	return (_gs.state["bag"] as Array).count(ITEM)

func _run() -> void:
	await _wait(0.5)
	_player = _place.get_node("Player")
	_place.get_node("Guards").free()  # no watchman here: he would come for the saw (#863, carpark_watch_test.gd)
	_place.get_node("RaidRun").process_mode = Node.PROCESS_MODE_DISABLED  # the test moves the calendar: no dawn may send it home
	var cars: Array = _site["cars"]["list"]
	var work := cars.filter(func(c: Dictionary) -> bool: return c.has("work"))
	_check(work.size() == 6, "%d workable cars" % work.size())
	await _no_tool(work[0])
	_gs.state["tools"] = ["hacksaw"]
	await _wait(0.2)
	await _each_car(work)
	# a car that is not workable: nothing
	for c: Dictionary in cars:
		if c["id"] == "lot_d":
			await _stand(c)
			_check(_aimed() == "", "lot_d offers: %s" % _aimed())
			await _press_e()
			await _wait(0.3)
	_check(_place.get_node_or_null("Cat_lot_d") == null, "lot_d has a converter")
	await _whole_job(work[1])
	await _forced(work[2])
	await _full_bag(work[3])
	await _friends(work[4])
	await _tool_times(work[5])
	print("CATALYTIC OK" if _bad == 0 else "CATALYTIC FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _each_car(work: Array) -> void:
	for c: Dictionary in work:
		var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
		await _stand(c)
		_check(_aimed() == _cfg["words"]["prompt"], "%s: prompt is '%s'" % [c["id"], _aimed()])
		var body := _player.global_position
		var crouch: bool = _player.get("_crouch_toggle")
		await _press_e()
		await _wait(float(_cfg["inS"]) + 0.3)
		_check(car.get("state") == "under", "%s: state %s" % [c["id"], car.get("state")])
		if car.get("state") != "under":
			continue
		var cam: Camera3D = root.get_camera_3d()
		var local := car.to_local(cam.global_position)
		var half := float(_sizes[c["id"]]["size"][0]) * 0.5
		var want := Vector3(float(c["work"]["side"]) * (half - float(_cfg["inM"])), float(_cfg["eyeM"]), float(_sizes[c["id"]]["cat"][2]) + float(_cfg["alongM"]))
		_check(local.distance_to(want) < 0.01, "%s: eye at %s, wanted %s" % [c["id"], local, want])
		_check(_player.global_position.distance_to(body) < 0.005, "%s: the body moved %.3f m" % [c["id"], _player.global_position.distance_to(body)])
		_check(not _player.is_physics_processing(), "%s: can still walk" % c["id"])
		_check(_player.stealth.stance == "crouch" and _player.stealth.cover == float(_cfg["cover"]), "%s: not hidden" % c["id"])
		_check(_player.stealth.noise == 0.0, "%s: noise %.2f while lying still" % [c["id"], _player.stealth.noise])
		await _key(KEY_S)
		await _wait(float(_cfg["outS"]) + 0.3)
		_check(car.get("state") == "idle" and _player.is_physics_processing() and _player.stealth.cover == 1.0, "%s: did not come out" % c["id"])
		_check(_player.get("_crouch_toggle") == crouch and root.get_camera_3d() == _player.get_node("Head/Camera3D"), "%s: eyes or crouch not given back" % c["id"])
		_check(_count() == 0 and car.get("progress") == 0.0, "%s: something was cut by sliding" % c["id"])

func _whole_job(c: Dictionary) -> void:
	var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
	var total := float(_cfg["tools"]["hacksaw"]["cutS"])
	var mesh: MeshInstance3D = _place.get_node("Look/" + String(c["id"]).to_pascal_case())
	var tris: int = mesh.mesh.surface_get_array_index_len(0) / 3
	await _stand(c)
	await _press_e()
	await _wait(float(_cfg["inS"]) + 0.3)
	Input.action_press("interact")
	await _wait(total * 0.3)
	_check(absf(_player.stealth.noise - float(_cfg["tools"]["hacksaw"]["noise"])) < 0.001, "noise while cutting %.3f" % _player.stealth.noise)
	_check(car.get("cutting") and car.get("view").sparks_on, "no sparks while cutting")
	Input.action_release("interact")
	await _wait(1.0)
	var half_way: float = car.get("progress")
	_check(_player.stealth.noise == 0.0 and not car.get("cutting"), "still loud after letting go: %.2f" % _player.stealth.noise)
	_check(absf(half_way * total - total * 0.3) < 0.1, "progress %.3f after %.2f s" % [half_way, total * 0.3])
	await _key(KEY_ESCAPE)
	await _wait(float(_cfg["outS"]) + 0.3)
	_check(car.get("state") == "idle" and car.get("progress") == half_way, "Esc: state %s, progress %.2f" % [car.get("state"), car.get("progress")])
	await _stand(c)
	await _press_e()
	await _wait(float(_cfg["inS"]) + 0.3)
	await _cut(car, total - half_way * total - 0.4)
	_check(_count() == 0, "got it %.1f s early" % 0.4)
	await _cut(car, 1.0)
	_check(_count() == 1, "%d converters in the bag" % _count())
	_check(_gs.is_picked("carpark", "cat_" + String(c["id"])), "not marked done")
	var left: int = mesh.mesh.surface_get_array_index_len(0) / 3
	_check(left < tris - 60 and left > tris - 250, "triangles %d -> %d" % [tris, left])
	_check(car.has_node("Stubs") and car.get_node("Stubs").get_child_count() == 2, "no torn pipe ends")
	print("  %s: %.1f s of cutting, %d of %d triangles of the car taken out" % [c["id"], total, tris - left, tris])
	await _cut(car, 1.0)
	_check(_count() == 1 and _player.stealth.noise == 0.0, "cutting what is cut")
	await _key(KEY_ESCAPE)
	await _wait(float(_cfg["outS"]) + 0.3)
	await _stand(c)
	_check(_aimed() == _cfg["words"]["done"], "prompt after: '%s'" % _aimed())
	await _press_e()
	await _wait(0.5)
	_check(car.get("state") == "idle", "went under a cut car")
	_check(_gs.save_game() and _gs.load_game() and _gs.is_picked("carpark", "cat_" + String(c["id"])), "not kept in the save")
	_gs.state["day"] = int(_gs.state["day"]) + 1
	await _wait(0.3)
	_check(_aimed() == _cfg["words"]["prompt"] and not car.has_node("Stubs") and mesh.mesh.surface_get_array_index_len(0) / 3 == tris, "not whole the next day")
	await _press_e()
	await _wait(float(_cfg["inS"]) + 0.3)
	await _cut(car, total + 0.2)
	_check(_count() == 2, "the next day: %d converters" % _count())
	await _key(KEY_ESCAPE)
	await _wait(float(_cfg["outS"]) + 0.3)
	_gs.state["bag"] = []

func _forced(c: Dictionary) -> void:
	var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
	await _stand(c)
	await _press_e()
	await _wait(float(_cfg["inS"]) + 0.3)
	Input.action_press("interact")
	await _wait(1.0)
	var camera := _player.get_node("Head/Camera3D") as Camera3D
	var was := camera.transform
	Knockout.play(_player, [], func(_note: String) -> bool: return true)  # "the room's waiting screen took over": nobody goes home
	await _wait(0.1)
	Input.action_release("interact")
	_check(car.get("state") == "idle" and not car.get("cutting"), "knock-out: state %s" % car.get("state"))
	_check(_player.is_physics_processing() and _player.stealth.cover == 1.0 and not _player.get("_crouch_toggle"), "knock-out: not upright with input back")
	_check(_player.get_node("Interactor").is_physics_processing(), "knock-out: E stays dead")
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	await _wait(6.0)
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	camera.transform = was  # the knock-out sank the eyes; a real one ends the raid

func _full_bag(c: Dictionary) -> void:
	var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
	while _gs.bag_add("extension_cord"):
		pass
	var before: int = (_gs.state["bag"] as Array).size()
	await _stand(c)
	await _press_e()
	await _wait(float(_cfg["inS"]) + 0.3)
	await _cut(car, float(_cfg["tools"]["hacksaw"]["cutS"]) + 0.2)
	_check(_count() == 0 and (_gs.state["bag"] as Array).size() == before, "full bag took it")
	var drops: Array = _gs.dropped_in("carpark")
	_check(drops.size() == 1 and drops[0]["item"] == ITEM, "dropped: %s" % [drops])
	await _key(KEY_ESCAPE)
	await _wait(float(_cfg["outS"]) + 0.3)
	_gs.state["bag"] = []
	var pickup: Node = _place.get_node("Pickups").get_child(_place.get_node("Pickups").get_child_count() - 1)
	_check(pickup.get("item_id") == ITEM, "no pickup beside the car")
	pickup.call("_on_used")
	_check(_count() == 1 and _gs.dropped_in("carpark").is_empty(), "could not take it later")
	_gs.state["bag"] = []

# The two flags the host of a room passes on (net_loot.gd set_lever -> set_live on every floor).
func _friends(c: Dictionary) -> void:
	var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
	car.get("_taken").set_live(false)
	await _stand(c)
	_check(_aimed() == _cfg["words"]["busy"], "busy prompt: '%s'" % _aimed())
	await _press_e()
	await _wait(0.5)
	_check(car.get("state") == "idle", "went under a car somebody is under")
	car.get("_taken").set_live(true)
	car.get("_cut").set_live(false)
	await _wait(0.2)
	_check(_aimed() == _cfg["words"]["done"] and car.has_node("Stubs") and _count() == 0, "a friend's cut not seen here")

# Without a hacksaw or a grinder: the car says what is missing and E does nothing (#864).
func _no_tool(c: Dictionary) -> void:
	var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
	for tools: Array in [[], ["jack", "crowbar"]]:
		_gs.state["tools"] = tools
		await _wait(0.2)
		await _stand(c)
		_check(_aimed() == "Potrzebna piłka do metalu", "no tool: prompt '%s'" % _aimed())
		await _press_e()
		await _wait(0.5)
		_check(car.get("state") == "idle" and car.get("progress") == 0.0, "went under with %s" % [tools])
	_gs.state["tools"] = []

# Holds the button and counts the physics ticks of cutting until it is out; returns [seconds, the tool used].
func _timed(c: Dictionary, tools: Array, quiet: bool) -> Array:
	var car: Node3D = _place.get_node("Cat_" + String(c["id"]))
	_gs.state["day"] = int(_gs.state["day"]) + 1
	_gs.state["tools"] = tools
	_gs.state["bag"] = []
	await _wait(0.3)
	await _stand(c)
	await _press_e()
	await _wait(float(_cfg["inS"]) + float(_cfg["jack"]["extraInS"]) + 0.3)
	if quiet:
		Input.action_press("crouch_hold")
	Input.action_press("interact")
	var ticks := 0
	var used := ""
	while _count() == 0 and ticks < 60 * 40:
		await process_frame
		if bool(car.get("cutting")) or _count() == 1:
			ticks += 1
		used = car.get("tool_id")
	Input.action_release("interact")
	Input.action_release("crouch_hold")
	var cover: float = _player.stealth.cover
	var lift: float = (_place.get_node("Look/" + String(c["id"]).to_pascal_case()) as Node3D).position.y
	await _key(KEY_ESCAPE)
	await _wait(float(_cfg["outS"]) + 0.3)
	return [ticks / 60.0, used, cover, lift]

func _tool_times(c: Dictionary) -> void:
	var mesh := _place.get_node("Look/" + String(c["id"]).to_pascal_case()) as Node3D
	var y := mesh.position.y
	for q: Array in [[["hacksaw"], false, "hacksaw", 22.0], [["angle_grinder"], false, "angle_grinder", 8.0], [["hacksaw", "angle_grinder"], false, "angle_grinder", 8.0],
			[["hacksaw", "angle_grinder"], true, "hacksaw", 22.0], [["hacksaw", "jack"], false, "hacksaw", 22.0]]:
		var r: Array = await _timed(c, q[0], q[1])
		var jack: bool = "jack" in q[0]
		_check(r[1] == q[2] and absf(float(r[0]) - float(q[3])) < 0.05, "%s (crouch held %s): %.2f s with %s" % [q[0], q[1], r[0], r[1]])
		_check(is_equal_approx(r[2], 0.25 if jack else 0.5), "%s: cover %.2f" % [q[0], r[2]])
		_check(absf(float(r[3]) - y - (0.06 if jack else 0.0)) < 0.001, "%s: car lifted %.3f m" % [q[0], float(r[3]) - y])
		_check(absf(mesh.position.y - y) < 0.001 and _player.stealth.cover == 1.0, "%s: car or cover not given back" % [q[0]])
		print("  tools %s, crouch %s: %s, %.2f s, cover %.2f, lift %.2f m" % [q[0], q[1], r[1], r[0], r[2], float(r[3]) - y])
