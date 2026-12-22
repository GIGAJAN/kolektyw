# Headless test of the glass bottle (#755: scripts/thrown_bottle.gd, bottle_sound.gd, data/throwing.json ITEMS.bottle).
#   godot --headless --path godot -s res://test/bottle_test.gd --fixed-fps 60
# (1) with a stone and a bottle: switch to the bottle and throw: one gone, it smashes and leaves nothing to pick up; (2) its noise
# on concrete and on grass against a stone's, and how far a patrolling guard hears each; (3) the dog does not care; (4) thrown at a
# guard's chest it smashes on him, thrown past him it does not; a wall in front of him takes it first.
# Prints "BOTTLE OK" (exit 0) or "BOTTLE FAIL: <reasons>" (exit 1). The smash cannot be heard here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Controls := preload("res://scripts/controls.gd")
const BottleSound := preload("res://scripts/bottle_sound.gd")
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

func _box(pos: Vector3, size: Vector3, surface := "") -> StaticBody3D:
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
	return b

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

func _dog_at(pos: Vector3) -> DogBrain:
	var g := GuardPatrol.create({"id": "D", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}, GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(g)
	g.drive_enabled = false
	g.remove_from_group("guard")   # only the dog is under test
	return DogBrain.attach(g)

# A thrown thing straight from `from` to `to` in `secs` (no hand, no camera). Waits until it lands (or is gone).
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

# The farthest distance along the ground (0.1 m steps) at which a guard at the origin hears a noise of `level`.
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

func _run() -> void:
	_gs = root.get_node("GameState")
	await _build()
	Controls.register()
	var item: Dictionary = GameData.load_data("items")["ITEMS"]["bottle"]
	_check(is_equal_approx(float(item["weightKg"]), 0.5) and int(item["priceRub"]) == 10, "the bottle should weigh 0.5 kg and cost 10 rub")
	_check((GameData.load_data("inventory")["ITEM_SIZE"]["bottle"] as Array) == [1.0, 1.0], "the bottle should take one cell")
	_check(BottleSound.stream().data.size() > 20000, "the smash sound was not made")

	# ---- 1. switch to it and throw, from the bag
	_gs.state["bag"] = ["stone", "bottle"]
	_gs.state["throwKind"] = "stone"
	var thrown: Array = []
	_throwing.thrown.connect(func(s): thrown.append(s))
	Input.action_press("throw")
	await _frames(12)
	_throwing.switch_kind(1)
	_check(_throwing.holding and _throwing.kind == "bottle" and _throwing._hand_of("bottle").visible, "the switch should put the bottle in the hand (%s)" % _throwing.kind)
	Input.action_release("throw")
	await _frames(3)
	_check(thrown.size() == 1 and thrown[0] is ThrownBottle, "letting go should throw the bottle")
	_check(_gs.state["bag"] == ["stone"], "one bottle should leave the bag: %s" % str(_gs.state["bag"]))
	if thrown.size() == 1:
		var b := thrown[0] as ThrownBottle
		for i in 300:
			await physics_frame
			if b.has_landed:
				break
		_check(b.has_landed and b.land_surface == "concrete", "it should land on the concrete floor")
		_check(b._mesh.mesh.get_faces().size() > 0 and b._mesh.global_position.y < 0.05 and b._mesh.scale.is_equal_approx(Vector3.ONE), "shards should lie on the ground")
		_check(_root.find_children("*", "", true, false).filter(func(n): return n.get_script() == PickupScript).is_empty(), "a broken bottle left something to pick up")
		await _frames(int(8.3 * 60))
		_check(not is_instance_valid(b), "the shards should be gone after restSeconds")

	# ---- 2. how loud, how far
	var levels := {}
	for what in ["bottle", "stone"]:
		for floor_ in ["concrete", "grass"]:
			var x := 0.0 if floor_ == "concrete" else -40.0
			var s := await _fly(what, Vector3(x, 1.6, 34), Vector3(x, 0, 30))
			_check(s.has_landed and s.land_surface == floor_, "%s should land on %s (%s)" % [what, floor_, s.land_surface])
			levels[what + " " + floor_] = s.land_level
	var guard := _guard_at(Vector3(0, 0, 0))
	await _frames(3)
	var reach := {}
	for k in levels:
		reach[k] = _reach(guard, levels[k])
		print("%s: noise %.2f, heard up to %.1f m" % [k, levels[k], reach[k]])
	_check(levels["bottle concrete"] > levels["stone concrete"] + 0.2 and levels["bottle grass"] > levels["stone concrete"], "the bottle should be clearly louder than a stone")
	_check(levels["bottle grass"] >= 0.9 * levels["bottle concrete"], "on grass it should be nearly as loud as on concrete")
	_check(reach["bottle concrete"] >= reach["stone concrete"] + 6.0, "he should hear a bottle from clearly farther than a stone")
	# a real patrolling guard 23 m from both landings
	guard.guard.global_position = Vector3(23, 0, 30)
	await _frames(2)
	_check(guard.state == "patrol", "the guard should be on patrol")
	await _fly("stone", Vector3(0, 1.6, 34), Vector3(0, 0, 30))
	_check(guard.state == "patrol", "a stone 23 m away should not turn him (%s)" % guard.state)
	var smash := await _fly("bottle", Vector3(0, 1.6, 34), Vector3(0, 0, 30))
	_check(guard.state == "check", "a bottle 23 m away should send him to look (%s)" % guard.state)
	print("guard 23 m off: stone ignored, bottle at %s -> %s" % [smash.land_pos, guard.state])
	guard.guard.remove_from_group("guard")

	# ---- 3. the dog ignores it
	var dog := _dog_at(Vector3(4, 0, 22))
	dog.set_physics_process(false)
	await _frames(3)
	var near := await _fly("bottle", Vector3(4, 1.6, 30), Vector3(4, 0, 25))
	_check(near.lured == null and dog.state == "heel", "the dog should not care about glass (%s)" % dog.state)

	# ---- 4. on the chest
	var man := _guard_at(Vector3(20, 0, -20))
	await _frames(3)
	var r := float(Throwing.spec("bottle")["bodyRadius"])
	var chest := man.guard.global_position + Vector3.UP * float(Throwing.spec("bottle")["bodyChest"])
	var from := Vector3(chest.x, 1.6, chest.z + 8.0)
	var hit := await _fly("bottle", from, chest + Vector3(0, 0, -0.0))
	_check(hit.has_landed and hit.land_pos.distance_to(chest) <= r + 0.01, "it should smash on his chest (%s, %.2f m off)" % [hit.land_pos, hit.land_pos.distance_to(chest)])
	_check(hit._mesh.global_position.y < 0.05, "the glass from his chest should fall to the ground")
	_check(man.state == "check", "the smash on him is heard (%s)" % man.state)
	print("on the chest: smashed %.2f m from the centre (radius %.2f), at height %.2f" % [hit.land_pos.distance_to(chest), r, hit.land_pos.y])
	var past := await _fly("bottle", from + Vector3(1, 0, 0), chest + Vector3(1, 0, 0))
	var past_end := Vector2(past.land_pos.x - chest.x, past.land_pos.z - chest.z).length()
	_check(past.has_landed and past.land_pos.y < 0.2 and past_end > 0.9, "1 m past him it should fly on to the ground (%s)" % past.land_pos)
	print("1 m past him: landed at %s" % past.land_pos)
	var close := await _fly("bottle", chest + Vector3(0, 0, 0.2), chest + Vector3(0, 0, -5))
	_check(close.land_pos.distance_to(chest) <= r + 0.01, "a throw starting inside the sphere should smash at once")
	_box(chest + Vector3(0, 0, 0.6), Vector3(2, 3, 0.1))
	await _frames(3)
	var walled := await _fly("bottle", from, chest)
	_check(walled.land_pos.z > chest.z + 0.55, "a wall in front of him should take the bottle (%s)" % walled.land_pos)
	var stone := await _fly("stone", chest + Vector3(0, 0, -6), chest)
	_check(stone.land_pos.distance_to(chest) > r or stone.land_pos.y < 0.2, "a stone does not stop on him")

	DirAccess.remove_absolute("user://save.json")
	print("BOTTLE OK" if _fails.is_empty() else "BOTTLE FAIL: %s" % "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
