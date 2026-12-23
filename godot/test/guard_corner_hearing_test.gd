# Headless test of the guards hearing round a corner through an open doorway (#1024, scripts/wall_count.gd round_corner,
# shared with the player's muffle.gd; data/guard_brain.json "cornerHearing"). Two rooms and a wall with one doorway, a
# SwingDoor in it, a real guard brain and dog in one room, the noise in the other:
#   (a) clear line: heard as before; (b) round the corner, door open: the corner factor (on main it was not heard);
#   (c) door shut: not heard; (d) solid wall, no doorway: not heard; the dog and footsteps follow the same; the player's
#   muffling puts the same four cases on Room / Corner / Wall1 / Wall1.
# (e) depot 6: for 200 random pairs of points the guard's rule and the player's give the same class (clear, one wall,
#     two walls, corner), and what 120 noise checks a second (6 guards x 20 noises) cost.
#   godot --headless --path godot -s res://test/guard_corner_hearing_test.gd
# Prints "GUARD CORNER OK" (exit 0) or "GUARD CORNER FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const WallCount := preload("res://scripts/wall_count.gd")

const LOUD := 0.45   # a noise 6 m off: enough round a corner, too little through a wall
const NOISE_AT := Vector3(3, 0, -3)
const GUARD_AT := Vector3(3, 0, 3)

class FakePlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"

