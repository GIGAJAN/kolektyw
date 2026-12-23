# Sounds behind a wall or a shut door are quieter and dull (#980, stage 3 of #967). A sound that can get round the corner
# through one open doorway or gate is only a little dulled (bus "Corner", stage 4). Child of the Acoustics node. Builds the
# buses "Wall1", "Wall2" and "Corner" (low-pass + volume, both into "Room", so they still ring like the listener's room) and puts
# each 3D sound on Room / Wall1 / Wall2 by the walls between it and the camera (wall_count.gd, the guards' rule).
# One-shots are decided once, when they start; loops again checksPerSecond. Numbers: data/acoustics.json "GODOT"."muffle".
# A loop changing bus: the bus is switched at once (Godot's mixer cross-fades that over one mix block, so no click) and the
# loudness step of the two buses is taken up by the player's own volume_db and ramped away. Ramping volume_db keeps the
# owners (stove, live wire) free to go on setting it: theirs is the base, ours is an offset on top.
extends Node

const WallCount := preload("res://scripts/wall_count.gd")
const BUSES: Array[StringName] = [&"Room", &"Wall1", &"Wall2", &"Corner"]
const CORNER := 3  # index into BUSES; 0..2 are wall counts

var rays := 0  # rays cast so far (for the test)
var _cfg: Dictionary
var _loops: Array = []  # {p, offset, base, wrote, and after a check: src, ear, doors, age}
var _openings: Array = []  # [the middle of a doorway or gate, the flat direction through it] from data
var _doors: Array[SwingDoor] = []  # every door in the world; the open ones are openings too
var _allow := 0.0  # rays the loops may still cast (maxRaysPerSecond)
var _next := 0  # the loop the next pass starts from
var _check_in := 0.0

func setup(cfg: Dictionary, openings: Array = []) -> void:
	name = "Muffle"
	_cfg = cfg
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000  # after the owners of the volumes
	var walls := cfg["walls"] as Array
	for n in walls.size():
		_build_bus(BUSES[n + 1], walls[n])
	_build_bus(BUSES[CORNER], cfg["corner"])
	for o: Dictionary in openings:
		var at := o["at"] as Array
		var n := o["n"] as Array
		_openings.append([Vector3(at[0], at[1], at[2]), Vector3(n[0], 0.0, n[1])])

func _ready() -> void:
	get_tree().node_added.connect(_on_node)
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		_on_node(n)

func _on_node(n: Node) -> void:
	if n is SwingDoor and not _doors.has(n):
		_doors.append(n)

