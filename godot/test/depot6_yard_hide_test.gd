# Hiding in the old boiler and the tall grass of depot 6 (#1275).
#   godot --headless --path godot -s res://test/depot6_yard_hide_test.gd --fixed-fps 60
# The real player walks into the boiler and out, stands and crouches in the grass and on the slabs; a real guard with his torch looks in.
# Prints the numbers and "YARD HIDE OK" (exit 0) or "YARD HIDE FAIL: <reason>" (exit 1).
extends SceneTree

const Sense := preload("res://scripts/npc/guard_sense.gd")

var _fails: Array[String] = []
var _b: Node3D
var _player: CharacterBody3D
var _hide: Node
var _brain: Node

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	Depot6Doors.start_open = true
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

# Walks straight to `to` on the ground.
func _walk(to: Vector3) -> void:
	Input.action_press("move_forward")
	for i in 600:
		var d := Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z)
		if d.length() < 0.15:
			break
		_player.rotation.y = atan2(-d.x, -d.y)
		await physics_frame
	Input.action_release("move_forward")
	await _ticks(30)
	var end := _player.global_position
	_check(Vector2(end.x - to.x, end.z - to.z).length() < 0.5, "did not get to %s, stopped at %s" % [to, end])

func _crouch(on: bool) -> void:
	_player.set("_crouch_toggle", on)
	await _ticks(30)

func _row(what: String, want: float) -> float:
	var s: Node = _player.get("stealth")
	print("  %-34s cover %.2f  light %3d  visibility %3d  noise %3d" % [what, s.cover, roundi(s.light * 100), roundi(s.visibility * 100), roundi(s.noise * 100)])
	_check(absf(s.cover - want) < 0.01, "%s: cover %.2f, wanted %.2f" % [what, s.cover, want])
	return s.visibility

# The guard stands `at`, looks at the player, torch on: {margin, seconds to be sure (-1 = never)}.
func _look(at: Vector3) -> Dictionary:
	var g: Node3D = _brain.guard
	var d := _player.global_position - at
	g.global_position = at
	g.rotation.y = atan2(-d.x, -d.z)
	await _ticks(2)
	_brain.set("_sway_t", 0.0)
	var r: Dictionary = _brain.call("_perceive_player", _player)
	var f := Sense.fill_factor(float(r["sight"]))
	g.global_position = Vector3(60.0, 0.0, 80.0)   # away, or his torch stays on you for the next reading
	return {"margin": float(r["sight"]), "dist": float(r["dist"]), "sec": float(_brain.cfg["reactionDelay"]) / f if f > 0.0 else -1.0}

func _guard_row(what: String, at: Vector3) -> Dictionary:
	var hidden := await _look(at)
	_hide.process_mode = Node.PROCESS_MODE_DISABLED
	_player.get("stealth").cover = 1.0
	await _ticks(20)
	var open := await _look(at)
	_hide.process_mode = Node.PROCESS_MODE_INHERIT
	await _ticks(20)
	print("  guard with torch, %s, %.1f m: seen x%.2f (sure in %.1f s), without the hiding x%.2f (%.1f s)" % [what, hidden["dist"], hidden["margin"], hidden["sec"], open["margin"], open["sec"]])
	_check(float(hidden["margin"]) < float(open["margin"]), "%s: hiding does not slow the guard" % what)
	return hidden

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	await _ticks(3)
	_player = _b.get_node("Player") as CharacterBody3D
	var nav: Depot6Nav = _b.nav
	if not nav.ready_ok:
		await nav.nav_ready
	await _ticks(10)
	_b.guards.process_mode = Node.PROCESS_MODE_DISABLED
	_brain = _b.guards.brains[0]
	for n in _b.get_children():
		if n is Depot6YardHide:
			_hide = n
	if _hide == null or _brain == null:
		_check(false, "no hide node or no guard in the depot")
		return _end()
	var b: Dictionary = Depot6Works.data()["BOILER"]
	var x := float(b["x"])
	var mouth := Vector3(x, 0.05, float(b["z"][1]) + 1.2)
	var deep := Vector3(x, 0.05, float(b["z"][0]) + 0.8)

	(_player.get_node("Head/Camera3D/Flashlight") as Light3D).visible = false   # it starts the raid on
	_brain.guard.global_position = Vector3(60.0, 0.0, 80.0)
	_player.global_position = mouth
	await _ticks(20)
	_row("before the boiler, standing", 1.0)
	await _walk(deep)
	_row("deep in the boiler, standing", 0.3)
	await _guard_row("you standing deep", mouth)
	await _crouch(true)
	_row("deep in the boiler, crouched", 0.3)
	var close := await _guard_row("you crouched deep", Vector3(x, 0.0, float(b["z"][1]) + 0.3))
	_check(float(close["margin"]) >= 1.0, "a torch at the open end must still find you")
	var lamp := _player.get_node("Head/Camera3D/Flashlight") as Light3D
	lamp.visible = true
	await _ticks(20)
	_check(_row("deep, your torch on", 1.0) > 0.9, "own torch must give you away")
	lamp.visible = false
	_player.get("stealth").cover = 0.5   # somebody else's (lying under a car)
	await _ticks(10)
	_check(_player.get("stealth").cover == 0.5, "another user's cover was overwritten")
	_player.get("stealth").cover = 1.0
	await _crouch(false)
	await _walk(mouth)
	_row("out of the boiler", 1.0)

	var slab := Vector3(-20.9, 0.05, 95.0)
	var grass := Vector3(-18.5, 0.05, 97.0)
	_player.global_position = slab
	await _crouch(true)
	var v_slab := _row("on the slabs, crouched", 1.0)
	await _walk(grass)
	var v_low := _row("in the grass, crouched", 0.4)
	await _guard_row("you crouched in grass", Vector3(-20.9, 0.0, 93.0))
	await _guard_row("you crouched in grass", Vector3(-20.7, 0.0, 87.5))
	await _crouch(false)
	var v_up := _row("in the grass, standing", 1.0)
	_check(v_low < v_up and v_low < v_slab * 1.01 + 0.2, "grass should hide a crouched man")
	await _crouch(true)
	await _walk(slab)
	_row("back on the slabs, crouched", 1.0)

	# The brightest spot under the weak lamp by the boiler house's side door.
	await _crouch(false)
	var best := Vector3.ZERO
	var top := -1.0
	for px: float in [-14.5, -15.0, -15.5, -16.0, -16.5, -17.0, -18.0]:
		for pz: float in [94.75, 95.5, 96.0, 96.5]:
			_player.global_position = Vector3(px, 0.05, pz)
			_player.velocity = Vector3.ZERO
			await _ticks(12)
			if _player.get("stealth").light > top:
				top = _player.get("stealth").light
				best = _player.global_position
	_player.global_position = best
	await _ticks(20)
	print("  brightest by the side door at %s" % best)
	_row("lamp pool, standing still", 1.0)
	await _crouch(true)
	_row("lamp pool, crouched still", Depot6YardHide.cover_at(_player.global_position, true))
	_end()

func _end() -> void:
	if _fails.is_empty():
		print("YARD HIDE OK")
		quit(0)
		return
	for f in _fails:
		print("YARD HIDE FAIL: %s" % f)
	quit(1)
