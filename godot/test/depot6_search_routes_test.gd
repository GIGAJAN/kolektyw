# Depot 6 at alertness level 3 (#1131) in the REAL depot, on its walkable mesh: for a trace in four corners of the map the two
# searchers walk from wherever they are to the rounds nearest to it, and after the quiet each is back on his own.
#   godot --headless --path godot -s res://test/depot6_search_routes_test.gd
# Prints "SEARCH ROUTES OK" (exit 0) or "SEARCH ROUTES FAIL: <reason>" (exit 1).
extends SceneTree

const DT := 1.0 / 60.0   # the physics step: move_and_slide moves him by that, whatever step() is told
const WALK_S := 240.0   # s: across the whole map and round the halls at Kaban's pace
const TRACES := {"dworzec": Vector3(0, 0, -24), "cmentarzysko": Vector3(66, 0, 107), "odlewnia": Vector3(-35, 0, 142), "podworze": Vector3(13, 0, 46)}

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	Depot6Guards.dog_chance_override = 0.0
	Depot6Guards.place_seed = 1131
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	var t0 := Time.get_ticks_msec()
	while not b.guards.done and Time.get_ticks_msec() - t0 < 40000:
		await physics_frame
	Depot6Guards.place_seed = -1
	Depot6Guards.dog_chance_override = -1.0
	var watch: Depot6Alertness = b.guards.alertness
	if watch == null:
		_fails.append("no alertness in the depot")
	else:
		watch.set_physics_process(false)
		for g: GuardPatrol in b.guards.guards:
			g.drive_enabled = false
			g.set_physics_process(false)
		for br: GuardBrain in b.guards.brains:
			br.set_physics_process(false)
		for d: GuardDuo in b.guards.duos:
			d.set_physics_process(false)
		# No frames pass while they are stepped by hand, so no door would swing open for them (that has its own test): all open.
		for i: int in b.swing_doors.doors.size():
			b.swing_doors.apply(i, 1, true, false, true)
		await physics_frame
		await physics_frame
		for id: String in TRACES:
			_search(b, watch, id, TRACES[id])
	for f in _fails:
		printerr("SEARCH ROUTES FAIL: " + f)
	if _fails.is_empty():
		print("SEARCH ROUTES OK")
	quit(0 if _fails.is_empty() else 1)

func _step(b: Node3D, watch: Depot6Alertness) -> void:
	watch.tick(DT)
	for d: GuardDuo in b.guards.duos:
		d.tick(DT)
	for br: GuardBrain in b.guards.brains:
		br.tick(DT, [])
	for g: GuardPatrol in b.guards.guards:
		g.step(DT)

func _search(b: Node3D, watch: Depot6Alertness, id: String, at: Vector3) -> void:
	var own := {}
	for g: GuardPatrol in b.guards.guards:
		own[g] = g.route
		g.stuck_count = 0
	watch.raise_to(3, at)
	for i in 600:   # the sign first, then the new rounds
		_step(b, watch)
	var sent: Array = watch._own.keys().map(func(br: GuardBrain) -> GuardPatrol: return br.guard)
	if sent.size() != 2:
		_fails.append("%s: %d men sent, not 2" % [id, sent.size()])
	for g: GuardPatrol in sent:
		g.visits.clear()
	var t := 0.0
	var there := {}
	while t < WALK_S and there.size() < sent.size():
		watch.quiet = 0.0   # keep them searching until they are there
		_step(b, watch)
		t += DT
		for g: GuardPatrol in sent:
			if not there.has(g) and not g.visits.is_empty():
				there[g] = t
	for g: GuardPatrol in sent:
		if not there.has(g):
			_fails.append("%s: %s never got to his new round, stands at %s" % [id, g.guard_id, g.global_position])
		if g.stuck_count > 0:
			_fails.append("%s: %s got stuck %d times on the way" % [id, g.guard_id, g.stuck_count])
		print("SEARCH ROUTES %-13s %s there after %.0f s, stuck %d" % [id, g.guard_id, float(there.get(g, -1.0)), g.stuck_count])
	for i in int(100.0 / DT):   # 90 s of quiet, then the effect
		_step(b, watch)
	if watch.level != 2:
		_fails.append("%s: level %d after the quiet, not 2" % [id, watch.level])
	for g: GuardPatrol in own:
		if g.route != own[g]:
			_fails.append("%s: %s did not get his own round back" % [id, g.guard_id])