static func _build_bus(bus: StringName, wall: Dictionary) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		AudioServer.add_bus()  # at the end, after Room: a bus may only send to one before it
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, BUSES[0])
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	AudioServer.set_bus_volume_db(i, float(wall["db"]))
	(AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz = float(wall["cutoffHz"])

static func remove_buses() -> void:
	for n in [3, 2, 1]:
		var i := AudioServer.get_bus_index(BUSES[n])
		if i >= 0:
			AudioServer.remove_bus(i)

# Call just before p.play(); `loop` = keep rechecking it while it plays.
func place(p: AudioStreamPlayer3D, loop := false) -> void:
	if not p.is_inside_tree():  # not in the world yet (a hum that autoplays): decide when it is
		p.tree_entered.connect(func() -> void: place(p, loop), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	_forget(p)
	var way := route(p)
	if way >= 0:
		p.bus = BUSES[way]
	if loop:
		p.process_physics_priority = 1001  # reads its volume after we wrote it
		_loops.append({"p": p, "offset": 0.0, "base": p.volume_db, "wrote": p.volume_db})

# 0..2 walls between the sound and the listener's head; -1 = there is no listener.
func walls_to(p: AudioStreamPlayer3D) -> int:
	var q := _query(p)
	return -1 if q.is_empty() else _walls(q)

# The bus index for the sound: the walls on the straight line, or CORNER when it is blocked but one open doorway lets
# the sound round. -1 = there is no listener. A clear straight line costs no extra rays.
func route(p: AudioStreamPlayer3D) -> int:
	var q := _query(p)
	if q.is_empty():
		return -1
	var walls := _walls(q)
	return CORNER if walls > 0 and _round_corner(q) else walls

func _query(p: AudioStreamPlayer3D) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var exclude: Array[RID] = []
	for body in get_tree().get_nodes_in_group("player"):
		if body is CollisionObject3D:
			exclude.append((body as CollisionObject3D).get_rid())
	var n: Node = p.get_parent()
	while n != null:  # what makes the sound is not a wall for it (a door, a dog, the cart)
		if n is CollisionObject3D:
			exclude.append((n as CollisionObject3D).get_rid())
		n = n.get_parent()
	var space := p.get_world_3d().direct_space_state
	var source := _source(p)
	var inside := PhysicsPointQueryParameters3D.new()  # the fire sits inside the stove's own solid box: that is no wall
	inside.position = source
	inside.collision_mask = 1
	for hit: Dictionary in space.intersect_point(inside):
		exclude.append(hit["rid"] as RID)
	return {"space": space, "ear": camera.global_position, "source": source, "exclude": exclude}

func _walls(q: Dictionary) -> int:
	# from the listener to the sound, the way a guard's ears look at a noise: the count can differ the other way round
	var walls := WallCount.count(q["space"], q["ear"], q["source"], q["exclude"])
	rays += mini(walls + 1, WallCount.MAX_WALLS)
	return walls

# One opening only (no chains through two rooms). Each is tried as two points just off the wall, one on each side: a
# whole room sees the point by its own doorway, which a point inside the doorway it would not.
func _round_corner(q: Dictionary) -> bool:
	var ear: Vector3 = q["ear"]
	var source: Vector3 = q["source"]
	var reach := float(_cfg["openingReachM"])
	var found: Array = []  # [distance to the listener, mouth on his side, mouth on the sound's side]
	var all := _openings.duplicate()
	for i in range(_doors.size() - 1, -1, -1):
		var d := _doors[i]
		if not is_instance_valid(d):
			_doors.remove_at(i)
		elif d.is_inside_tree() and d.is_open():
			all.append([d.middle() + Vector3.UP * minf(1.2, d.height * 0.6), d.global_basis.z])
	for o: Array in all:
		var at: Vector3 = o[0]
		var through: Vector3 = o[1]
		var mine := signf((ear - at).dot(through))
		var dist := ear.distance_to(at)
		# the wall of the opening must lie between the two
		if dist > reach or source.distance_to(at) > reach or mine * (source - at).dot(through) >= 0.0:
			continue
		var off := through * mine * float(_cfg["openingDepthM"])
		found.append([dist, at + off, at - off])
	found.sort_custom(func(l: Array, r: Array) -> bool: return float(l[0]) < float(r[0]))
	for f: Array in found.slice(0, int(_cfg["maxOpenings"])):
		# the sound to its mouth, through the gap (a shut door stops it here), and on to the ear
		if _clear(q, source, f[2]) and _clear(q, f[2], f[1]) and _clear(q, ear, f[1]):
			return true
	return false

func _clear(q: Dictionary, from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	ray.exclude = q["exclude"]
	rays += 1
	return (q["space"] as PhysicsDirectSpaceState3D).intersect_ray(ray).is_empty()

# A number that changes when any door opens, shuts or comes to rest: the loops' remembered results are then stale.
func _door_state() -> int:
	var state: Array = []
	for d in _doors:
		if is_instance_valid(d):
			state.append(d.want * 2 + int(d.is_still()))
	return hash(state)

# Loops that need it are rechecked in turn while the ray allowance lasts; what did not fit goes first next pass. A loop
# keeps its result while neither it nor the listener moved cacheMoveM and no door changed (cacheSeconds at most, for
# wagons and other things that move between them).
func _recheck() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _loops.is_empty():
		return
	var per_pass := float(_cfg["maxRaysPerSecond"]) / float(_cfg["checksPerSecond"])
	_allow = minf(_allow + per_pass, per_pass)
	var doors := _door_state()
	var ear := camera.global_position
	var moved := float(_cfg["cacheMoveM"])
	var count := _loops.size()
	var start := _next % count
	for k in count:
		var i := (start + k) % count
		var l: Dictionary = _loops[i]
		if not is_instance_valid(l["p"]) or not (l["p"] as Node).is_inside_tree():
			continue
		var p := l["p"] as AudioStreamPlayer3D
		if not p.playing or float(l["base"]) <= float(_cfg["silentDb"]) or not _in_reach(p):
			continue
		if l.has("src") and int(l["doors"]) == doors and Time.get_ticks_msec() < int(l["until"]) \
				and ear.distance_to(l["ear"]) < moved and p.global_position.distance_to(l["src"]) < moved:
			continue
		if _allow <= 0.0:
			_next = i
			return
		var before := rays
		var way := route(p)
		_allow -= rays - before
		l["src"] = p.global_position
		l["ear"] = ear
		l["doors"] = doors
		l["until"] = Time.get_ticks_msec() + int(float(_cfg["cacheSeconds"]) * 1000.0)
		if way >= 0 and p.bus != BUSES[way]:
			l["offset"] = float(l["offset"]) + _bus_db(p.bus) - _bus_db(BUSES[way])
			p.bus = BUSES[way]

# Where the sound comes from: a body (a door, a dog) sounds from the middle of its shape, not from its feet or hinge;
# anything else from a hair above where it is (as the guards hear a noise on the floor).
func _source(p: AudioStreamPlayer3D) -> Vector3:
	var body := p.get_parent() as CollisionObject3D
	if body != null and p.position == Vector3.ZERO:
		for c in body.get_children():
			if c is CollisionShape3D:
				return (c as CollisionShape3D).global_position
	return p.global_position + Vector3.UP * float(_cfg["sourceLift"])

func _forget(p: AudioStreamPlayer3D) -> void:
	for i in range(_loops.size() - 1, -1, -1):
		var l: Dictionary = _loops[i]
		if is_instance_valid(l["p"]) and l["p"] == p:
			p.volume_db -= float(l["offset"])
			_loops.remove_at(i)

func _physics_process(delta: float) -> void:
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in += 1.0 / float(_cfg["checksPerSecond"])
		_recheck()
	for i in range(_loops.size() - 1, -1, -1):
		var l: Dictionary = _loops[i]
		if not is_instance_valid(l["p"]) or (l["p"] as Node).is_queued_for_deletion():
			_loops.remove_at(i)
			continue
		var p := l["p"] as AudioStreamPlayer3D
		if not p.is_inside_tree():
			continue
		if p.volume_db != float(l["wrote"]):  # its owner set a new volume
			l["base"] = p.volume_db
		var step := minf(float(_cfg["maxStepDb"]), _ramp_step(delta))
		l["offset"] = move_toward(float(l["offset"]), 0.0, step)
		p.volume_db = float(l["base"]) + float(l["offset"])
		l["wrote"] = p.volume_db

# dB per tick: the largest step between two neighbouring buses (-9 dB) takes rampSeconds.
func _ramp_step(delta: float) -> float:
	return absf(float((_cfg["walls"] as Array)[0]["db"])) * delta / float(_cfg["rampSeconds"])

func _in_reach(p: AudioStreamPlayer3D) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and (p.max_distance <= 0.0 or camera.global_position.distance_to(p.global_position) <= p.max_distance)

static func _bus_db(bus: StringName) -> float:
	var i := AudioServer.get_bus_index(bus)
	return AudioServer.get_bus_volume_db(i) if i >= 0 else 0.0
