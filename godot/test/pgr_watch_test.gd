# Who is about on the collective farm (#858, scripts/pgr/pgr_watch.gd, data/pgr/guards.json) on the real place, the real player
# walked with the keys: creeping into cowshed A and looting wakes nobody; a run brings the nearest dog; a thrown stone takes a
# dog away; it bites, gives up and goes home; the watchman is not there until his time, does his round to every door and hears
# long barking; a friend's copy of them all follows the host's; caught, you are cuffed at the gate, rub free, take your bag from the crate by the office and ride home; no dog
# goes into the pit. Prints the table of the buildings (kg, seconds, nearest lair, sensed or not).
#   godot --headless --path godot --fixed-fps 60 -s res://test/pgr_watch_test.gd        prints "PGR WATCH OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Farm := preload("res://scripts/pgr/pgr_farm.gd")
const Throwing := preload("res://scripts/throwing.gd")
const NetScript := preload("res://scripts/net.gd")
const Watch := preload("res://scripts/pgr/pgr_watch.gd")
const BAG := ["medal", "milk_can"]
# The door of each building the watchman passes on his round, plan [x, n].
const DOORS := {"workshop, big door": [13.0, 45.2], "workshop, side door": [19.0, 50.5], "cowshed A, west": [34.2, 52.0], "cowshed A, east": [80.8, 52.0],
	"cowshed B, west": [34.2, 72.0], "cowshed B, open end": [80.8, 72.0]}

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D
var _watch: Node
var _gs: Node
var _cuffs: Node
var _cfg: Dictionary

# A man to smell, without a body: what DogBrain.perceive reads.
class Probe extends Node3D:
	var stealth_noise := 0.0
	var stealth_stance := "crouch"
	var stealth_move := "walk"

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	seed(858)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _frame() -> void:
	await physics_frame
	await process_frame

func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await _frame()

# Waits until `done` says yes; the seconds it took, or -1 after `most`.
func _until(done: Callable, most: float) -> float:
	for i in int(most * 60.0):
		if done.call():
			return i / 60.0
		await _frame()
	return -1.0

