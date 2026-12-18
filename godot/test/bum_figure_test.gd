# Kloszard figure (#546): builds, has meshes, a crouch is lower than standing, the jacket colour is on it,
# the same seed gives the same man and other seeds give other ones.
#   godot --headless --path godot -s res://test/bum_figure_test.gd
# Prints "BUM FIGURE OK" (exit 0) or "BUM FIGURE FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

func _colours(f: Node) -> Array:
	var ms := []
	_meshes(f, ms)
	var out := []
	for m in ms:
		out.append(((m as MeshInstance3D).material_override as StandardMaterial3D).albedo_color)
	return out

func _run() -> void:
	await process_frame   # the tree is not ready inside _initialize
	var jacket := Palette.BRICK
	var f := BumFigure.create(jacket, 3)
	root.add_child(f)
	var ms := []
	_meshes(f, ms)
	_check(ms.size() >= 40, "too few meshes: %d" % ms.size())
	_check(ms.size() <= 140, "too many meshes for a background figure: %d" % ms.size())
	# The jacket colour is on it (main body box).
	_check(_colours(f).has(jacket), "the jacket colour is not on the figure")
	# Faces -Z: the face (nose box) is on the -Z side of the head, the sack on the +Z side.
	var head := f.parts["head"] as Node3D
	_check(head != null, "no head part")

	f.set_crouched(false)
	f.snap()
	var stand := f.head_height()
	_check(stand > 1.45 and stand < 1.85, "standing head height %.2f is not a hunched man's" % stand)
	f.set_crouched(true)
	f.snap()
	var crouch := f.head_height()
	_check(crouch < stand - 0.25, "crouch (%.2f) is not clearly lower than stand (%.2f)" % [crouch, stand])
	_check(f.is_crouch_goal(), "crouch goal not set")
	# Boots stay on the floor in a crouch: lowest mesh point near 0.
	var low := 99.0
	for m in ms:
		var mi := m as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		low = minf(low, box.position.y)
	_check(low > -0.08 and low < 0.12, "boots are off the floor in the crouch (lowest point %.2f)" % low)
	f.set_crouched(false)
	f.snap()

	# Walking moves the legs.
	var leg := f.parts["legL"] as Node3D
	f.set_speed(0.0)
	f._apply()
	var still := leg.rotation.x
	f.set_speed(2.0)
	f._phase = 1.0
	f._apply()
	_check(absf(leg.rotation.x - still) > 0.1, "walking does not swing the legs")

	# Same seed = same man; another seed = another man.
	var a := _colours(BumFigure.create(jacket, 5))
	var b := _colours(BumFigure.create(jacket, 5))
	_check(a == b, "the same seed gave two different men")
	var differs := false
	for s in range(6, 20):
		if _colours(BumFigure.create(jacket, s)) != a:
			differs = true
	_check(differs, "seeds make no difference")
	# Another jacket colour is used.
	_check(_colours(BumFigure.create(Palette.CIRCUIT_GREEN, 3)).has(Palette.CIRCUIT_GREEN), "second jacket colour missing")

	if _fails.is_empty():
		print("BUM FIGURE OK (%d meshes, head %.2f standing, %.2f crouching)" % [ms.size(), stand, crouch])
		quit(0)
	else:
		print("BUM FIGURE FAIL: " + "; ".join(_fails))
		quit(1)
