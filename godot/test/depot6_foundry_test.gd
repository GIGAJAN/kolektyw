# Headless test of the foundry (odlewnia) and compressor house (sprez) interiors (#506, scripts/depot6/depot6_foundry_parts.gd).
#   godot --headless --path godot -s res://test/depot6_foundry_test.gd
# Checks: both interiors got props and colliders, the data drops nothing, the doors and the gate, the foot of ladder drOdl and
# the way to the zasyp platform's stairs are free for the player capsule, walking lines from the north gate to the topialnia,
# to the annex door and to the ladder exist (probed every 0.25 m), the furnace and compressors block (cover), the cupola
# keeps clear of the zasyp platform, and the interiors are drawn only near.
# Prints "FOUNDRY6 OK" (exit 0) or "FOUNDRY6 FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []
var _space: PhysicsDirectSpaceState3D
var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _blocked(x: float, z: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, 0.12 + 0.85, z))
	q.exclude = [_player.get_rid()]
	return not _space.intersect_shape(q, 1).is_empty()

# First blocked point on the straight line a -> b (every 0.25 m), or "" when the capsule fits all the way.
func _line(a: Vector2, b: Vector2) -> String:
	var n := maxi(1, ceili(a.distance_to(b) / 0.25))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		if _blocked(p.x, p.y):
			return "(%.2f, %.2f)" % [p.x, p.y]
	return ""

func _path(name: String, pts: Array) -> void:
	for i in pts.size() - 1:
		var hit := _line(pts[i], pts[i + 1])
		_check(hit == "", "%s: blocked at %s on the way %s -> %s" % [name, hit, str(pts[i]), str(pts[i + 1])])

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	await physics_frame
	_player = b.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	for id in ["odlewnia", "sprez"]:
		var n: int = b.halls["props"].get(id, 0)
		var bx: Array = b.halls["boxes"].get(id, [])
		print("%s: %d props, %d colliders, skipped %s" % [id, n, bx.size(), str(b.halls["skipped"].get(id, []))])
		_check(n >= 25 if id == "odlewnia" else n >= 8, "%s: only %d props" % [id, n])
		_check(bx.size() >= (15 if id == "odlewnia" else 3), "%s: too few colliders (%d)" % [id, bx.size()])
		_check((b.halls["skipped"][id] as Array).size() == 0, "%s: data drops props: %s" % [id, str(b.halls["skipped"][id])])
	# Doors, gate and the ladder foot of the foundry / compressor house.
	_check(not _blocked(-38.0, 139.8), "foundry north gate is blocked")
	_check(not _blocked(-38.0, 138.3), "just inside the foundry gate is blocked")
	_check(not _blocked(-22.4, 124.6), "foundry annex door is blocked from inside")
	_check(not _blocked(-54.0, 115.0), "compressor house door is blocked")
	_check(not _blocked(-53.0, 115.0), "just inside the compressor house door is blocked")
	_check(not _blocked(-44.4, 114.4), "foot of ladder drOdl is blocked")
	_check(not _blocked(-43.4, 113.6), "space beside the foot of ladder drOdl is blocked")
	# Walking lines (the capsule must fit along every segment).
	_path("gate -> annex door", [Vector2(-38, 139.8), Vector2(-38, 124.6), Vector2(-22.6, 124.6)])
	_path("gate -> ladder foot", [Vector2(-38, 138.0), Vector2(-38, 116.0), Vector2(-43.5, 115.5), Vector2(-43.5, 113.4)])
	_path("gate -> topialnia (west side)", [Vector2(-38, 139.0), Vector2(-38, 137.0), Vector2(-31.2, 137.0), Vector2(-31.2, 132.0)])
	_path("gate -> topialnia (round the furnace)", [Vector2(-31.2, 132.0), Vector2(-26.0, 131.8), Vector2(-24.9, 133.0)])
	_path("annex -> topialnia", [Vector2(-24.6, 124.6), Vector2(-29.5, 126.0), Vector2(-29.5, 131.5), Vector2(-27.0, 131.5)])
	_path("compressor house", [Vector2(-53.2, 115.0), Vector2(-51.8, 115.0), Vector2(-51.8, 116.6), Vector2(-51.8, 112.9)])
	# Cover: the furnace, a compressor and the receiver block a capsule; the platform's end (z 137) stays clear of the furnace.
	_check(_blocked(-28.0, 135.0), "cupola furnace does not block")
	_check(_blocked(-49.6, 113.7), "compressor does not block")
	_check(_blocked(-52.7, 113.1), "air receiver does not block")
	_check(not _blocked(-28.0, 136.9), "no free standing room between the cupola and the zasyp platform's edge (z 137)")
	# Drawn only near.
	var cell: Variant = b.cells.get_cell("odlewnia")
	var cell2: Variant = b.cells.get_cell("sprez")
	_check(cell != null and cell2 != null, "missing cells odlewnia / sprez")
	if cell != null and cell2 != null:
		b.cells.update(-38.0, 124.0)
		_check((cell["interior"] as Node3D).visible and not (cell2["interior"] as Node3D).visible, "foundry should be drawn alone when the player is inside it")
		b.cells.update(30.0, 30.0)
		_check(not (cell["interior"] as Node3D).visible and not (cell2["interior"] as Node3D).visible, "foundry / compressor house are drawn from far away")
	if _fails.is_empty():
		print("FOUNDRY6 OK")
		quit(0)
	else:
		for f in _fails:
			print("FOUNDRY6 FAIL: ", f)
		quit(1)
