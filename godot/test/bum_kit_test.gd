# Everything on the kloszard but his coat (#1237): the two pictures are a fresh bake with mipmaps, no two pieces overlap, no part
# of him is left in a flat colour, every triangle lies inside one piece, and where his hands hang inside the coat its hem has no
# hole for them to show through. No flat end of a cylinder or a ball is a star of wedges, the sides of his eyes are his face. His legs taper and his
# boots are boots with soles of the size and height they always had (#1237, stage 3). Three seeds: each hat and beard.
#   godot --headless --path godot -s res://test/bum_kit_test.gd
# Prints "BUM KIT OK" (exit 0) or "BUM KIT FAIL: <reason>" (exit 1).
extends SceneTree

const Coat := preload("res://scripts/npc/bum_coat.gd")
const CoatArt := preload("res://scripts/npc/bum_coat_art.gd")
const Kit := preload("res://scripts/npc/bum_kit.gd")
const KitArt := preload("res://scripts/npc/bum_kit_art.gd")

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok and not _fails.has(why):
		_fails.append(why)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame   # the tree is not ready inside _initialize
	var fresh := KitArt.paint()
	var pictures := [Kit.CLOTH, Kit.DIRT]
	for i in 2:
		var baked: Image = (load(pictures[i]) as Texture2D).get_image()
		_check(baked.has_mipmaps(), "%s has no mipmaps" % pictures[i])
		_check(baked.get_size() == Kit.SIZE and Vector2(Kit.SIZE) == Coat.KIT_SIZE, "%s is not %s" % [pictures[i], Kit.SIZE])
		baked.clear_mipmaps()
		baked.convert(Image.FORMAT_RGBA8)
		var wrong := 0
		for y in baked.get_height():
			for x in baked.get_width():
				var a := baked.get_pixel(x, y)
				var b := (fresh[i] as Image).get_pixel(x, y)
				if absf(a.a - b.a) > 0.01 or (a.a > 0.0 and maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b)) > 0.01):
					wrong += 1
		_check(wrong == 0, "%s is not a fresh bake (%d pixels): run tools/bake_bum_coat.gd" % [pictures[i], wrong])
	var pieces := Kit.pieces()
	for i in pieces.size():
		_check(Rect2i(Vector2i.ZERO, Kit.SIZE).encloses(pieces[i]), "piece %d is off the picture" % i)
		for j in i:
			_check(not (pieces[i] as Rect2i).intersects(pieces[j]), "pieces %s and %s overlap" % [pieces[i], pieces[j]])
	_hem()
	_legs()
	var seen := [0, 0, 0, 0]
	for look: int in [1, 3, 4, 15839]:
		var man := BumFigure.create(Palette.BRICK, look)
		root.add_child(man)
		_eyes(man)
		var foot := _look_at(man, pieces)
		man.set_riding(true)
		seen = foot + _look_at(man, pieces)
		man.queue_free()
	if _fails.is_empty():
		print("BUM KIT OK (all of him: on foot %d surfaces, %d triangles; in the saddle %d surfaces, %d triangles)" % seen)
		quit(0)
	else:
		print("BUM KIT FAIL: " + "; ".join(_fails.slice(0, 8)) + (" and %d more" % (_fails.size() - 8) if _fails.size() > 8 else ""))
		quit(1)

# His hands (x 0.245 to 0.415, swinging forwards and back) are behind the front, the sides and the back of the skirt.
func _hem() -> void:
	var cloth: Image = (load(Coat.CLOTH) as Texture2D).get_image()
	var holes := 0
	for x in Coat.BODY.size.x:
		var u := (x + 0.5) / Coat.BODY.size.x * Coat.ROUND
		u = minf(u, Coat.ROUND - u)
		if u > 0.21 and u < 0.78:
			for y in Coat.BODY.size.y:
				holes += 1 if cloth.get_pixel(x, y).a < 0.5 else 0
	_check(holes == 0, "%d holes in the hem where his hands hang" % holes)

# Each sole: the old box to 1 cm, flat, at the old height, wider than the upper, 2.5 cm thick; the toe low, the heel a step; the
# leg thick at the hip, thin over the boot. [what, sole's width and length, radius, length of a bone, the boot's raised front]
func _legs() -> void:
	for q: Array in [["on foot", Vector2(0.165, 0.31), BumFigure.LEG_R, BumFigure.LEG_LEN / 2.0, BumFigure.BOOT_RAISED], ["in the saddle", Vector2(0.130, 0.29), 0.082, 0.40, 0.0]]:
		for side: float in [1.0, -1.0]:
			var r: float = q[2]
			var parts := [Kit.sole(q[1], side), Kit.boot(q[1], side, q[4]), Kit.thigh(q[3], r, side, 8), Kit.shin(q[3], r, side, 8, q[3])]
			var meshes := parts.map(func(mi: MeshInstance3D) -> Mesh: return mi.mesh)
			for mi: MeshInstance3D in parts:
				mi.free()
			var sole: AABB = meshes[0].get_aabb()
			_check(absf(sole.size.x - q[1].x) < 0.01 and absf(sole.size.z - q[1].y) < 0.01 and absf(sole.get_center().x) < 0.005 and absf(sole.get_center().z - 0.04) < 0.005, "%s the sole is %s" % [q[0], sole])
			_check(absf(sole.position.y + 0.1125) < 0.001 and absf(sole.size.y - 0.025) < 0.001, "%s the sole is %.4f to %.4f under the ankle" % [q[0], sole.position.y, sole.end.y])
			var flat := 0
			for v: Vector3 in meshes[0].get_meta("arrays")[0]:
				flat += 1 if absf(v.y + 0.1125) < 0.0005 else 0
			_check(flat > 40, "%s only %d corners of the sole stand on the ground" % [q[0], flat])
			var boot: Mesh = meshes[1]
			_check(boot.get_aabb().size.x < sole.size.x, "%s the boot is wider than its sole" % q[0])
			_check(_reach(boot, 1, Vector2(0.14, 0.2), 2) < _reach(boot, 1, Vector2(-0.06, 0.05), 2) - 0.03, "%s the toe is as high as the instep" % q[0])
			var thigh: Mesh = meshes[2]
			var shin: Mesh = meshes[3]
			var wide := [_reach(thigh, 2, Vector2(-0.1, 0.02), 1), _reach(shin, 2, Vector2(-0.03, 0.01), 1), _reach(shin, 2, Vector2(-0.68, -0.58) * q[3], 1), _reach(shin, 2, Vector2(-0.95, -0.78) * q[3], 1)]
			_check(wide[0] > wide[1] * 1.05 and wide[1] > wide[2] * 1.2 and wide[3] > wide[2] * 1.2, "%s the leg does not taper: hip, knee, shin, cloth on the boot %s" % [q[0], wide])

