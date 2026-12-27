# Headless test of the ringing telephones of depot 6 (#1150, depot6_phones.gd): every mark on a drawn telephone and within
# reach, the roll per raid, the distance window, once a raid, answering and every way of hanging up, silent to the guards,
# the loot beside it keeps its E, nothing left behind.
#   godot --headless --path godot -s res://test/depot6_phones_test.gd
# Prints "DEPOT6 PHONES OK" (exit 0) or "DEPOT6 PHONES FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Phones := preload("res://scripts/depot6/depot6_phones.gd")
const Sound := preload("res://scripts/night_call_sound.gd")
const Pickup := preload("res://scripts/pickup_item.gd")

class Ear extends Node:  # a guard's brain that only counts what reaches it
	var heard := 0
	func hear_point(_at: Vector3, _level: float) -> bool:
		heard += 1
		return true

var _fails: Array[String] = []
var _place: Node3D
var _phones: Node3D
var _player: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and _fails.size() < 30:
		_fails.append(why)

func _run() -> void:
	_test_rules()
	_place = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	for i in 4:
		await physics_frame
	_phones = _place.get_node("Phones")
	_player = _place.get_node("Player")
	_phones.set_process(false)  # the test drives the clock
	_test_marks()
	await _test_reach()
	_test_ring()
	_test_handset()
	await _test_loot()
	var node_count := _phones.get_child_count()
	_check(node_count == 3, "%d nodes under Phones, expected 3" % node_count)
	var refs: Array = [weakref(_phones), weakref(_phones.bell), weakref(_phones.line), weakref(_phones.spot_it)]
	_reset()
	_phones.start_ring(0)
	_phones.answer()
	_place.queue_free()  # leaving in the middle of a call
	await process_frame
	await process_frame
	_check(refs.all(func(r: WeakRef) -> bool: return r.get_ref() == null), "something of the telephones outlived the raid")
	if _fails.is_empty():
		print("DEPOT6 PHONES OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 PHONES FAIL: %s" % f)
		quit(1)

func _test_rules() -> void:
	var c: Dictionary = GameData.load_data("depot6/phones")
	var rang := 0
	var lo := 1.0e9
	var hi := 0.0
	for s in 500:
		var dice := RandomNumberGenerator.new()
		dice.seed = s * 31 + 5
		var t := Phones.roll(dice, c)
		if t >= 0.0:
			rang += 1
			lo = minf(lo, t)
			hi = maxf(hi, t)
	print("phones: %d of 500 raids ring, between %.0f and %.0f s" % [rang, lo, hi])
	_check(rang > 220 and rang < 280, "%d of 500 raids ring" % rang)
	_check(lo >= 180.0 and hi <= 720.0, "ring time %.0f..%.0f s" % [lo, hi])
	var all: Array = []
	for d in 100:
		all.append({"pos": Vector3(d, 0, 0)})
	var got := Phones.candidates(all, Vector3.ZERO, c, Vector3(40, 0, 0))
	_check(got.size() == 55 and got[0] == 15 and got[-1] == 70 and not got.has(40), "distance window / last one: %s" % str(got))

# Every mark sits on something drawn above the desk (or the wall telephone's own mesh).
func _test_marks() -> void:
	var by := {}
	for m: Dictionary in _phones.marks:
		by[m["zone"]] = int(by.get(m["zone"], 0)) + 1
	print("phones: %d telephones, by building %s" % [_phones.marks.size(), str(by)])
	_check(int(by.get("bar", 0)) == 1, "no bar telephone")
	var desks := func(list: Array) -> int: return list.filter(func(q: Dictionary) -> bool: return q["kind"] == "desk").size()
	var office: int = desks.call(_place.office["prop_list"])
	var works: int = desks.call(_place.wstrip["props"])
	_check(int(by.get("office", 0)) == office, "%s telephones for %d office desks" % [str(by.get("office")), office])
	_check(int(by.get("cell_hale", 0)) == works, "%s telephones for %d workshop desks" % [str(by.get("cell_hale")), works])
	var found := {}
	var beside := {}
	for mi: MeshInstance3D in _place.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var box := (mi.global_transform * mi.get_aabb()).grow(0.2)
		var near: Array = []
		for i in _phones.marks.size():
			if _phones.marks[i]["zone"] != "bar" and box.has_point(_phones.marks[i]["pos"]):
				near.append(i)
		if near.is_empty():
			continue
		for v: Vector3 in mi.mesh.get_faces():
			var at := mi.global_transform * v
			for i: int in near:
				var d: Vector3 = at - _phones.marks[i]["pos"]
				if absf(d.x) < 0.14 and absf(d.z) < 0.14 and d.y > 0.0 and d.y < 0.05:  # the top of the bakelite, nothing else is there
					found[i] = int(found.get(i, 0)) + 1
				if absf(d.x) < 0.14 and absf(d.z) < 0.14 and d.y > 0.1 and d.y < 0.3:
					beside[i] = true
	for i in _phones.marks.size():
		if _phones.marks[i]["zone"] != "bar":
			_check(found.has(i) and not beside.has(i), "no telephone drawn at %s (%s)" % [str(_phones.marks[i]["pos"]), _phones.marks[i]["zone"]])
	var wall := _place.get_node("Bar/Look/Phone") as MeshInstance3D
	_check(wall.visible and (wall.global_transform * wall.get_aabb()).grow(0.01).has_point(_phones.marks[-1]["pos"]), "bar mark off its telephone")

