# The car park's watchman and his dog (#863, scripts/carpark/carpark_watch.gd) on the real place, the real player walked with
# the keys: silence leaves him in his booth; the saw at each audible car brings him out to it (times printed), the two far
# cars do not; hide and he searches and goes back; stay in the open and it is a chase, the dog off its chain and the cuffs;
# the chain's own ground wakes the dog and him; every workable car's free side can be walked to. Also a friend's saw in a
# joint raid, being grabbed under a car, and how far a passing man sees you under one (printed).
#   godot --headless --path godot --fixed-fps 60 -s res://test/carpark_watch_test.gd        prints "CARPARK WATCH OK"
# CI runs it as two halves side by side (-- night, -- late: the grinder and how far he sees under a car); no word = both.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")
const WallCount := preload("res://scripts/wall_count.gd")
const AUDIBLE := ["estate_3", "lot_f", "lot_g", "lot_i"]
const FAR := ["lot_l", "lot_n"]   # deeper in the dark: the saw does not reach the booth (a property of the place)
# From the vehicle in through the west side of the gate, crouched, and up to the far row.
const CREEP := [Vector2(3.4, 11.0), Vector2(3.3, 8.6), Vector2(-0.5, 6.0), Vector2(-4.5, 1.0), Vector2(-4.6, -10.0), Vector2(-4.6, -22.0), Vector2(0.0, -23.5)]

