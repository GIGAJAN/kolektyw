# Sounds behind a wall or a shut door are quieter and dull (#980, stage 3 of #967). Child of the Acoustics node. Builds the
# buses "Wall1" and "Wall2" (low-pass + volume, both into "Room", so they still ring like the listener's room) and puts
# each 3D sound on Room / Wall1 / Wall2 by the walls between it and the camera (wall_count.gd, the guards' rule).
# One-shots are decided once, when they start; loops again checksPerSecond. Numbers: data/acoustics.json "GODOT"."muffle".
# A loop changing bus: the bus is switched at once (Godot's mixer cross-fades that over one mix block, so no click) and the
# loudness step of the two buses is taken up by the player's own volume_db and ramped away. Ramping volume_db keeps the
# owners (stove, live wire) free to go on setting it: theirs is the base, ours is an offset on top.
extends Node

const WallCount := preload("res://scripts/wall_count.gd")
const BUSES: Array[StringName] = [&"Room", &"Wall1", &"Wall2"]

var rays := 0  # rays cast so far (for the test)
var _cfg: Dictionary
var _loops: Array = []  # {p, offset, base, wrote}
var _check_in := 0.0

func setup(cfg: Dictionary) -> void:
	name = "Muffle"
	_cfg = cfg
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000  # after the owners of the volumes
	var walls := cfg["walls"] as Array
	for n in walls.size():
		_build_bus(BUSES[n + 1], walls[n])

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
	for n in [2, 1]:
		var i := AudioServer.get_bus_index(BUSES[n])
		if i >= 0:
			AudioServer.remove_bus(i)

# Call just before p.play(); `loop` = keep rechecking it while it plays.
func place(p: AudioStreamPlayer3D, loop := false) -> void:
	if not p.is_inside_tree():  # not in the world yet (a hum that autoplays): decide when it is
		p.tree_entered.connect(func() -> void: place(p, loop), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	_forget(p)
	var walls := walls_to(p)
	if walls >= 0:
		p.bus = BUSES[walls]
	if loop:
		p.process_physics_priority = 1001  # reads its volume after we wrote it
		_loops.append({"p": p, "offset": 0.0, "base": p.volume_db, "wrote": p.volume_db})

# 0..2 walls between the sound and the listener's head; -1 = there is no listener.
func walls_to(p: AudioStreamPlayer3D) -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return -1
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
	# from the listener to the sound, the way a guard's ears look at a noise: the count can differ the other way round
	var walls := WallCount.count(space, camera.global_position, source, exclude)
	rays += mini(walls + 1, WallCount.MAX_WALLS)
	return walls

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
	var check := _check_in <= 0.0
	if check:
		_check_in += 1.0 / float(_cfg["checksPerSecond"])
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
		if check and p.playing and float(l["base"]) > float(_cfg["silentDb"]) and _in_reach(p):
			var walls := walls_to(p)
			if walls >= 0 and p.bus != BUSES[walls]:
				l["offset"] = float(l["offset"]) + _bus_db(p.bus) - _bus_db(BUSES[walls])
				p.bus = BUSES[walls]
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