static func _plan(x: float, n: float, y := 0.05) -> Vector3:
	return Vector3(x, y, -n)

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# A fresh night on the farm, past the dogs' first seconds.
func _visit() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Input.action_release("interact")
	if _place != null:
		_place.free()
		await _frame()
	_gs.reset_state()
	_place = (load("res://scenes/places/pgr.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_player = _place.get_node("Player")
	_cuffs = _player.get_node("Cuffs")
	_watch = _place.get_node("Guards")
	_place.get_node("RaidRun").remaining = 100000.0
	await _wait(6.5)

func _put(at: Vector3) -> void:
	_player.global_position = at + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()

func _path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_place.get_world_3d().navigation_map, from, to, true)

static func _length(path: PackedVector3Array) -> float:
	var m := 0.0
	for i in range(1, path.size()):
		m += _flat(path[i - 1], path[i])
	return m

# Walks the real body on the keys, along the walkable mesh to each point. `each` is called every frame.
func _walk(points: Array, crouch: bool, run := false, each := Callable()) -> void:
	_player.set("_crouch_toggle", crouch)
	if run:
		Input.action_press("sprint")
	for goal: Vector3 in points:
		var path := _path(_player.global_position, goal)
		Input.action_press("move_forward")
		for i in range(1, path.size()):
			var p := path[i]
			var frames := 0
			while _flat(_player.global_position, p) > 0.35 and frames < 2400:
				_player.rotation.y = atan2(_player.global_position.x - p.x, _player.global_position.z - p.z)
				await _frame()
				if each.is_valid():
					each.call()
				frames += 1
		_check(_flat(_player.global_position, goal) < 1.0, "cannot walk to %s (at %s)" % [goal, _player.global_position])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(0.1)

# Looks at the point and presses E (holding it `hold` seconds).
func _use(at: Vector3, hold := 0.1) -> String:
	var head := _player.get_node("Head") as Node3D
	var eye := (_player.get_node("Head/Camera3D") as Camera3D).global_position
	var to := at - eye
	_player.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _wait(0.3)
	var aimed: Interactable = _player.get("interactor").aimed
	var prompt := "" if aimed == null else String(aimed.prompt_text)
	Input.action_press("interact")
	await _wait(hold)
	Input.action_release("interact")
	head.rotation.x = 0.0
	return prompt

func _dog(id: String) -> DogBrain:
	var lairs: Array = _cfg["dogs"]["lairs"]
	for i in lairs.size():
		if lairs[i]["id"] == id:
			return _watch.dogs[i]
	return null

func _states() -> Array:
	return _watch.dogs.map(func(d: DogBrain) -> String: return d.state)

func _all_lie() -> bool:
	return _watch.dogs.all(func(d: DogBrain) -> bool: return d.state == "heel" and d.noticed == 0.0)

func _run() -> void:
	_gs = root.get_node("GameState")
	root.get_node("Places").set("autostart", false)
	root.get_node("Places").set("current", "kolkhoz")
	_cfg = GameData.load_data("pgr/guards")
	await _visit()
	_there()
	_table()
	_pit()
	await _case_quiet()
	await _case_run()
	await _case_stone()
	await _case_bite()
	await _case_watchman()
	await _case_barks()
	await _case_caught()
	await _case_two()
	DirAccess.remove_absolute("user://save.json")
	print("PGR WATCH OK" if _bad == 0 else "PGR WATCH FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# Three strays at their lairs, nobody else; every door and lair can be walked to.
func _there() -> void:
	var lairs: Array = _cfg["dogs"]["lairs"]
	_check(_watch.dogs.size() == lairs.size() and _watch.guards.size() == lairs.size() + 1, "%d dogs, %d guard slots" % [_watch.dogs.size(), _watch.guards.size()])
	_check(_watch.brains.is_empty() and not _watch.arrived and not _watch.watchman.model.visible, "the watchman is there at the start")
	var after: Array = _cfg["watchman"]["arriveAfterS"]
	_check(_watch.arrive_in > float(after[0]) - 8.0 and _watch.arrive_in <= float(after[1]), "arrives in %.0f s" % _watch.arrive_in)
	print("  nav mesh: %d polygons, baked in %.0f ms; he arrives in %.0f s" % [_watch.region.navigation_mesh.get_polygon_count(), _watch.bake_ms, _watch.arrive_in + 6.5])
	var from := _plan(20.0, 8.0)
	var goals := {}
	for k: String in DOORS:
		goals[k] = _plan(DOORS[k][0], DOORS[k][1])
	for i in lairs.size():
		goals["lair " + String(lairs[i]["id"])] = _watch.dogs[i].post
		var d: DogBrain = _watch.dogs[i]
		_check(_flat(d.global_position, d.post) < 0.2 and not d.get("_leash").visible, "dog %s not lying at its lair without a lead" % lairs[i]["id"])
		_check(not _watch.guards[i].model.visible, "a lair's handler is drawn")
	goals["office seat"] = _watch.seat
	for p: Dictionary in _cfg["watchman"]["route"]:
		goals["round %.0f,%.0f" % [p["x"], p["n"]]] = _plan(p["x"], p["n"])
	for k: String in goals:
		var path := _path(from, goals[k])
		_check(not path.is_empty() and _flat(path[path.size() - 1], goals[k]) < 0.6, "no way to %s (ends %s)" % [k, "nowhere" if path.is_empty() else str(path[path.size() - 1])])

# ---- the table: what each building holds, how long it takes, how near the dogs lie, and whether they know ------------

func _table() -> void:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var cable: Dictionary = GameData.load_data("cableSpots")["CABLE_SPOTS"]
	var crouch := float(GameData.load_data("player")["PLAYER"]["crouchSpeed"])
	var noise := float(GameData.load_data("stealth")["NOISE"]["crouch"])
	var probe := Probe.new()
	probe.stealth_noise = noise
	_place.add_child(probe)
	var rooms := {}
	for p: Dictionary in GameData.load_data("pgr/loot")["kolkhoz"]:
		var room := String(p["in"])
		if not rooms.has(room):
			rooms[room] = []
		rooms[room].append(p)
	var door := {"cowshed_a": _plan(34.2, 52.0), "cowshed_b": _plan(34.2, 72.0), "workshop": _plan(13.0, 45.2), "transformer": _plan(99.5, 66.0), "yard": _plan(24.0, 42.0)}
	var bike := _plan(17.2, 4.5)
	print("  building      finds     kg   loot s   walk from bike s   nearest lair m   sensed crouch-looting")
	var total_s := 0.0
	for room: String in ["cowshed_a", "cowshed_b", "workshop", "transformer", "yard"]:
		var kg := 0.0
		var secs := 0.0
		var near := INF
		var sensed: Array = []
		var here: Vector3 = door[room]
		var left: Array = (rooms[room] as Array).duplicate()
		while not left.is_empty():   # nearest next, along the mesh
			var best := 0
			var short := INF
			for i in left.size():
				var m := _length(_path(here, Vector3(left[i]["pos"][0], 0.05, left[i]["pos"][2])))
				if m < short:
					short = m
					best = i
			var p: Dictionary = left.pop_at(best)
			var spot := Vector3(p["pos"][0], 0.05, p["pos"][2])
			var w := float(items[p["item"]]["weightKg"])
			kg += w
			secs += short / crouch + 1.0   # a second to find and aim at it
			if p.has("spot"):
				secs += float(cable["tearSeconds"][p["spot"]]) + float(cable["perKg"]) * w
				spot.z += 0.6 if _path(here, spot).is_empty() else 0.0
			# where you stand to take it: the nearest walkable spot
			var stand := NavigationServer3D.map_get_closest_point(_place.get_world_3d().navigation_map, spot)
			here = stand
			probe.global_position = stand
			for i in _watch.dogs.size():
				var d: DogBrain = _watch.dogs[i]
				near = minf(near, _flat(d.post, stand))
				var r := d.perceive(probe)
				if bool(r["smell"]) or bool(r["hear"]):
					sensed.append("%s(%s)" % [p["id"], _cfg["dogs"]["lairs"][i]["id"]])
		total_s += secs
		print("  %-12s %5d  %5.1f   %6.0f   %16.0f   %14.1f   %s" % [room, (rooms[room] as Array).size(), kg, secs, _length(_path(bike, door[room])) / crouch, near,
			"no" if sensed.is_empty() else "yes: " + ", ".join(sensed)])
		if room == "cowshed_a":
			_check(sensed.is_empty(), "cowshed A is sensed: %s" % [sensed])
		elif room in ["cowshed_b", "transformer"]:
			_check(not sensed.is_empty(), "no dog guards %s" % room)
	for pair: Array in [["cowshed_a", "cowshed_b"], ["cowshed_a", "workshop"], ["cowshed_b", "transformer"], ["workshop", "cowshed_b"]]:
		print("  walk crouched %s -> %s: %.0f s" % [pair[0], pair[1], _length(_path(door[pair[0]], door[pair[1]])) / crouch])
	var run: Node = _place.get_node("RaidRun")
	var places_start := 21 * 60.0
	_gs.state["minutes"] = places_start
	var night := 1800.0
	run.set("dawn_deadline", preload("res://scripts/night_gate.gd").dawn_deadline("kolkhoz", float(int(_gs.state["day"])) * 1440.0 + places_start))
	run.set("remaining", 1800.0)
	night = float(run.call("time_left"))
	run.set("remaining", 100000.0)
	run.set("dawn_deadline", -1.0)
	print("  all five, one after another: %.0f s of looting; a night that starts 21:00 lasts %.0f s; bag %.0f kg (bicycle)" % [total_s, night, _gs.bag_capacity()])
	probe.free()

func _pit() -> void:
	var pit := Farm.pit_rect()
	var nm: NavigationMesh = _watch.region.navigation_mesh
	var verts := nm.get_vertices()
	var inside := 0
	for i in nm.get_polygon_count():
		var c := Vector3.ZERO
		var poly := nm.get_polygon(i)
		for k in poly:
			c += verts[k] / float(poly.size())
		if pit.has_point(Vector2(c.x, c.z)):
			inside += 1
	_check(inside == 0, "%d walkable pieces inside the pit" % inside)
	var mid := Vector3(pit.get_center().x, -1.2, pit.get_center().y)
	for p: Vector3 in _path(_plan(13.0, 44.0), mid):
		_check(not pit.has_point(Vector2(p.x, p.z)), "a path goes into the pit at %s" % p)

# (1) creeping into cowshed A and looting for 90 s wakes no dog
func _case_quiet() -> void:
	await _visit()
	var woke := []
	var each := func() -> void:
		if woke.is_empty() and not _all_lie():
			woke.append("%s at %s" % [_states(), _player.global_position])
	var frames0 := Engine.get_physics_frames()
	_put(_plan(19.0, 8.0))
	await _walk([_plan(20.0, 41.0), _plan(33.6, 52.0), _plan(36.6, 51.5), _plan(37.6, 48.3)], true, false, each)
	var took := 0
	var spots := {}
	for n in _place.get_node("Loot").get_children():
		spots[String(n.spot_id)] = n
	var t0 := Engine.get_physics_frames()
	var round_ := ["ax9", "a1", "ax12", "ax1", "ax2", "ax3", "ax4", "ax5"]
	for id: String in round_:
		var n: Node3D = spots[id]
		var at := n.global_position
		if _flat(_player.global_position, at) > 1.8:
			await _walk([at + Vector3(0, 0, -0.9 if at.z > -52.0 else 0.9)], true, false, each)
		_gs.state["bag"] = []
		var area: Area3D = n.find_children("*", "Area3D", false, false)[0]
		await _use((area.get_child(0) as Node3D).global_position)
		took += 1 if _gs.is_picked("kolkhoz", id) else 0
	while (Engine.get_physics_frames() - t0) < 90 * 60:
		await _frame()
		each.call()
	_check(took >= 6, "took only %d of %d in cowshed A" % [took, round_.size()])
	_check(woke.is_empty(), "a dog stirred while creeping in cowshed A: %s" % [woke])
	print("  quiet: %.0f s from the bike, 90 s in cowshed A, %d finds taken, dogs %s" % [(t0 - frames0) / 60.0, took, _states()])

# (2) a run across the yard: the nearest dog barks and comes; the others only if they sense it themselves
func _case_run() -> void:
	await _visit()
	_put(_plan(30.0, 44.0))
	var dog := _dog("warsztat")
	_player.rotation.y = 0.0   # north
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var loose := await _until(func() -> bool: return dog.state == "loose" or _player.global_position.z < -64.0, 8.0)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	if dog.state != "loose":
		loose = await _until(func() -> bool: return dog.state == "loose", 8.0)
	_check(dog.state == "loose" and dog.barks > 0, "the run did not bring the near dog (%s, %d barks)" % [dog.state, dog.barks])
	for d: DogBrain in _watch.dogs:
		if d != dog:
			_check(d.state == "heel" and d.barks == 0, "a far dog came too: %s" % [_states()])
	print("  run: the workshop's dog %s, %d barks, the others %s" % [dog.state, dog.barks, _states()])

# (3) a stone 15 m from a dog: it goes to see, and you pass behind it unsensed
func _case_stone() -> void:
	await _visit()
	var dog := _dog("trafo")
	var post := dog.post
	_put(_plan(84.0, 62.0))
	var land := post + Vector3(-15.0, 0.0, 0.0)   # west of its lair, 15 m
	_check(Throwing.make_noise(self, land, 0.6) >= 1, "nobody heard the stone")
	await _wait(0.2)
	_check(dog.state == "sausage" and _flat(dog.lure_pos, land) < 0.1, "the dog did not get up for the stone (%s)" % dog.state)
	var there := await _until(func() -> bool: return _flat(dog.global_position, land) < 1.0, 8.0)
	_check(there >= 0.0, "it did not reach the stone (%.1f m short)" % _flat(dog.global_position, land))
	var away := _flat(dog.global_position, post)
	var smelt := [false]
	await _walk([_plan(100.5, 65.0)], true, false, func() -> void:
		if dog.noticed > 0.0 or dog.barks > 0 or dog.state in ["alert", "bark", "loose"]:
			smelt[0] = true)
	var gap := _flat(_player.global_position, dog.global_position)
	_check(not smelt[0], "sensed while passing behind it (%s, %.1f m)" % [dog.state, gap])
	var home := await _until(func() -> bool: return dog.state == "heel", 25.0)
	_check(home >= 0.0 and _flat(dog.global_position, post) < 0.6, "it did not go home (%s, %.1f m)" % [dog.state, _flat(dog.global_position, post)])
	print("  stone: heard 15 m away, dog went %.1f m from its lair, you crept to the transformer %.1f m behind it, unsensed" % [away, gap])
	Throwing.make_noise(self, land, 0.6)   # a second pebble straight away is not worth getting up for
	await _wait(0.3)
	_check(dog.state == "heel", "it gets up for every pebble (%s)" % dog.state)
	# a man at its nose, while it is at a stone
	await _visit()
	dog = _dog("trafo")
	_put(_plan(98.5 - 15.0, 67.0 - 2.0))
	Throwing.make_noise(self, land, 0.6)
	await _wait(0.5)
	_put(land + Vector3(-1.0, 0, -6.0))
	await _until(func() -> bool: return _flat(dog.global_position, land) < 1.0, 8.0)
	_put(dog.global_position + Vector3(0.0, 0, 2.0))
	var at_it := await _until(func() -> bool: return dog.state == "loose", 2.0)
	_check(at_it >= 0.0, "2 m from a dog at a stone and it does not smell you (%s)" % dog.state)

# (4) it catches you, bites as on the depot, gives up by its own rule and goes home
func _case_bite() -> void:
	await _visit()
	var dog := _dog("warsztat")
	_put(_plan(22.0, 58.0))
	var loose := await _until(func() -> bool: return dog.state == "loose", 10.0)
	var got := await _until(func() -> bool: return dog.bites > 0, 10.0)
	_check(loose >= 0.0 and got >= 0.0, "it did not come and bite (%s, %d bites)" % [dog.state, dog.bites])
	var bites_at := dog.bites
	_put(_plan(70.0, 20.0))   # gone: out of sight and out of nose
	var back := await _until(func() -> bool: return dog.state == "return", 20.0)
	var home := await _until(func() -> bool: return dog.state == "heel" and _flat(dog.global_position, dog.post) < 0.6, 30.0)
	_check(back >= 0.0 and home >= 0.0, "it did not give up and go home (%s, %.1f m)" % [dog.state, _flat(dog.global_position, dog.post)])
	print("  bite: loose after %.1f s, first bite %.1f s later, %d bite(s); gave up %.1f s after you were gone, home %.1f s later" % [loose, got, bites_at, back, home])

# (5) absent until his time, then in from the road, his round past every door, the office
func _case_watchman() -> void:
	await _visit()
	_put(_plan(70.0, 12.0))
	for d: DogBrain in _watch.dogs:
		d.leave_alone(_player, 10000.0)
	await _wait(3.0)
	_check(not _watch.arrived and _watch.brains.is_empty(), "he is early")
	_watch.arrive_in = 2.0
	await _wait(1.8)
	_check(not _watch.arrived, "he is early (2)")
	await _wait(0.6)
	_check(_watch.arrived and _watch.brains.size() == 1, "he did not arrive")
	var man: GuardPatrol = _watch.watchman
	_check(man.model.visible and man.model.is_torch_on() and man.global_position.z > -10.0, "not walking in from the road with a torch: %s" % man.global_position)
	_check(is_equal_approx(man.run_speed, 4.6), "run speed %.1f" % man.run_speed)
	var brain: GuardBrain = _watch.brains[0]
	brain.leave_alone(_player, 10000.0)
	var near := {}
	for k: String in DOORS:
		near[k] = INF
	var t := 0.0
	while not _watch.seated and t < 600.0:
		for k: String in DOORS:
			near[k] = minf(near[k], _flat(man.global_position, _plan(DOORS[k][0], DOORS[k][1])))
		await _frame()
		t += 1.0 / 60.0
	_check(_watch.seated, "he never sat down (at %s, %s)" % [man.global_position, brain.state])
	for k: String in near:
		_check(near[k] < 1.8, "he never came to %s (nearest %.1f m)" % [k, near[k]])
	_check(man.stuck_count == 0, "stuck %d times" % man.stuck_count)
	_check(float(brain.cfg["viewDistance"]) == float(_cfg["watchman"]["sit"]["viewDistance"]), "his eyes in the chair are not the chair's")
	print("  watchman: round and into the office in %.0f s, doors within %s" % [t, near.values().map(func(v: float) -> float: return snappedf(v, 0.1))])
	_watch.next_round = 1.0
	await _wait(3.0)
	_check(not _watch.seated and man.global_position.distance_to(_watch.seat) > 0.5, "he does not go out again")
	_check(float(brain.cfg["viewDistance"]) > float(_cfg["watchman"]["sit"]["viewDistance"]), "still the chair's eyes on his feet")

# (6) a dog that keeps barking brings him, from across the farm
func _case_barks() -> void:
	await _visit()
	_put(_plan(70.0, 12.0))
	_watch.arrive_in = 0.0
	await _wait(0.2)
	var man: GuardPatrol = _watch.watchman
	var brain: GuardBrain = _watch.brains[0]
	for d: DogBrain in _watch.dogs:
		d.leave_alone(_player, 10000.0)
	brain.leave_alone(_player, 10000.0)
	_watch.call("_sit")
	man.global_position = _watch.seat
	_watch.next_round = 1000.0
	await _wait(9.0)   # past his arrivalGrace
	var dog := _dog("trafo")
	var far := _flat(man.global_position, dog.post)
	dog.peace.clear()
	_put(dog.post + Vector3(-2.5, 0, 0))
	await _until(func() -> bool: return dog.state == "bark" or dog.state == "loose", 6.0)
	await _wait(2.0)
	_check(brain.state == "patrol" and _watch.seated, "two seconds of barking %.0f m away already move him (%s)" % [far, brain.state])
	# keep it barking (a man it cannot reach would do the same)
	var t := 0.0
	while brain.state == "patrol" and t < 12.0:
		_put(dog.global_position + Vector3(-2.5, 0, 0))
		await _frame()
		t += 1.0 / 60.0
	_put(_plan(70.0, 12.0))
	_check(brain.state == "check", "long barking %.0f m away does not bring him (%s)" % [far, brain.state])
	await _wait(12.0)
	# the way out of the office first leads away from the dog: measure along the mesh
	var left := _length(_path(man.global_position, dog.post))
	var whole := _length(_path(_watch.seat, dog.post))
	_check(left < whole - 8.0, "he did not set off toward it (%.0f m of way left, of %.0f; %s at %s)" % [left, whole, brain.state, man.global_position])
	print("  barks: from %.0f m, he got up after %.1f s more of it; 12 s later %.0f of %.0f m of way left" % [far, t, left, whole])

# (7) caught: cuffed just inside the gate, the bag in the crate by the office, rub free, take it, ride home
func _case_caught() -> void:
	await _visit()
	var data := GameData.load_data("pgr/caught")
	for d: DogBrain in _watch.dogs:
		d.leave_alone(_player, 10000.0)
	for id: String in BAG:
		_check(_gs.bag_add(id), "cannot put %s in the bag" % id)
	_put(_plan(20.0, 16.0))
	_watch.arrive_in = 0.0
	await _wait(0.2)
	var brain: GuardBrain = _watch.brains[0]
	var got := await _until(func() -> bool: return _cuffs.cuffed, 90.0)
	_check(got >= 0.0, "standing inside the gate: not caught (%s)" % brain.state)
	await _wait(0.3)
	var at := Vector3(data["at"][0], 0, data["at"][1])
	var crate: Node3D = _place.get_node("CuffProps").crate_node()
	var edge: Node3D = _place.get_node("CuffProps").edge_node(0)
	_check(_flat(_player.global_position, at) < 0.3, "not left at the gate spot: %s" % _player.global_position)
	_check((_gs.state["bag"] as Array).is_empty() and (_gs.state["confiscated"] as Dictionary).get("kolkhoz", []) == BAG, "crate holds %s, bag %s" % [_gs.state["confiscated"], _gs.state["bag"]])
	brain.leave_alone(_player, 10000.0)   # whether it can be done under his nose is for play; here: that it can be done
	var to_edge := _flat(at, edge.global_position)
	await _walk([edge.global_position + Vector3(0.9, 0, 0)], false)
	var prompt := await _use(edge.global_position + Vector3.UP * 0.35)
	var rub: Node = _cuffs.get("rubbing")
	_check(rub != null, "E at the edge does not start rubbing (aimed: '%s')" % prompt)
	if rub == null:
		return
	rub.set_process(false)
	var c: Dictionary = GameData.load_data("cuffing")["RUB"]
	for i in int(c["strokes"]):
		var b: float = rub.call("beat")
		var next := (floorf(rub.get("time") / b) + 0.5) * b
		while next <= rub.get("time") + 0.001:
			next += b
		rub.call("step", next - rub.get("time"))
		rub.call("press", -1 if i % 2 == 0 else 1)
	_check(not _cuffs.cuffed, "%d strokes do not take the cuffs off" % int(c["strokes"]))
	await _wait(0.5)
	await _walk([crate.global_position + Vector3(-1.0, 0, 0)], false)
	prompt = await _use(crate.global_position + Vector3.UP * 0.35)
	_check(_gs.state["bag"] == BAG, "bag after the crate: %s (aimed: '%s')" % [_gs.state["bag"], prompt])
	var door: Node3D = _place.get_node("BikeDoor")
	await _walk([_plan(17.2, 6.0)], false)
	prompt = await _use(door.global_position)
	await _until(func() -> bool: return bool(_place.get_node("RaidRun").get("_leaving")), 1.5)
	_check(bool(_place.get_node("RaidRun").get("_leaving")), "cannot leave by the bicycle (aimed: '%s')" % prompt)
	_check(_gs.state["bag"] == BAG, "left without the bag")
	print("  caught after %.1f s; left at the gate, edge %.0f m, crate %.0f m from there; rubbed free, bag back, rode off" % [got, to_edge, _flat(at, crate.global_position)])

# (8) a joint raid: the friend's farm shows the host's dogs and, once he is there, the host's watchman (net_guards.gd)
func _case_two() -> void:
	_place.free()
	_place = null
	await _frame()
	var h := _side("H")
	var g := _side("G")
	var port := int(GameData.load_data("net")["NET"]["port"]) + 59
	_check(h.host("Janek", port) == OK, "host() failed")
	g.join("127.0.0.1:%d" % port, "Ola")
	var joined := await _until(func() -> bool: return h.players.size() == 2 and g.players.size() == 2, 5.0)
	_check(joined >= 0.0, "room did not fill")
	for n: Node in [h, g]:
		n.raid.raid_place = "kolkhoz"
	var mine := _farm(h, true)
	var theirs := _farm(g, false)
	var got := await _until(func() -> bool: return theirs.dogs.size() == 3, 3.0)
	_check(got >= 0.0, "the friend has %d dogs" % theirs.dogs.size())
	_check(theirs.brains.is_empty() and theirs.guards.size() == 4 and theirs.guards.all(func(m: GuardPatrol) -> bool: return m.get_node_or_null("Brain") == null and not m.model.visible),
		"the friend's side thinks, or draws somebody who is not there")
	await _wait(0.3)
	for i in 3:
		var a: DogBrain = mine.dogs[i]
		var b: DogBrain = theirs.guards[i].get_node_or_null("Dog")
		_check(b != null and b.stray and not b.get("_leash").visible and not b.is_physics_processing() and b.global_position.distance_to(a.global_position) < 0.3,
			"the friend's dog %d is not the host's" % i)
	mine.arrive_in = 0.0
	mine.dogs[0].lure(mine.dogs[0].post + Vector3(-6.0, 0, 0))
	await _wait(3.0)
	var man: GuardPatrol = theirs.watchman
	_check(man.model.visible and man.model.is_torch_on() and man.global_position.distance_to(mine.watchman.global_position) < 0.6, "the friend does not see the watchman walk in: %s / %s" % [man.global_position, mine.watchman.global_position])
	var apart: float = theirs.dogs[0].global_position.distance_to(mine.dogs[0].global_position)
	_check(apart < 0.6 and theirs.guards[0].get_node("Dog").state == mine.dogs[0].state, "a running dog is %.1f m off on the friend's side" % apart)
	print("  joint raid: the friend has %d dogs and the watchman, %.2f m and %.2f m off the host's" % [theirs.dogs.size(), apart, man.global_position.distance_to(mine.watchman.global_position)])
	for n: Node in [g, h]:
		n.leave()

func _side(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

# The watch alone: the host's on a bare floor (its own walkable mesh), the friend's with nothing under it (he thinks nothing).
func _farm(net: Node, floored: bool) -> Node:
	var ground := Node3D.new()
	net.get_parent().add_child(ground)
	if floored:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(110, 1, 80)
		cs.shape = box
		body.add_child(cs)
		body.position = Vector3(55, -0.45, -40)
		ground.add_child(body)
	var w := Watch.new()
	w.net_guards = net.guards_sync
	w.start(ground)
	return w
