# Headless test of the tin can (#756: scripts/thrown_can.gd, can_sound.gd, data/throwing.json ITEMS.tin_can).
#   godot --headless --path godot -s res://test/tin_can_test.gd --fixed-fps 60
# (1) switch to the can and throw: one gone, at least three clatters of falling loudness within about a second, at rest within
# 2 m of where it first landed, a pickup there that gives it back (twice in a row); (2) a guard's ear: can / stone / bottle on
# concrete and grass; (3) the dog does not care; (4) thrown at a guard's head it does not stagger him.
# Prints "TIN CAN OK" (exit 0) or "TIN CAN FAIL: <reasons>" (exit 1). The rattle cannot be heard here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Controls := preload("res://scripts/controls.gd")
const CanSound := preload("res://scripts/can_sound.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

var _fails: PackedStringArray = []
var _root: Node3D
var _player: CharacterBody3D
var _throwing: Throwing
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _box(pos: Vector3, size: Vector3, surface := "") -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = pos
	if surface != "":
		b.set_meta("surface", surface)
	_root.add_child(b)

func _build() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(160, 1, 160))                      # concrete
	_box(Vector3(-40, -0.45, 30), Vector3(20, 1, 20), "grass")           # a lawn, 5 cm proud
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-75, 0, -75), Vector3(75, 0, -75), Vector3(75, 0, 75), Vector3(-75, 0, 75)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	_player = CharacterBody3D.new()
	_player.position = Vector3(0, 0, 40)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	_player.add_child(cam)
	_root.add_child(_player)
	_throwing = Throwing.new()
	_player.add_child(_throwing)
	_throwing.setup(_player, cam)
	await _frames(5)
	var map := _root.get_world_3d().navigation_map
	var n := 0   # a guard made before the walkable mesh answers snaps to the origin
	while (NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, Vector3(4, 0, 22)).distance_to(Vector3(4, 0, 22)) > 1.0) and n < 600:
		await physics_frame
		n += 1

func _guard_at(pos: Vector3) -> GuardBrain:
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(g)
	g.drive_enabled = false
	var brain := GuardBrain.attach(g)
	brain.set_physics_process(false)
	brain.cfg["arrivalGrace"] = 0.0
	return brain

# A thrown thing straight from `from` to `to` in `secs`. Waits until it lands.
func _fly(what: String, from: Vector3, to: Vector3, secs := 0.5) -> ThrownStone:
	var c := Throwing.spec(what)
	var s := Throwing.launch(_player.get_child(0), [_player.get_rid()], 0.5, 0.0, what)
	s.velocity = (to - from) / secs + Vector3.UP * float(c["gravity"]) * secs * 0.5
	_root.add_child(s)
	s.global_position = from
	for i in 240:
		await physics_frame
		if not is_instance_valid(s) or s.has_landed:
			break
	return s

func _reach(brain: GuardBrain, level: float) -> float:
	var at := brain.guard.global_position
	var far := 0.0
	var d := 0.5
	while d <= 45.0:
		if brain.hear_point(at + Vector3(d, 0, 0), level):
			far = d
		d += 0.1
	brain.set_state("patrol")
	return far

func _pickups() -> Array:
	return _root.find_children("*", "", true, false).filter(func(n): return n.get_script() == PickupScript and not n.is_queued_for_deletion())

# One throw through the hand, to the end. Returns the pickup left behind (null if none).
func _throw_and_wait(round_: int) -> Node3D:
	var knocks: Array = []   # [frame, pos, level]
	var got: Array = []
	Input.action_press("throw")
	await _frames(12)
	if _throwing.kind != "tin_can":
		_throwing.switch_kind(1)
	_check(_throwing.holding and _throwing.kind == "tin_can" and _throwing._hand_of("tin_can").visible, "the can should be in the hand (%s)" % _throwing.kind)
	_last = null
	_throwing.thrown.connect(func(s):
		_last = s
		s.clattered.connect(func(p, l): knocks.append([Engine.get_physics_frames(), p, l]))
		s.rested.connect(func(n): got.append(n)), CONNECT_ONE_SHOT)
	Input.action_release("throw")
	await _frames(3)
	_check(_last is ThrownCan, "letting go should throw the can")
	_check(_gs.state["bag"] == ["stone"], "one can should leave the bag: %s" % str(_gs.state["bag"]))
	for i in 600:
		await physics_frame
		if not got.is_empty():
			break
	await _frames(2)
	_check(knocks.size() >= 3, "%d clatters (want 3 or more)" % knocks.size())
	if knocks.is_empty() or got.is_empty():
		_check(false, "it never came to rest")
		return null
	var first: Vector3 = knocks[0][1]
	for i in range(1, knocks.size()):
		_check(knocks[i][2] < knocks[i - 1][2], "clatter %d is not quieter (%.2f after %.2f)" % [i, knocks[i][2], knocks[i - 1][2]])
	var secs: float = (knocks[-1][0] - knocks[0][0]) / 60.0
	_check(secs > 0.2 and secs <= 1.2, "the clatters take %.2f s" % secs)
	var pickup: Node3D = got[0]
	var off := Vector2(pickup.global_position.x - first.x, pickup.global_position.z - first.z).length()
	_check(off <= 2.0 and off > 0.1, "it rests %.2f m from where it first landed" % off)
	_check(absf(pickup.global_position.y) < 0.02, "the pickup should lie on the floor (y %.3f)" % pickup.global_position.y)
	_check(pickup.item_id == "tin_can" and _pickups().size() == 1 and not is_instance_valid(_last), "there should be one pickup and no flying can")
	print("throw %d: clatters %s over %.2f s, rests %.2f m from the first" % [round_, str(knocks.map(func(k): return snappedf(k[2], 0.01))), secs, off])
	return pickup