var _bad := false
var _world: Node3D
var _guard: GuardPatrol
var _brain: GuardBrain

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	create_timer(150.0).timeout.connect(func() -> void:
		print("GUARD CORNER FAIL: timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_bad = true
		print("GUARD CORNER FAIL: ", why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await _rooms()
	await _depot()
	if not _bad:
		print("GUARD CORNER OK")
	quit(1 if _bad else 0)

# ---- the built rooms ------------------------------------------------------------------------------------------

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_world.add_child(body)
	return body

func _new_guard() -> void:
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 5.4, "start": 0,
		"route": [{"x": GUARD_AT.x, "z": GUARD_AT.z, "pause_s": 1000.0, "look_yaw": 0}]}
	_guard = GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	_world.add_child(_guard)
	_guard.drive_enabled = false
	_brain = GuardBrain.attach(_guard)
	_brain.set_physics_process(false)
	_brain.cfg["arrivalGrace"] = 0.0

# Did he turn to the noise? The brain is put back as it was for the next case.
func _hears(at: Vector3) -> bool:
	_brain.state = "patrol"
	return _brain.hear_point(at, LOUD)

func _margin(muffle: float) -> float:
	var ears := _guard.eye_position()
	return Sense.hearing_margin(LOUD * 100.0, ears.distance_to(NOISE_AT), Sense.hear_threshold(float(_brain.cfg["hearRunning"])), muffle)

# The player's bus for the same sound, heard from where the guard's ears are.
func _bus(at: Vector3) -> StringName:
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.position = at
	_world.add_child(p)
	Acoustics.muffle(p)
	var bus := p.bus
	p.free()
	return bus

func _rooms() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	_box(Vector3(-5.5, 1.5, 0), Vector3(10, 3, 0.3))
	_box(Vector3(5.5, 1.5, 0), Vector3(10, 3, 0.3))
	var door := SwingDoor.new()
	door.setup("x", -0.5, 0.5, 0.0, 0.0, 2.6, "steel", false, 60.0)
	_world.add_child(door)
	_new_guard()
	var echo := Acoustics.new()
	_world.add_child(echo)
	var camera := Camera3D.new()
	_world.add_child(camera)
	camera.make_current()
	await _ticks(3)
	var dog := DogBrain.attach(_guard)
	dog.set_physics_process(false)
	await _ticks(3)
	camera.global_position = _guard.eye_position()
	var corner := float(_brain.cfg["cornerHearing"])
	var wall := Sense.wall_muffle(1)
	var db: float = GameData.load_data("acoustics")["GODOT"]["muffle"]["corner"]["db"]
	_check(absf(linear_to_db(corner) - db) < 0.1, "cornerHearing %.2f is %.2f dB, the player's corner %.1f dB" % [corner, linear_to_db(corner), db])
	_check(_margin(wall) < 1.0 and _margin(corner) >= 1.0, "the test noise does not tell the two factors apart")

	var player := FakePlayer.new()
	player.add_to_group("player")
	_world.add_child(player)
	player.global_position = NOISE_AT
	player.stealth_noise = LOUD

	# (a) the same distance with a clear line
	var clear := Vector3(-3, 0, 3)
	_check(_hears(clear) and _bus(clear) == &"Room", "(a) a clear line: not heard, or not on Room")

	# (b) round the corner, door open
	door.set_want(1, true, true)
	await _ticks(2)
	_check(_hears(NOISE_AT), "(b) door open: the guard did not hear round the corner")
	_check(_bus(NOISE_AT) == &"Corner", "(b) door open: the player has no Corner")
	var walls: int = _brain.call("_walls", _guard.eye_position(), NOISE_AT + Vector3.UP * 0.1, null)
	print("(b) round the corner, door open: margin %.2f on main (%d wall) -> %.2f now (1 = heard)" % [_margin(Sense.wall_muffle(walls)), walls, _margin(corner)])
	var steps: Dictionary = _brain.call("_perceive_player", player)
	_check(is_equal_approx(float(steps["inputs"]["muffle"]), corner), "(b) footsteps: muffle %s" % steps["inputs"]["muffle"])
	var sniff: Dictionary = dog.perceive(player, true)
	var dog_need := float(sniff["need"])

	# (c) the same spot, door shut
	door.set_want(0, true, true)
	await _ticks(2)
	_check(not _hears(NOISE_AT), "(c) door shut: the guard heard")
	_check(_bus(NOISE_AT) == &"Wall1", "(c) door shut: the player is not on Wall1")
	steps = _brain.call("_perceive_player", player)
	_check(is_equal_approx(float(steps["inputs"]["muffle"]), wall), "(c) footsteps through a shut door: muffle %s" % steps["inputs"]["muffle"])
	sniff = dog.perceive(player, true)
	_check(absf(float(sniff["need"]) / dog_need - corner / wall) < 0.01, "(c) the dog's ears: need %.1f shut, %.1f open" % [sniff["need"], dog_need])
	print("the dog needs noise %.1f round the open door, %.1f with it shut" % [dog_need, sniff["need"]])

	# (d) a solid wall, no doorway
	door.free()
	_box(Vector3(0, 1.5, 0), Vector3(1, 3, 0.3))
	await _ticks(2)
	_check(not _hears(NOISE_AT), "(d) no doorway: the guard heard")
	_check(_bus(NOISE_AT) == &"Wall1", "(d) no doorway: the player is not on Wall1")

	player.remove_from_group("player")
	_world.free()
	await _ticks(2)

# ---- depot 6 --------------------------------------------------------------------------------------------------

func _inside(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = 1
	return not space.intersect_point(q).is_empty()

func _depot() -> void:
	root.get_node("Places").set("autostart", false)
	var depot := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(depot)
	current_scene = depot
	await _ticks(5)
	_brain = null
	for n in depot.find_children("*", "", true, false):
		if n is GuardBrain:
			_brain = n
			break
	_check(_brain != null, "no guard brain in depot 6")
	if _brain == null:
		return
	for n in depot.find_children("*", "", true, false):
		if n is GuardBrain or n is DogBrain:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var player := depot.get_node("Player") as CharacterBody3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(0, -50, 0)  # out of every ray's way
	var muffle := get_first_node_in_group("acoustics").get_node("Muffle")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1024
	var doors: Array = WallCount.doors(self)
	for d: SwingDoor in doors:
		d.set_want(1 if rng.randf() < 0.5 else 0, true, true)
	await _ticks(3)
	var mouths: Array = []
	for o: Array in WallCount.openings_here(self):
		mouths.append(o[0])
	for d: SwingDoor in doors:
		mouths.append(d.middle() + Vector3.UP * 1.2)
	_check(mouths.size() > 10, "only %d doorways in depot 6" % mouths.size())

	var space := depot.get_world_3d().direct_space_state
	var corner := float(_brain.cfg["cornerHearing"])
	var lift: float = GameData.load_data("acoustics")["GODOT"]["muffle"]["sourceLift"]
	var seen := [0, 0, 0, 0]  # clear, one wall, two walls, corner
	var pairs: Array = []
	var differ := 0
	while pairs.size() < 200:
		# round a doorway, so that all four classes turn up
		var m: Vector3 = mouths[rng.randi() % mouths.size()]
		var ears := Vector3(m.x + rng.randf_range(-9, 9), m.y + 0.4, m.z + rng.randf_range(-9, 9))
		var noise := Vector3(m.x + rng.randf_range(-6, 6), m.y - 1.1, m.z + rng.randf_range(-6, 6))
		var aim := noise + Vector3.UP * lift
		# a point inside something solid is left out: the player's side ignores what a sound sits in (#980), the guard's does not
		if _inside(space, ears) or _inside(space, aim):
			continue
		pairs.append([ears, noise])
		var walls: int = _brain.call("_walls", ears, aim, null)
		var theirs := walls
		if walls > 0 and is_equal_approx(float(_brain.call("_muffle", walls, ears, aim, null)), corner):
			theirs = WallCount.CORNER
		camera.global_position = ears
		var p := AudioStreamPlayer3D.new()
		p.position = noise
		depot.add_child(p)
		var ours: int = muffle.call("route", p)
		p.free()
		seen[theirs] += 1
		if ours != theirs:
			differ += 1
			print("  differ: ears %s noise %s guard %d player %d" % [ears, noise, theirs, ours])
	print("depot 6, 200 pairs, clear / one wall / two walls / corner: %s; guard and player differ on %d" % [seen, differ])
	_check(differ == 0, "%d pairs differ" % differ)
	_check(seen[WallCount.CORNER] >= 10 and seen[0] >= 10 and seen[1] + seen[2] >= 10, "the pairs do not cover every class: %s" % [seen])

	# 6 guards x 20 noises a second = 120 checks a second, 2 a physics frame. Every one blocked (the only kind that costs more).
	var blocked: Array = []
	for pair: Array in pairs:
		if int(_brain.call("_walls", pair[0], (pair[1] as Vector3) + Vector3.UP * lift, null)) > 0:
			blocked.append(pair)
	var times := [0.0, 0.0]  # walls only (as on main), with the corner test
	for round_ in 20:
		for with_corner in 2:
			var t0 := Time.get_ticks_usec()
			for pair: Array in blocked:
				var aim: Vector3 = (pair[1] as Vector3) + Vector3.UP * lift
				var walls: int = _brain.call("_walls", pair[0], aim, null)
				if with_corner == 1:
					_brain.call("_muffle", walls, pair[0], aim, null)
			times[with_corner] += Time.get_ticks_usec() - t0
	var rays := [0]
	for pair: Array in blocked:
		WallCount.round_corner(space, pair[0], (pair[1] as Vector3) + Vector3.UP * lift, [], WallCount.openings_here(self), rays)
	var n: float = 20.0 * blocked.size()
	print("cost per physics frame at 2 blocked checks: %.3f ms walls only -> %.3f ms with the corner test; %.1f more rays a check (%d doors)" % [
		2.0 * times[0] / n / 1000.0, 2.0 * times[1] / n / 1000.0, float(rays[0]) / blocked.size(), doors.size()])
	_check(2.0 * times[1] / n < 2000.0, "the corner test costs over 2 ms a frame")
	camera.free()
	depot.free()
