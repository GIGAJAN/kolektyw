# Headless test of the overlap audit (#653): a small scene built in memory with known overlaps.
#   godot --headless --path godot -s res://test/overlap_audit_test.gd
# Prints "OVERLAP_AUDIT OK" (exit 0) or "OVERLAP_AUDIT FAIL: <reason>" (exit 1).
extends SceneTree

const Audit := preload("res://scripts/overlap_audit_lib.gd")

var _world := Node3D.new()

func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

func _add(node_name: String, mesh: Mesh, at: Vector3, turn_y := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = at
	mi.rotation.y = turn_y
	_world.add_child(mi)

func _initialize() -> void:
	var cube := _box(Vector3.ONE)
	_add("a1", cube, Vector3(0, 0, 0))  # (a) 10 cm into each other
	_add("a2", cube, Vector3(0.9, 0.03, 0.02))
	_add("b1", cube, Vector3(5, 0, 0))  # (b) faces touching
	_add("b2", cube, Vector3(6, 0.2, 0.1))
	_add("c1", cube, Vector3(10, 0, 0))  # (c) turned 45 degrees: boxes overlap, solids do not (corner gap)
	_add("c2", cube, Vector3(11.0, 0, 1.0), PI / 4.0)
	_add("d_plate", _box(Vector3(1, 0.1, 1)), Vector3(15, 0, 0))  # (d) rod right through a plate
	_add("d_rod", _box(Vector3(0.04, 2, 0.04)), Vector3(15.1, 0, 0.1))
	_add("e_wall", cube, Vector3(20, 0, 0))  # (e) 5 mm sticker sunk into a wall
	_add("e_sticker", _box(Vector3(0.3, 0.3, 0.005)), Vector3(20, 0, 0.5))
	var two := SurfaceTool.new()  # (f) one mesh made of two boxes that pass into each other
	two.begin(Mesh.PRIMITIVE_TRIANGLES)
	two.append_from(cube, 0, Transform3D(Basis(), Vector3(0, 0, 0)))
	two.append_from(cube, 0, Transform3D(Basis(), Vector3(0.8, 0.3, 0.1)))
	_add("f_two", two.commit(), Vector3(25, 0, 0))
	# (g) a box in the empty corner of a shape welded from boxes: seen along x and along y, two touching faces lie in the
	# same place; counting them once would call the empty corner "inside".
	var ell := SurfaceTool.new()
	ell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [1.25, 1.75]:  # right column, two boxes side by side
		ell.append_from(_box(Vector3(0.5, 2, 1)), 0, Transform3D(Basis(), Vector3(x, 1, 0)))
	for y in [1.25, 1.75]:  # top bar, two boxes on each other
		ell.append_from(_box(Vector3(1, 0.5, 1)), 0, Transform3D(Basis(), Vector3(0.5, y, 0)))
	_add("g_ell", ell.commit(), Vector3(30, 0, 0))
	_add("g_box", _box(Vector3(0.4, 0.4, 0.4)), Vector3(30.5, 0.5, 0))
	root.add_child(_world)
	var audit := Audit.new({"min_depth_cm": 2.0, "flat_cm": 1.5})
	audit.collect(_world)
	var res := audit.run()
	var hits: Array = res["hits"]
	var found := {}
	for h in hits:
		var key: String = String(h["a"]).substr(0, 1) + String(h["b"]).substr(0, 1)
		found[key] = h["depth_cm"]
		print("  %s x %s %.1f cm" % [h["a"], h["b"], h["depth_cm"]])
	for k in ["bb", "cc", "ee", "gg"]:
		if found.has(k):
			return _fail("case %s must not be reported" % k[0])
	if not (res["contained"] as Array).is_empty():  # (g) would land here: the empty corner read as solid
		return _fail("case g: the empty corner counts as inside")
	for k in ["aa", "dd", "ff"]:
		if not found.has(k):
			return _fail("case %s missed" % k[0])
	if absf(found["aa"] - 10.0) > 1.0:
		return _fail("case a depth %.1f cm, expected 10" % found["aa"])
	if hits.size() != 3:
		return _fail("expected 3 hits, got %d" % hits.size())
	print("OVERLAP_AUDIT OK")
	quit(0)

func _fail(reason: String) -> void:
	print("OVERLAP_AUDIT FAIL: %s" % reason)
	quit(1)