var _last: Node = null

func _run() -> void:
	_gs = root.get_node("GameState")
	await _build()
	Controls.register()
	var item: Dictionary = GameData.load_data("items")["ITEMS"]["tin_can"]
	_check(is_equal_approx(float(item["weightKg"]), 0.1), "the can should weigh 0.1 kg")
	_check((GameData.load_data("inventory")["ITEM_SIZE"]["tin_can"] as Array) == [1.0, 1.0], "the can should take one cell")
	_check(CanSound.stream().data.size() > 5000, "the clatter sound was not made")

	# ---- 1. switch to it, throw, pick it up; twice
	_gs.state["bag"] = ["stone", "tin_can"]
	_gs.state["throwKind"] = "stone"
	for round_ in [1, 2]:
		var pickup := await _throw_and_wait(round_)
		if pickup == null:
			break
		pickup._on_used()
		await _frames(2)
		_check(_gs.state["bag"] == ["stone", "tin_can"] and _pickups().is_empty(), "picking it up should give the can back: %s" % str(_gs.state["bag"]))
		_check(_gs.dropped_in(root.get_node("Places").current).is_empty(), "a picked can stayed in the saved drops")
		_throwing.kind = "stone"

	# ---- 2. how loud, how far
	var levels := {}
	for what in ["tin_can", "stone", "bottle"]:
		for floor_ in ["concrete", "grass"]:
			var x := 0.0 if floor_ == "concrete" else -40.0
			var s := await _fly(what, Vector3(x, 1.6, 34), Vector3(x, 0, 30))
			_check(s.has_landed and s.land_surface == floor_, "%s should land on %s (%s)" % [what, floor_, s.land_surface])
			levels[what + " " + floor_] = s.land_level
			s.queue_free()
	var guard := _guard_at(Vector3(0, 0, 0))
	await _frames(3)
	var reach := {}
	for k in levels:
		reach[k] = _reach(guard, levels[k])
		print("%s: noise %.2f, heard up to %.1f m" % [k, levels[k], reach[k]])
	_check(reach["tin_can concrete"] > reach["tin_can grass"] + 5.0, "it should be much louder on concrete than on grass")
	_check(absf(reach["tin_can concrete"] - reach["stone concrete"]) < 1.0 and reach["tin_can concrete"] < reach["bottle concrete"], "about as loud as the stone, quieter than the bottle")
	# a patrolling guard 10 m off goes to look
	guard.guard.global_position = Vector3(10, 0, 30)
	await _frames(2)
	var near := await _fly("tin_can", Vector3(0, 1.6, 34), Vector3(0, 0, 30))
	_check(guard.state == "check", "a can 10 m away should send him to look (%s)" % guard.state)
	near.queue_free()
	guard.guard.remove_from_group("guard")

	# ---- 3. the dog ignores it
	var d := GuardPatrol.create({"id": "D", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": 4.0, "z": 22.0, "pause_s": 1000.0, "look_yaw": 0}]}, GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(d)
	d.drive_enabled = false
	d.remove_from_group("guard")
	var dog := DogBrain.attach(d)
	dog.set_physics_process(false)
	await _frames(3)
	var by_dog := await _fly("tin_can", Vector3(4, 1.6, 30), Vector3(4, 0, 25))
	await _frames(90)
	_check(dog.state == "heel" and (not is_instance_valid(by_dog) or by_dog.lured == null), "the dog should not care about a tin (%s)" % dog.state)

	# ---- 4. at his head
	var man := _guard_at(Vector3(20, 0, -20))
	await _frames(3)
	var eyes := man.guard.eye_position()
	var head := await _fly("tin_can", eyes + Vector3(0, 0, 5), eyes, 0.3)
	await _frames(120)
	_check(man.state != "stagger", "a tin on the head should not stagger him (%s)" % man.state)
	print("at his head: state %s" % man.state)

	DirAccess.remove_absolute("user://save.json")
	print("TIN CAN OK" if _fails.is_empty() else "TIN CAN FAIL: %s" % "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