# The furthest corner along one axis of those whose other coordinate `by` lies in a stretch.
func _reach(mesh: Mesh, axis: int, stretch: Vector2, by: int) -> float:
	var out := -9.0
	for v: Vector3 in mesh.get_meta("arrays")[0]:
		if v[by] >= stretch.x and v[by] <= stretch.y:
			out = maxf(out, v[axis])
	return out

# Where many triangles meet in one point of a flat or nearly flat end (a cylinder's lid, the top of a ball), that point must be one
# place on the picture (two at a seam, a third where a lid begins): wrapped round it, each wedge has its own and the lid is a pinwheel. Returns how many ends.
func _stars(arrays: Array, mi: MeshInstance3D) -> int:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var meet := {}
	for i in v.size():
		var key := Vector3i((v[i] * 5000.0).round())
		if not meet.has(key):
			meet[key] = []
		meet[key].append(i)
	var ends := 0
	for key: Vector3i in meet:
		for first: int in meet[key]:
			var wedges: Array = meet[key].filter(func(i: int) -> bool: return n[i].dot(n[first]) > 0.7)
			if wedges.size() < 6:
				continue
			var places := {}
			var thin := 0
			for i: int in wedges:
				places[Vector2i((uv[i] * 512.0).round())] = true
				var t := i - i % 3
				var real := (v[t + 1] - v[t]).cross(v[t + 2] - v[t]).length() * Coat.PPM * Coat.PPM
				thin += 1 if absf((uv[t + 1] - uv[t]).cross(uv[t + 2] - uv[t])) * 512.0 * 512.0 < real * 0.05 else 0
			_check(places.size() <= 3 and thin == 0, "a star of %d wedges (%d places, %d flat) on an end of %s (%s, at %s)" % [wedges.size(), places.size(), thin, mi.name, mi.get_parent().name, Vector3(key) / 5000.0])
			ends += 1
			break
	return ends

# The boxes of his eyes stand out of his face: the sides must be the painted skin in its true size, not one stretched rim.
func _eyes(man: BumFigure) -> void:
	var eyes := 0
	for mi: MeshInstance3D in (man.parts["head"] as Node3D).find_children("*", "MeshInstance3D", true, false):
		if not mi.mesh.get_aabb().size.is_equal_approx(Vector3(0.045, 0.030, 0.03)):
			continue
		eyes += 1
		_check((mi.material_override as StandardMaterial3D).albedo_color == _skin_of(man), "his eyelids are not in the colour of his face")
		var a := mi.mesh.surface_get_arrays(0)
		for i in range(0, a[Mesh.ARRAY_VERTEX].size(), 3):
			if (a[Mesh.ARRAY_NORMAL][i] as Vector3).z > 0.7:
				continue
			var at: Vector2 = a[Mesh.ARRAY_TEX_UV][i] * Vector2(Kit.SIZE)
			var b: Vector2 = a[Mesh.ARRAY_TEX_UV][i + 1] * Vector2(Kit.SIZE)
			var c: Vector2 = a[Mesh.ARRAY_TEX_UV][i + 2] * Vector2(Kit.SIZE)
			_check(Rect2(Kit.HEAD).has_point((at + b + c) / 3.0) and absf((b - at).cross(c - at)) > 20.0, "a side of his eye is a flat colour, not his face")
	_check(eyes == 2, "%d eyes" % eyes)

func _skin_of(man: BumFigure) -> Color:
	return man.get("_look")["skin"]

# All the seen surfaces and their triangles.
func _look_at(man: BumFigure, pieces: Array) -> Array:
	var surfaces := 0
	var triangles := 0
	var kit: Texture2D = load(Kit.CLOTH)
	for n: Node in man.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			var arrays := mi.mesh.surface_get_arrays(s)
			surfaces += 1
			triangles += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			_stars(arrays, mi)
			_check(m.detail_enabled, "%s under %s is a flat colour" % [mi.name, mi.get_parent().name])
			if m.albedo_texture != kit:
				continue
			_check(m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "soft pixels")
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			for i in range(0, uv.size(), 3):
				var mid := (uv[i] + uv[i + 1] + uv[i + 2]) / 3.0 * Vector2(Kit.SIZE)
				var whole := false
				for r: Rect2i in pieces:
					if Rect2(r).has_point(mid):
						whole = true
						for k in 3:
							whole = whole and Rect2(r).grow(0.01).has_point(uv[i + k] * Vector2(Kit.SIZE))
				_check(whole, "a triangle of the kit reaches out of its piece")
	return [surfaces, triangles]
