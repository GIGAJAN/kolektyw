# Headless test of the workshops' annex (#945, scripts/depot6/depot6_annex.gd): a real player walks from the yard gate through every
# room and out by the new door into the workshops, into the guard's den, and down the cellar stairs and up again; the door at the
# foot is solid and stays shut.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_annex_test.gd
# Prints "DEPOT6 ANNEX OK" (exit 0) or "DEPOT6 ANNEX FAIL: <reason>" (exit 1).
extends SceneTree

const ROUTES := {
	"gate to the new workshop door": [Vector3(-77, 0, 102), Vector3(-77, 0, 98), Vector3(-74, 0, 97.7), Vector3(-72, 0, 97.7), Vector3(-70.5, 0, 96.5), Vector3(-61, 0, 96.5), Vector3(-54, 0, 96.5), Vector3(-46, 0, 96.6), Vector3(-46, 0, 94.3)],
	"new door back to the store and out": [Vector3(-46, 0, 94.3), Vector3(-46, 0, 96.6), Vector3(-54, 0, 96.5), Vector3(-63, 0, 96.5)],
	"guard's den": [Vector3(-77, 0, 98), Vector3(-80, 0, 97.7), Vector3(-84, 0, 97.7)],
	"cellar stairs down and up": [Vector3(-46, 0, 96.8), Vector3(-44.8, 0, 97.6), Vector3(-44.8, 0, 99.1), Vector3(-50.1, -2.5, 99.1), Vector3(-44.8, 0, 99.1)],
}

var _fails: Array[String] = []

func _initialize() -> void:
	Depot6Doors.start_open = true
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	for i in 5:
		await physics_frame
	var b: Node = map if map.get("annex") != null else map.find_child("Builder", true, false)
	var annex: Dictionary = b.get("annex")
	_check((annex["rooms"] as Array).size() == 6 and (annex["gaps"] as Array).size() == 5, "expected 6 rooms and 5 door gaps")
	var end := -88.0
	for room in (load("res://scripts/game_data.gd").load_data("depot6/buildings")["ANNEX"]["rooms"] as Array):
		_check(is_equal_approx(float(room["x"][0]), end), "unused space before room %s" % room["id"])
		end = float(room["x"][1])
	_check(is_equal_approx(end, -42.0), "unused space at the east end")
	var body := CharacterBody3D.new()  # the player's size, step and slope, without his input
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	body.add_child(shape)
	body.floor_snap_length = 0.4
	map.add_child(body)
	for id: String in ROUTES:
		await _walk(body, id, ROUTES[id])
	var door: SwingDoor = annex["cellar_door"]
	door.interactable.used.emit()
	for i in 30:
		await physics_frame
	_check(not door.is_open(), "the cellar door opened")
	_check(door.interactable.prompt_text == "Zamknięte", "the cellar door says '%s'" % door.interactable.prompt_text)
	var space := map.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-49.9, -1.5, 99.1), Vector3(-50.9, -1.5, 99.1)))
	_check(not hit.is_empty() and hit["collider"] == door.body, "the cellar door is not solid")
	print("DEPOT6 ANNEX OK" if _fails.is_empty() else "DEPOT6 ANNEX FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _walk(body: CharacterBody3D, id: String, way: Array) -> void:
	body.global_position = way[0] + Vector3(0, 0.15, 0)
	body.velocity = Vector3.ZERO
	for i in range(1, way.size()):
		var to: Vector3 = way[i]
		var left := 900
		while left > 0 and Vector2(to.x - body.position.x, to.z - body.position.z).length() > 0.12:
			left -= 1
			var dir := Vector2(to.x - body.position.x, to.z - body.position.z).normalized() * 2.5
			body.velocity = Vector3(dir.x, body.velocity.y - 0.3 if not body.is_on_floor() else 0.0, dir.y)
			body.move_and_slide()
			await physics_frame
		if left == 0 or absf(body.position.y - to.y) > 0.3:
			_check(false, "%s: stuck at %s on the way to %s" % [id, body.position, to])
			return