var _bad := 0
var _watch: Node
var _place: Node3D
var _player: CharacterBody3D
var _brain: GuardBrain
var _guard: GuardPatrol
var _dog: DogBrain
var _cars := {}
var _states: Array[String] = []
var _clock := 0.0
var tool_now := "hacksaw"

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node("Places")
	places.autostart = false   # before the first frame: a home place loaded on top would add its walls
	places.current = "carpark"
	root.get_node("GameState").reset_state()
	seed(863)
	_place = (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _frame() -> void:
	await physics_frame
	await process_frame
	_clock += 1.0 / 60.0

func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await _frame()

# Waits until `done` says yes; the seconds it took, or -1 after `most`.
func _until(done: Callable, most: float) -> float:
	var t0 := _clock
	while _clock - t0 < most:
		if done.call():
			return _clock - t0
		await _frame()
	return -1.0

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _put(at: Vector3, yaw := 0.0) -> void:
	_player.global_position = at + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3(0, yaw, 0)
	_player.reset_physics_interpolation()

# Walks the real body along the points, on the keys. `stop` may end it early.
func _walk(points: Array, crouch: bool, run := false, stop := Callable()) -> void:
	_player.set("_crouch_toggle", crouch)
	if run:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	for p: Vector2 in points:
		var t0 := _clock
		while Vector2(_player.global_position.x, _player.global_position.z).distance_to(p) > 0.35 and _clock - t0 < 40.0:
			if stop.is_valid() and stop.call():
				break
			_player.rotation.y = atan2(_player.global_position.x - p.x, _player.global_position.z - p.y)
			await _frame()
		_check(_clock - t0 < 40.0, "cannot walk to %s (at %s)" % [p, _player.global_position])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(0.1)

# Beside the free side of a car, facing it (as catalytic_test.gd does).
func _beside(id: String) -> Vector3:
	var car: Node3D = _cars[id]
	var cat: Vector3 = car.get("_cat")
	return car.to_global(Vector3(float(car.get("_side")) * (float(car.get("_half")) + 0.55), 0, cat.z))

func _stand(id: String) -> void:
	var spot := _beside(id)
	var aim: Vector3 = (_cars[id] as Node3D).to_global(_cars[id].get("_cat"))
	_put(spot, atan2(spot.x - aim.x, spot.z - aim.z))
	await _wait(0.4)

# Everybody back to where the night starts.
func _fresh() -> void:
	Input.action_release("interact")
	for car: Node3D in _cars.values():
		if String(car.get("state")) != "idle":
			car.call("_release")
		car.set("progress", 0.0)
	_put(Vector3(5.3, 0, 40.0))   # out of everybody's reach for a moment
	_brain.peace.clear()
	_dog.peace.clear()
	_brain.bound.clear()
	_brain.alert_left = 0.0
	_brain.spot = 0.0
	_brain.hear = 0.0
	_brain.best = {}
	_brain.set_state("patrol")
	_dog.call_back()
	_dog.set("state", "heel")
	_dog.noticed = 0.0
	_dog.global_position = _dog.post
	_watch.call("_sit")
	_watch.next_round = 1000.0
	root.get_node("GameState").reset_state()   # nothing is cut yet, the bag is empty
	root.get_node("GameState").state["tools"] = [tool_now]
	_player.set("_crouch_toggle", false)
	_player.set_physics_process(true)
	_player.set_process_input(true)
	_player.get_node("Cuffs").call("take_off")
	_watch.heard = 0
	await _wait(0.5)
	_states.clear()

func _saw(id: String, seconds: float) -> void:
	await _stand(id)
	_cars[id].call("slide_in")
	await _until(func() -> bool: return _cars[id].get("state") == "under", 3.0)
	_check(_cars[id].get("state") == "under", "%s: cannot get under it" % id)
	await _wait(0.1)
	Input.action_press("interact")
	await _wait(seconds)
	Input.action_release("interact")

func _run() -> void:
	await _wait(0.5)
	_player = _place.get_node("Player")
	_watch = _place.get_node("Guards")
	_place.get_node("RaidRun").remaining = 100000.0
	_guard = _watch.guards[0]
	_brain = _watch.brains[0]
	_dog = _watch.dogs[0]
	_brain.state_changed.connect(func(_a: String, b: String) -> void: _states.append(b))
	for c: Node in _place.get_children():
		if String(c.name).begins_with("Cat_"):
			_cars[String(c.name).substr(4)] = c
	_check(_watch.guards.size() == 1 and _watch.dogs.size() == 1 and _cars.size() == 6, "one man, one dog, six cars")
	_check(_guard.walk_speed == 1.05 and _guard.run_speed == 4.6 and _guard.variant == "kaban", "not the depot's Kaban")
	_check(_watch.seated and not _guard.model.visible and _watch.window.visible and not _guard.model.is_torch_on(), "does not start in his booth")
	_check(_brain.cfg["viewDistance"] == 7.0 or _brain.cfg["viewDistance"] == 7, "short sight from the chair")
	_check(_watch.next_round >= 140.0 and _watch.next_round <= 240.0, "first round in %.0f s" % _watch.next_round)
	print("  nav: %d polygons, baked in %.0f ms" % [_watch.region.navigation_mesh.get_polygon_count(), _watch.bake_ms])
	await _wait(9.0)   # past his arrivalGrace and the dog's
	var part := OS.get_cmdline_user_args()
	if not "late" in part:
		await _night()
	if not "night" in part:
		tool_now = "angle_grinder"
		await _times()
	print("CARPARK WATCH OK" if _bad == 0 else "CARPARK WATCH FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _night() -> void:
	_check(_flat(_dog.global_position, _dog.post) < 0.2 and _dog.model.mode == "lie", "the dog does not lie at its peg: %s %s" % [_dog.global_position, _dog.model.mode])
	await _paths()
	await _silence()
	await _times()
	await _hide()
	await _open()
	await _chain()
	await _round()
	await _friend()
	await _under_car_sight()

# (6) the booth door reaches the free side of all six, and the round's points.
func _paths() -> void:
	var map := _place.get_world_3d().navigation_map
	var goals := {}
	for id: String in _cars:
		goals[id] = _beside(id)
	for i in (_watch.get("_round") as Array).size():
		goals["round %d" % i] = _watch.get("_round")[i]["pos"]
	for k: String in goals:
		var path := NavigationServer3D.map_get_path(map, _watch.door, goals[k], true)
		_check(not path.is_empty() and _flat(path[path.size() - 1], goals[k]) <= 0.6, "no way from the booth to %s" % k)

# (1) a creep in through the gate and a minute crouched along the far row; also upright through the gate.
func _silence() -> void:
	await _fresh()
	_put(Vector3(5.3, 0, 13.6))
	await _wait(3.0)
	_check(_brain.state == "patrol" and _dog.noticed == 0.0, "standing where the raid starts already wakes them: %s" % _brain.state)
	var barks := _dog.barks
	var worst := [INF, INF]   # nearest the dog: metres, and to spare over what it smells
	var sniff := func() -> bool:
		var r := _dog.perceive(_player)
		worst[0] = minf(worst[0], float(r["dist"]))
		worst[1] = minf(worst[1], float(r["dist"]) - float(r["smell_radius"]))
		return false
	await _walk(CREEP, true, false, sniff)
	var t0 := _clock
	var way := 1
	while _clock - t0 < 60.0:
		await _walk([Vector2(28.0 if way > 0 else 0.0, -23.5)], true, false, func() -> bool: return _clock - t0 >= 60.0)
		way = -way
	_check(_states.is_empty() and _watch.seated, "creeping and the far row brought him up: %s" % [_states])
	_check(_dog.barks == barks and worst[1] > 0.0, "the dog noticed a creeping man (%.1f m to spare)" % worst[1])
	print("  creeping in by the gate and 60 s on the far row: nearest the dog %.1f m, %.1f m more than it smells; he stayed in" % worst)
	await _fresh()
	var car := _beside("estate_3")
	_player.set("_crouch_toggle", true)
	_put(car)
	await _wait(1.0)
	var r := _dog.perceive(_player)
	print("  at estate_3 the dog is %.1f m away; it smells %.0f m creeping, %.0f m crouched still, %.0f m upright (crouched still it smells %.1f m here)" % [r["dist"], _dog.cfg["smell"]["crouchMoving"], _dog.cfg["smell"]["stillCrouched"], _dog.cfg["smell"]["standing"], r["smell_radius"]])
	_check(not r["smell"], "crouched at estate_3 and smelled")
	await _fresh()
	_put(Vector3(5.0, 0, 13.0))
	await _walk([Vector2(5.0, 6.0)], false, false, func() -> bool: return _brain.state in ["check", "chase"])
	await _wait(3.0)
	_check(not _states.is_empty(), "walking upright in through the gate goes unnoticed")
	print("  walking upright in through the gate: %s" % [_states])

# (2) the saw: out of the door in time, the window dark, at the car; per car the seconds from the first spark.
func _times() -> void:
	var tool: Dictionary = GameData.load_data("carpark/cut")["tools"][tool_now]
	var noise := float(tool["heard"])
	var cut := float(tool["cutS"])
	var silent: Array = [] if tool_now == "angle_grinder" else FAR
	print("  with the %s:" % tool_now)
	var space := _place.get_world_3d().direct_space_state
	for id: String in AUDIBLE + FAR:
		await _fresh()
		_brain.leave_alone(_player, 1000.0)   # his eyes off me: only the way to the noise is timed
		_dog.leave_alone(_player, 1000.0)
		var car: Node3D = _cars[id]
		var goal := car.to_global(Vector3(float(car.get("_side")) * (float(car.get("_half")) + 0.55), 0, (car.get("_cat") as Vector3).z))
		var over := car.to_global(car.get("_cat"))
		over.y = float(_watch.cfg["cut"]["heardHeightM"])
		var ears := _guard.eye_position()
		var walls := WallCount.count(space, ears, over + Vector3.UP * 0.1, [_guard.get_rid(), _player.get_rid()])
		var margin := Sense.hearing_margin(noise * 100.0, ears.distance_to(over), Sense.hear_threshold(30.0), Sense.wall_muffle(walls))
		await _stand(id)
		car.call("slide_in")
		await _until(func() -> bool: return car.get("state") == "under", 3.0)
		Input.action_press("interact")
		var t0 := _clock
		var out_at := -1.0
		var there_at := -1.0
		var nearest := INF
		while _clock - t0 < 75.0:   # the far row is a long walk at 1 m/s
			await _frame()
			nearest = minf(nearest, _flat(_guard.global_position, goal))
			if out_at < 0.0 and not _watch.seated:
				out_at = _clock - t0
				_check(_guard.model.visible and not _watch.window.visible and _guard.model.is_torch_on(), "%s: the window stays lit" % id)
			if _clock - t0 > (1.0 if id in FAR and tool_now == "angle_grinder" else cut + 0.5):   # far row: one short blip must be enough
				Input.action_release("interact")
			if there_at < 0.0 and not _watch.seated and _flat(_guard.global_position, goal) <= 1.5:
				there_at = _clock - t0
				break
			if _watch.seated and _clock - t0 > cut + 2.0:
				break
		Input.action_release("interact")
		if id in silent:
			_check(_watch.heard == 0 and _watch.seated, "%s: heard from the booth" % id)
			print("  %-8s %4.1f m, walls %d, heard level %.2f: not heard, he stays in" % [id, ears.distance_to(over), walls, margin])
		else:
			var most := float(_watch.cfg["booth"]["comeOutS"]) + 0.5
			_check(_watch.heard > 0 and out_at >= 0.0 and out_at <= most, "%s: out after %.1f s" % [id, out_at])
			_check(there_at > 0.0, "%s: never got to the noise (at %s, nearest %.1f m)" % [id, _guard.global_position, nearest])
			print("  %-8s %4.1f m, walls %d, heard level %.2f: out after %.1f s, there %.1f s after the saw starts" % [id, ears.distance_to(over), walls, margin, out_at, there_at])
		car.call("_release")

# (3) let go half way, get out, hide in the dark half: he comes, looks round, goes home and the window is lit again.
func _hide() -> void:
	await _fresh()
	await _saw("estate_3", 6.0)
	_cars["estate_3"].call("slide_out")
	await _wait(1.0)
	await _walk([Vector2(4.6, -9.0), Vector2(-1.5, -9.0), Vector2(-1.5, -18.0), Vector2(28.0, -18.0), Vector2(40.0, -20.0)], false)
	_player.set("_crouch_toggle", true)
	var home := await _until(func() -> bool: return _watch.seated and _brain.state == "patrol", 90.0)
	_check("check" in _states and not ("chase" in _states), "hiding: %s" % [_states])
	_check(home > 0.0 and _watch.window.visible and not _guard.model.visible, "he did not get back to the booth: %s at %s" % [_brain.state, _guard.global_position])
	_check(_flat(_dog.global_position, _dog.post) < 0.3, "the dog left its peg")
	print("  6 s of saw, then hidden in the east half: %s, back in the booth %.0f s after I was hidden" % [_states, home])

# (4) stay by the car and walk off in front of him: chase, the dog off the chain, the cuffs; also grabbed while lying under.
func _open() -> void:
	await _fresh()
	await _saw("estate_3", 3.0)
	_cars["estate_3"].call("slide_out")
	await _wait(1.0)
	var seen := await _until(func() -> bool: return _brain.state == "chase", 40.0)
	_check(seen >= 0.0, "standing by the car in the lamp light he does not see me: %s" % _brain.state)
	var loose := [false]
	var before := _brain.caught_count
	var watch_dog := func() -> bool:
		loose[0] = loose[0] or _dog.state == "loose"
		return _brain.state == "caught"
	await _walk([Vector2(2.0, -1.0), Vector2(30.0, -1.0)], false, false, watch_dog)
	await _until(func() -> bool: return _player.get_node("Cuffs").cuffed, 20.0)
	_check(loose[0], "the dog was not let off the chain")
	_check(_brain.caught_count == before + 1 and _player.get_node("Cuffs").cuffed, "not cuffed: %s" % [_states])
	var home := await _until(func() -> bool: return _watch.seated and _flat(_dog.global_position, _dog.post) < 0.3, 120.0)
	_check(home >= 0.0, "after the catch: man %s at %s, dog %s at %s" % [_brain.state, _guard.global_position, _dog.state, _dog.global_position])
	print("  stayed: %s, dog loose %s, cuffed; man and dog back at the booth %.0f s later" % [_states, loose[0], home])
	# Sawing on and staying under with him looking: your torch is on down there (catalytic_car.gd), the cover is only half.
	var cut := float(GameData.load_data("carpark/cut")["tools"]["hacksaw"]["cutS"])
	for id: String in AUDIBLE:
		await _fresh()
		await _stand(id)
		var car: Node3D = _cars[id]
		car.call("slide_in")
		await _until(func() -> bool: return car.get("state") == "under", 3.0)
		Input.action_press("interact")
		var t0 := _clock
		var chase := await _until(func() -> bool: return _brain.state == "chase", 40.0)
		await _until(func() -> bool: return _player.get_node("Cuffs").grabbed or _player.get_node("Cuffs").cuffed, 20.0)
		var got := _clock - t0
		var sawn: float = cut * float(car.get("progress"))
		Input.action_release("interact")
		await _wait(0.2)
		_check(chase >= 0.0 and _player.get_node("Cuffs").grabbed, "%s: lying under it with him coming: never seen" % id)
		_check(car.get("state") == "idle" and root.get_camera_3d() == _player.get_node("Head/Camera3D"), "%s: grabbed, but still looking from under the car" % id)
		_check(not _player.is_physics_processing(), "%s: can walk off while he cuffs me" % id)
		await _until(func() -> bool: return _player.get_node("Cuffs").cuffed, 20.0)
		_check(_player.is_physics_processing(), "%s: cannot move after the cuffs" % id)
		print("  sawing on at %-8s and staying: he runs at %.1f s, grabs at %.1f s, %.1f of %.0f s sawn" % [id, chase, got, sawn, cut])

# (5) onto the chain's ground: the dog barks and he comes to look. A sausage takes it only within the chain.
func _chain() -> void:
	await _fresh()
	_check(not _dog.lure(_dog.post + Vector3(-9, 0, 0)) and _dog.state == "heel", "off its chain for a sausage 9 m away")
	_check(_dog.lure(_dog.post + Vector3(0, 0, -3)), "a sausage within the chain is left lying")
	await _fresh()
	_put(Vector3(12.6, 0, -2.0))
	await _walk([Vector2(12.6, 2.6)], false, false, func() -> bool: return _brain.state in ["check", "chase"])
	var barks := _dog.barks
	var woke := await _until(func() -> bool: return _brain.state in ["check", "chase"], 8.0)
	_check(_dog.barks > barks and woke >= 0.0, "walking up to the dog: %d barks, he %s" % [_dog.barks - barks, _brain.state])
	await _until(func() -> bool: return not _watch.seated, 3.0)
	_check(not _watch.seated, "the barking does not bring him out")

# The round: out of the door, along the lit row, back in.
func _round() -> void:
	await _fresh()
	_put(Vector3(5.3, 0, 40.0))
	_watch.next_round = 0.5
	await _until(func() -> bool: return not _watch.seated, 2.0)
	_check(not _watch.seated, "no round")
	var far := [0.0]
	var back := await _until(func() -> bool:
		far[0] = maxf(far[0], _guard.global_position.x)
		return _watch.seated, 120.0)
	_check(back > 20.0 and far[0] > 20.0 and _guard.stuck_count == 0, "round: %.0f s, to x %.1f, stuck %d times" % [back, far[0], _guard.stuck_count])
	print("  his round: %.0f s, out to x %.0f" % [back, far[0]])

# A friend's saw in a joint raid: the host has only his car's flag, where he is and how loud.
func _friend() -> void:
	await _fresh()
	var s := NetGuards.StandIn.new()
	s.placed = true
	s.age = 0.0
	s.stealth_noise = float(GameData.load_data("carpark/cut")["tools"]["hacksaw"]["noise"])
	_place.add_child(s)
	s.global_position = _beside("lot_g")
	s.add_to_group(GuardBrain.STAND_IN_GROUP)
	_brain.leave_alone(s, 100.0)
	_dog.leave_alone(s, 100.0)
	await _wait(1.0)
	_check(_watch.heard == 0, "a loud friend with no car taken is taken for a saw")
	_cars["lot_g"].get("_taken").set("raised", true)
	await _wait(2.0)
	_check(_watch.heard > 0 and not _watch.seated, "a friend's saw goes unheard")
	_cars["lot_g"].get("_taken").set("raised", false)
	# His grinder is known by his noise: the far row is heard too.
	for q: Array in [["hacksaw", false], ["angle_grinder", true]]:
		await _fresh()
		s.stealth_noise = float(GameData.load_data("carpark/cut")["tools"][q[0]]["noise"])
		s.global_position = _beside("lot_n")
		_cars["lot_n"].get("_taken").set("raised", true)
		await _wait(2.0)
		_check((_watch.heard > 0) == q[1], "a friend's %s at lot_n: heard %d" % [q[0], _watch.heard])
		_cars["lot_n"].get("_taken").set("raised", false)
	s.free()

# How far a man passing along the free side sees you lying under a car (his torch on you / off), and only printed.
func _under_car_sight() -> void:
	for id: String in ["lot_g", "estate_3"]:
		var line := "  under %s:" % id
		var sure := {}
		for q: Array in [[false, false], [false, true], [true, false], [true, true]]:
			var torch: bool = q[0]
			var jack: bool = q[1]
			await _fresh()
			if jack:
				root.get_node("GameState").state["tools"].append("jack")
			_brain.leave_alone(_player, 1000.0)
			_dog.leave_alone(_player, 1000.0)
			await _stand(id)
			_cars[id].call("slide_in")
			await _wait(3.5)
			_watch.set_physics_process(false)
			_brain.set_physics_process(false)
			_watch.call("_step_out", _watch.get("_home"))
			_guard.drive_enabled = false
			_guard.stop()
			_guard.model.set_torch(torch)
			var along: Vector3 = (_cars[id] as Node3D).global_basis.z
			var far := [0.0, 0.0]   # sure, half sure
			for way: float in [1.0, -1.0]:
				var d := 24.0
				while d > far[0]:   # from far in: nothing nearer than the sure sight found can change the two maxima
					var at := _player.global_position + along * way * d
					_guard.global_position = at
					var to := _player.global_position - at
					_guard.rotation.y = atan2(-to.x, -to.z)
					_guard.model.look_at_point(_player.global_position + Vector3.UP * 0.65)
					await _wait(0.25)
					_brain.set("_looking", false)
					_brain.set("_sway_t", 0.0)
					var r: Dictionary = _brain.call("_perceive_player", _player)
					if float(r["sight"]) >= 1.0 and bool(r["los"]):
						far[0] = maxf(far[0], d)
					if float(r["sight"]) >= float(_brain.cfg["suspectMargin"]) and bool(r["los"]):
						far[1] = maxf(far[1], d)
					d -= 0.5
			line += "\n    %s, %s: sure to %.1f m, suspicious to %.1f m (cover %.2f, visibility %.0f)" % ["torch on you" if torch else "torch off", "jack" if jack else "no jack", far[0], far[1], _player.stealth.cover, _player.stealth.visibility * 100.0]
			sure["%s%s" % [torch, jack]] = [far[0], far[1]]
			_check(is_equal_approx(_player.stealth.cover, 0.25 if jack else 0.5), "%s: cover %.2f" % [id, _player.stealth.cover])
			if jack:
				_check(float(far[0]) <= float(sure["%sfalse" % torch][0]) * 0.65, "%s: the jack does not shorten his sure sight" % id)
			_cars[id].call("_release")
			_brain.set_physics_process(true)
			_watch.set_physics_process(true)
		print(line)
