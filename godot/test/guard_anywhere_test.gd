# A guard gets anywhere in the real depot 6 without freezing (#1165, GuardPatrol._slide / _next_corner, Depot6Doors for guards).
#   godot --headless --path godot -s res://test/guard_anywhere_test.gd
# (1) Round the spots that once held a guard for good (a garage corner, steps, kerbs, a low doorway, rough slopes, the platform edge,
# the bolted cellar door): short walks and runs between random points. (2) A dozen men between random points of the whole map. All with
# fixed seeds, stepped BY HAND. Nobody may stand still for HELD seconds on his way.
# Prints "GUARD ANYWHERE OK" (exit 0) or "GUARD ANYWHERE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TIMEOUT_MS := 40000
const DT := 1.0 / 60.0
const HELD := 3.0       # shorter than stuckSeconds: he must get on by himself, not be put back on his way
const NEAR := 4.0       # m round a spot
const WALKS := 24       # per spot
const MEN := 12
const ROAM := 60.0      # seconds of game time each
const SPOTS := {"garage corner": Vector3(39.95, 0, 63.5), "power station": Vector3(4.65, 0, 88.35), "station kerb": Vector3(-0.96, 0, -18.3),
	"heat node door": Vector3(90.72, 0, 82.7), "platform edge": Vector3(30, 0, -1.35), "water works steps": Vector3(59.8, 0, 152.8),
	"slope, north": Vector3(-50.1, 0.35, -26.1), "slope, north-west": Vector3(-89.6, 1.2, -23.0), "bolted cellar door": Vector3(-49.4, -2.5, 98.85)}

var _fails: Array[String] = []
var _b: Node
var _rng := RandomNumberGenerator.new()
var _mesh: NavigationMesh
var _verts: PackedVector3Array

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _finish() -> void:
	for f in _fails:
		printerr("GUARD ANYWHERE FAIL: " + f)
	if _fails.is_empty():
		print("GUARD ANYWHERE OK")
	quit(0 if _fails.is_empty() else 1)

func _run() -> void:
	Depot6Guards.dog_chance_override = 0.0
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	var t0 := Time.get_ticks_msec()
	while not _b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	if not _b.guards.done:
		_fails.append("the guards never came")
		_finish()
		return
	for g: GuardPatrol in _b.guards.guards:   # the men of the map stand aside
		g.drive_enabled = false
		g.stop()
		g.get_node("Brain").set_physics_process(false)
	for d in _b.guards.duos:
		d.set_physics_process(false)
	_mesh = _b.nav.nav_mesh
	_verts = _mesh.get_vertices()
	var men: Array[GuardPatrol] = []
	for i in MEN:
		var g := GuardPatrol.create({"id": "T%d" % i}, GameData.load_data("depot6/guards")["tuning"], true)
		g.drive_enabled = false
		root.add_child(g)
		men.append(g)
	await physics_frame
	await physics_frame
	for spot: String in SPOTS:
		_rng.seed = 1165
		var pts := _points(SPOTS[spot])
		if pts.size() < 2:
			_fails.append("%s: no walkable ground" % spot)
			continue
		await _walk("round the " + spot, men, func() -> Vector3: return pts[_rng.randi() % pts.size()], 12.0, ceili(float(WALKS) / MEN), true)
	_rng.seed = 1165
	await _walk("across the map", men, _anywhere, ROAM, 1000, false)
	_finish()

# Everyone from point to point, `rounds` times each or for `secs` seconds; who stands still for HELD seconds is written down.
# anew: each walk starts at a point of its own.
func _walk(what: String, men: Array[GuardPatrol], pick: Callable, secs: float, rounds: int, anew: bool) -> void:
	var on := []
	for g in men:
		on.append({"g": g, "ref": Vector3.ZERO, "still": 0.0, "left": rounds, "from": Vector3.ZERO, "to": Vector3.ZERO})
		g.global_position = (pick.call() as Vector3) + Vector3.UP * 0.05
		g.stop()
	var held := 0
	var steps := int(secs * rounds / DT) if anew else int(secs / DT)
	for k in steps:
		_b.swing_doors._physics_process(DT)
		if k % 30 == 0:
			await physics_frame   # the doors that opened are taken in
		var busy := false
		for e: Dictionary in on:
			var g: GuardPatrol = e["g"]
			if g.get_state() == "hold":
				if e["left"] <= 0:
					continue
				e["left"] -= 1
				if anew:
					g.global_position = (pick.call() as Vector3) + Vector3.UP * 0.05
				g.velocity = Vector3.ZERO
				e["from"] = g.global_position
				e["to"] = pick.call()
				e["ref"] = g.global_position
				e["still"] = 0.0
				g.go_to(e["to"], _rng.randf() < 0.5)
			busy = true
			g.step(DT)
			e["still"] += DT
			if GuardPatrol._flat(g.global_position - e["ref"]).length() > 0.3:
				e["ref"] = g.global_position
				e["still"] = 0.0
			elif e["still"] > HELD:
				held += 1
				_fails.append("%s: held at %.2v on the way from %.2v to %.2v" % [what, g.global_position, e["from"], e["to"]])
				g.stop()
		if not busy:
			break
	print("GUARD ANYWHERE %s: held %d times" % [what, held])

func _anywhere() -> Vector3:
	return _in(_rng.randi() % _mesh.get_polygon_count())

func _in(i: int) -> Vector3:
	var p := _mesh.get_polygon(i)
	return _verts[p[0]].lerp(_verts[p[1]].lerp(_verts[p[2]], _rng.randf()), _rng.randf())

func _points(c: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in _mesh.get_polygon_count():
		for k in 4:
			var q := _in(i)
			if q.distance_to(c) < NEAR:
				out.append(q)
	return out
