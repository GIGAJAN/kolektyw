# Headless test of the workshops' annex (#945, scripts/depot6/depot6_annex.gd): a real player walks from the yard gate through every
# room and out by the new door into the workshops, into the guard's den, and down the cellar stairs and up again; the door at the
# foot is solid and stays shut. The boiler is solid, the way past it is free, and none of its pipes ends in the air.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_annex_test.gd
# Prints "DEPOT6 ANNEX OK" (exit 0) or "DEPOT6 ANNEX FAIL: <reason>" (exit 1).
extends SceneTree

const ROUTES := {
	"gate to the new workshop door": [Vector3(-77, 0, 102), Vector3(-77, 0, 98), Vector3(-74, 0, 97.7), Vector3(-72, 0, 97.7), Vector3(-70.5, 0, 96.5), Vector3(-61, 0, 96.5), Vector3(-54, 0, 96.5), Vector3(-46, 0, 96.6), Vector3(-46, 0, 94.3)],
	"past the boiler, close to it": [Vector3(-72.5, 0, 97.7), Vector3(-72.4, 0, 98.0), Vector3(-70.6, 0, 98.0), Vector3(-65, 0, 98.0)],
	"new door back to the store and out": [Vector3(-46, 0, 94.3), Vector3(-46, 0, 96.6), Vector3(-54, 0, 96.5), Vector3(-63, 0, 96.5)],
	"guard's den": [Vector3(-77, 0, 98), Vector3(-79, 0, 97.7), Vector3(-84, 0, 97.7)],
	"cellar stairs down and up": [Vector3(-46, 0, 96.8), Vector3(-43.7, 0, 97.6), Vector3(-43.7, 0, 99.1), Vector3(-49.0, -2.5, 99.1), Vector3(-43.7, 0, 99.1)],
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
	var glass := _glass(map)
	print("glass blocks: ", glass)
	for r: Rect2 in annex["gaps"]:  # a partition never stands on the glass blocks of the outer wall
		for w in glass:
			_check(r.end.x < w.position.x or r.position.x > w.end.x, "partition at x %.1f stands on the window %s" % [r.get_center().x, w])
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
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-48.8, -1.5, 99.1), Vector3(-49.8, -1.5, 99.1)))
	_check(not hit.is_empty() and hit["collider"] == door.body, "the cellar door is not solid")
	_heat(map, annex)
	print("DEPOT6 ANNEX OK" if _fails.is_empty() else "DEPOT6 ANNEX FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# The glass-block windows of the annex's outer wall, as the wall mesh was cut: x across, y up.
func _glass(map: Node3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s: Dictionary in map.get("_segs"):
		if s["r"]["id"] == "przybudowka" and s["axis"] == "x" and s.get("side", "") == "N":
			for w: Dictionary in s.get("wins", []):
				out.append(Rect2(w["a0"], w["y0"], w["a1"] - w["a0"], w["y1"] - w["y0"]))
	_check(out.size() >= 5, "only %d windows found in the outer wall" % out.size())
	return out

# The boiler and the pipes (depot6_annex_props.gd): solid, clear of the way through, every end inside a wall, the ceiling or the boiler.
func _heat(map: Node3D, annex: Dictionary) -> void:
	var d: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/buildings")["ANNEX"]["heat"]
	var info: Dictionary = annex["heat"]
	_check((info["boilers"] as Array).size() == (d["boilers"] as Array).size() and (info["runs"] as Array).size() == (d["runs"] as Array).size(), "boilers or pipe runs missing")
	var space := map.get_world_3d().direct_space_state
	var wall_z := float(d["wallZ"])
	var pz := float(d["pipeZ"])
	for b in d["boilers"]:
		var x := float(b["x"])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, 97.0), Vector3(x, 1.2, 99.0)))
		_check(not hit.is_empty() and absf(hit["position"].z - float(d["solid"][4])) < 0.02, "%s is not solid" % b["piece"])
		var pts := _points(String(b["piece"]), x, d)
		var box := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			box = box.expand(p)
		_check(box.position.z > 98.3 and box.end.z <= wall_z + 0.005 and box.position.y >= 0.09, "%s stands in the way or in a wall: %s" % [b["piece"], box])
		_check(box.end.y > 6.0 and box.end.y < 6.25, "the cable of %s ends at %.2f, not in the ceiling" % [b["piece"], box.end.y])
		for key: String in d["drops"]:  # each drop begins inside its pipe and ends inside the vessel
			var at := Vector3(x + float(d["drops"][key]), float(d["pipeY"][key]), pz)
			_check(pts.any(func(p: Vector3) -> bool: return absf(p.z - at.z) < 0.005 and Vector2(p.x - at.x, p.y - at.y).length() < float(d["pipeR"][key])), "the %s drop of %s does not start in its pipe" % [key, b["piece"]])
		for way: Vector2 in [Vector2(-0.27, 0.55), Vector2(0.27, 1.02)]:  # return and water, through the jacket
			_check(pts.any(func(p: Vector3) -> bool: return absf(p.x - x - way.x) < 0.06 and absf(p.y - way.y) < 0.06 and Vector2(p.x - x, p.z - float(d["boilerZ"])).length() < 0.5), "a pipe stops short of %s" % b["piece"])
	for r in d["runs"]:
		var lo := 1e9
		var hi := -1e9
		for p in _points(String(r["piece"]), float(r["x"][1]), d):
			lo = minf(lo, p.x)
			hi = maxf(hi, p.x)
			_check(p.z <= wall_z + 0.005 and p.y < 6.0 and p.y > 4.7, "%s leaves its wall at %s" % [r["piece"], p])
		for e: Vector2 in [Vector2(lo, float(r["x"][0])), Vector2(float(r["x"][1]), hi)]:  # past the inner face, not out of the 0.2 m wall
			_check(e.y - e.x > 0.03 and e.y - e.x < 0.17, "%s ends %.2f m into the wall" % [r["piece"], e.y - e.x])

func _points(piece: String, x: float, d: Dictionary) -> Array[Vector3]:
	var zone := Depot6Zone.new("probe", {}, 0.0)
	Depot6AnnexProps._hang(zone, piece, x, float(d["wallZ"]), float(d["floor"]))
	var out: Array[Vector3] = []
	for s in zone.shapes:
		for p: Vector3 in s["layer"]["pos"]:
			out.append(Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"]) * p)
	return out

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