# A spot to stand on from which the look ray finds each telephone first, within reach.
func _test_reach() -> void:
	var space := _place.get_world_3d().direct_space_state
	var body := SphereShape3D.new()
	body.radius = 0.25
	var reach := float(_phones.cfg["reach"])
	var stuck: Array = []
	for i in _phones.marks.size():
		_phones.start_ring(i)
		await physics_frame
		await physics_frame
		var at: Vector3 = _phones.marks[i]["pos"]
		var ok := false
		for r: float in [0.5, 0.75, 1.0, 1.25]:
			for a in 24:
				var eye := at + Vector3(cos(a * TAU / 24.0) * r, 0, sin(a * TAU / 24.0) * r)
				eye.y = float(_phones.marks[i]["floor"]) + 1.6
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = body
				q.collision_mask = 1
				q.transform = Transform3D(Basis(), Vector3(eye.x, float(_phones.marks[i]["floor"]) + 1.0, eye.z))
				if not space.intersect_shape(q, 1).is_empty():
					continue
				var ray := PhysicsRayQueryParameters3D.create(eye, at + (at - eye) * 0.2, 1 | (1 << 7))
				ray.collide_with_areas = true
				var hit := space.intersect_ray(ray)
				if not hit.is_empty() and hit["collider"] == _phones.spot_it and eye.distance_to(hit["position"]) <= reach:
					ok = true
					break
			if ok:
				break
		if not ok:
			stuck.append("%s %s" % [_phones.marks[i]["zone"], str(at)])
	_check(stuck.is_empty(), "cannot be answered: %s" % str(stuck))

func _reset() -> void:
	_phones.stop()
	_phones.state = "waiting"
	_phones.wait = 0.0
	Phones.last_spot = Vector3.INF
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.cuffs.grabbed = false
	_player.cuffs.cuffed = false

func _stand_by(i: int, away: float) -> void:
	var m: Dictionary = _phones.marks[i]
	_player.global_position = Vector3(m["pos"].x + away, m["floor"], m["pos"].z)

func _test_ring() -> void:
	_reset()
	_player.global_position = Vector3(5000, 0, 5000)
	_phones.step(1.0, _player)
	_check(_phones.state == "waiting" and is_equal_approx(_phones.wait, 20.0), "nobody in range: no retry in 20 s")
	_stand_by(0, 30.0)
	_phones.step(20.0, _player)
	_check(_phones.state == "ringing", "did not start to ring")
	var first: Vector3 = _phones.marks[_phones.spot]["pos"]
	var d := _player.global_position.distance_to(first)
	_check(d >= 15.0 and d <= 70.0, "rang %.1f m away" % d)
	var loud: Array = []
	var t := 0.0
	var n := 0
	while _phones.state == "ringing" and t < 100.0:
		_phones.step(0.5, _player)
		if _phones.rings > n:
			n = _phones.rings
			loud.append(db_to_linear(_phones.bell.volume_db))
		t += 0.5
	print("phones: %d rings, rang %.1f s unanswered" % [n, t])
	_check(_phones.state == "done" and t >= 59.0 and t <= 61.0 and n == 15, "unanswered: %d rings, %.1f s, %s" % [n, t, _phones.state])
	_check(loud[0] < loud[1] and loud[1] < loud[2] and loud[2] < loud[3] and is_equal_approx(loud[3], loud[4]), "soft start %s" % str(loud))
	_check(not _phones.spot_it.enabled and _phones.spot_it.collision_layer == 0, "a silent telephone still has a prompt")
	_phones.step(1000.0, _player)
	_check(_phones.state == "done", "rang twice in a raid")
	_phones.state = "waiting"  # the next raid: another telephone
	for k in 40:
		_stand_by(0, 30.0)
		_phones.step(100.0, _player)
		var now: Vector3 = _phones.marks[_phones.spot]["pos"]
		_check(not now.is_equal_approx(first), "the same telephone twice running")
		first = now
		_phones.stop()
		_phones.state = "waiting"
		_phones.wait = 0.0

