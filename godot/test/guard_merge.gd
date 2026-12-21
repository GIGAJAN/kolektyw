# The merged guard and dog models (#594): a few mesh surfaces instead of ~150 pieces, not one triangle or
# corner lost, and every part the animation drives still there.
#   godot --headless --path godot -s res://test/guard_merge.gd
# Prints "GUARD MERGE OK" (exit 0) or "GUARD MERGE FAIL: <reason>" (exit 1).
extends SceneTree

const G := preload("res://scripts/npc/guard_gfx.gd")
const MAX_SURFACES := 20

var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

# What is under `node`: surfaces, triangles, and the box round all corners in `node`'s own space.
func _stats(node: Node3D) -> Dictionary:
	var surfaces := 0
	var tris := 0
	var box := AABB()
	var first := true
	var colours := {}
	var to_node := node.global_transform.affine_inverse()
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			surfaces += 1
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var index: Variant = arr[Mesh.ARRAY_INDEX]
			tris += (index.size() if index != null and index.size() > 0 else v.size()) / 3
			var xf := to_node * mi.global_transform
			for p in v:
				if first:
					box = AABB(xf * p, Vector3.ZERO)
					first = false
				else:
					box = box.expand(xf * p)
			var mat := mi.material_override as StandardMaterial3D
			if mat != null:
				colours[mat.albedo_color.to_html(false)] = true
			elif arr[Mesh.ARRAY_COLOR] != null:
				for c in arr[Mesh.ARRAY_COLOR] as PackedColorArray:
					colours[c.to_html(false)] = true
	return {"surfaces": surfaces, "tris": tris, "box": box, "colours": colours}

# Every triangle must still face the way its normal says (a mirrored part would be inside out).
func _inside_out(node: Node3D) -> int:
	var bad := 0
	for n in node.find_children("Merged*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size(), 3):
				# Godot's front faces are clockwise, so (c - a) x (b - a) points out.
				var face := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
				if face.length() > 1e-7 and face.normalized().dot(nrm[i]) < 0.0:
					bad += 1
	return bad

func _build(kind: String, merging: bool) -> Node3D:
	G.merging = merging
	var node: Node3D
	if kind == "dog":
		node = DogModel.new()
	else:
		var g := (load("res://scenes/npc/railway_guard.tscn") as PackedScene).instantiate() as RailwayGuard
		g.variant = kind
		node = g
	var t0 := Time.get_ticks_usec()
	root.add_child(node)
	if merging:
		print("  %s built in %.1f ms" % [kind, (Time.get_ticks_usec() - t0) / 1000.0])
	G.merging = true
	node.set_process(false)   # both copies must stand in the same pose
	return node

func _run() -> void:
	await process_frame
	for kind in GuardVariants.NAMES + ["dog"]:
		var plain := _build(kind, false)
		var merged := _build(kind, true)
		if kind == "dog":
			(plain as DogModel)._phase = 0.0
			(merged as DogModel)._phase = 0.0
			(plain as DogModel).advance(0.0)
			(merged as DogModel).advance(0.0)
		else:
			for g in [plain, merged]:
				(g as RailwayGuard)._t = 0.0   # the sway starts at a random time
				(g as RailwayGuard).advance(0.0)
		var a := _stats(plain)
		var b := _stats(merged)
		var bad := _inside_out(merged)
		print("%s: surfaces %d -> %d, triangles %d -> %d, colours %d -> %d, inside out %d" % [kind, a.surfaces, b.surfaces, a.tris, b.tris, a.colours.size(), b.colours.size(), bad])
		_check(b.surfaces <= MAX_SURFACES, "%s: %d surfaces, more than %d" % [kind, b.surfaces, MAX_SURFACES])
		_check(a.tris == b.tris, "%s: %d triangles, was %d" % [kind, b.tris, a.tris])
		_check((a.box as AABB).position.distance_to((b.box as AABB).position) < 0.001 and (a.box as AABB).size.distance_to((b.box as AABB).size) < 0.001,
			"%s: the shape moved: %s, was %s" % [kind, b.box, a.box])
		_check(a.colours.size() == b.colours.size() and a.colours.keys().all(func(c): return b.colours.has(c)), "%s: colours differ" % kind)
		_check(bad == 0, "%s: %d triangles are inside out" % [kind, bad])
		var parts: Dictionary = (merged as DogModel)._parts if kind == "dog" else (merged as RailwayGuard)._parts
		for key in (plain as DogModel)._parts if kind == "dog" else (plain as RailwayGuard)._parts:
			_check(parts.has(key), "%s: part %s is gone" % [kind, key])
			for p in (parts[key] if parts[key] is Array else [parts[key]]):
				if p is Node:
					_check(is_instance_valid(p) and (p as Node).is_inside_tree(), "%s: part %s is not in the model" % [kind, key])
		plain.queue_free()
		merged.queue_free()
		await process_frame
	if _fails.is_empty():
		print("GUARD MERGE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD MERGE FAIL: " + f)
		print("GUARD MERGE FAIL: %d problems" % _fails.size())
		quit(1)