func _test_handset() -> void:
	var ear := Ear.new()
	ear.name = "Brain"
	var guard := Node3D.new()
	guard.add_child(ear)
	guard.add_to_group("guard")
	_place.add_child(guard)
	var i: int = _phones.marks.size() - 1
	var heard := {}
	for k in 60:
		_reset()
		_stand_by(i, 1.0)
		_phones.start_ring(i)
		_phones.step(1.0, _player)
		_check(_phones.spot_it.prompt_text == "Odbierz", "prompt while ringing")
		_phones.spot_it.used.emit()
		heard[_phones.variant] = true
		_check(_phones.state == "listening" and not _phones.bell.playing and _phones.line.stream == Sound.handset(_phones.variant), "answer")
		_check(_phones.spot_it.prompt_text == "Odłóż słuchawkę", "prompt while listening")
		var length: float = _phones.line.stream.get_length()
		_check(length > 10.0, "recording %.1f s" % length)
		_phones.line.finished.emit()
		_check(_phones.line.stream == Sound.dead_line(), "no dead line after the recording")
		_phones.step(100.0, _player)
		_check(_phones.state == "listening", "the dead line ended by itself")
		_phones.spot_it.used.emit()
		_check(_phones.state == "done" and _phones.line.stream == null and not _phones.line.playing, "E did not hang up")
	_check(heard.size() == 2, "variants heard: %s" % str(heard.keys()))
	for how: String in ["walk", "grab", "cuffed", "hurt", "knocked"]:
		_reset()
		_stand_by(i, 1.0)
		_phones.start_ring(i)
		_phones.answer()
		match how:
			"walk":
				_stand_by(i, 2.1)
				_phones.step(0.1, _player)
				_check(_phones.state == "listening", "hung up at 2.1 m")
				_stand_by(i, 2.3)
			"grab": _player.cuffs.grabbed = true
			"cuffed": _player.cuffs.cuffed = true
			"hurt": _player.health.hurt("arms", 5.0, false)
			"knocked": _player.process_mode = Node.PROCESS_MODE_DISABLED
		_phones.step(0.1, _player)
		_check(_phones.state == "done" and _phones.line.stream == null, "%s did not hang up" % how)
	_reset()
	var raid: Node = _place.get_node_or_null("RaidRun")
	if raid == null:
		raid = load("res://scripts/raid_run.gd").new()
		_place.add_child(raid)
	_stand_by(i, 1.0)
	_phones.start_ring(i)
	raid.stop()
	_phones.step(0.1, _player)
	_check(_phones.state == "done", "the raid ended and it still rings")
	raid.running = true
	_check(ear.heard == 0, "the guard heard the telephone %d times" % ear.heard)
	guard.free()

# A thing lying on the same desk keeps its own E, and the telephone keeps its.
func _test_loot() -> void:
	_reset()
	var space := _place.get_world_3d().direct_space_state
	var m: Dictionary = _phones.marks[0]
	_phones.start_ring(0)
	var loot: Node3D = Pickup.new()
	loot.item_id = "telephone_cable"
	loot.spot_id = "test"
	loot.place_id = "depot"
	_place.add_child(loot)
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var interactor: Node = _player.get_node("Interactor")
	var tried := 0
	for side: Vector3 in [Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0, 0.45), Vector3(0, 0, -0.45)]:
		for from: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var at: Vector3 = m["pos"]
			loot.global_position = Vector3(at.x, at.y - 0.07, at.z) + side
			var feet := Vector3(at.x, m["floor"], at.z) + from * 0.9
			var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 1.6, at, 1)
			if not space.intersect_ray(q).is_empty() and space.intersect_ray(q)["position"].distance_to(at) > 0.3:
				continue  # a wall in the way
			_player.global_position = feet
			_player.process_mode = Node.PROCESS_MODE_DISABLED  # holds still, the look ray is driven here
			var seen := {}
			for target: Node3D in [loot, _phones.spot_it]:
				var aim: Vector3 = target.global_position + (Vector3.UP * 0.05 if target == loot else Vector3.ZERO)
				cam.look_at_from_position(feet + Vector3.UP * 1.6, aim)
				await physics_frame
				interactor._physics_process(0.016)
				seen[target] = interactor.aimed
			var phone_hit: bool = seen[_phones.spot_it] == _phones.spot_it
			var loot_hit: bool = seen[loot] != null and seen[loot].get_parent() == loot
			if phone_hit:  # only where the telephone can be seen at all from here
				tried += 1
				_check(loot_hit, "loot %s seen from %s: its E gave %s" % [str(side), str(from), str(seen[loot])])
			_player.process_mode = Node.PROCESS_MODE_INHERIT
	print("phones: loot beside the telephone kept its E in %d views" % tried)
	_check(tried >= 4, "only %d views tried" % tried)
	loot.free()
