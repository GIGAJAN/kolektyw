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
	_hem_slanted()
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

# The same from every side: from points all over the skin of his hands a line goes to the eye of somebody behind him or before him,
# up to 60 degrees to either side, level with the hem (lower than anybody's eyes are when he crouches) or above it, while he stands and at four moments of the swing of his arms,
# and the same, up to 45 degrees to either side, while he crouches and at four moments of a walk in a crouch. It may reach the eye past the
# coat, but not through a gap in the hem: behind a gap there must be cloth. Faces turned away from the eye are not drawn, so they hide nothing.
func _hem_slanted() -> void:
	var man := BumFigure.create(Palette.BRICK, 7919)
	root.add_child(man)
	man.set_process(false)
	var holes: Image = (load(Coat.CLOTH) as Texture2D).get_image()
	for crouched: bool in [false, true]:
		_hem_lines(man, holes, crouched)
	man.queue_free()

func _hem_lines(man: BumFigure, holes: Image, crouched: bool) -> void:
	var lines := 0
	var gaps := 0
	var seen := 0
	var widest := 45 if crouched else 60
	man.set_crouched(crouched)
	for moment in 5:
		man.set_speed(0.0 if moment == 0 else 4.0)
		man.snap()
		man.set("_phase", (moment - 1) * PI / 2.0 + 0.3)
		man.call("_apply")
		var cloth := []    # every triangle near the hem: [a, b, c, normal, their places on the picture or null]
		var skin := []
		var up_of_coat := (man.parts["upper"] as Node3D).global_basis.y   # he bends in a crouch and the coat with him
		for mi: MeshInstance3D in man.find_children("*", "MeshInstance3D", true, false):
			var at := man.global_transform.affine_inverse() * mi.global_transform
			var a := mi.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var hand := false
			for tag: String in ["armL", "armR"]:
				var arm := man.parts[tag] as Node3D
				hand = hand or arm.is_ancestor_of(mi) and mi.get_parent() != arm and not mi.material_override.albedo_color == Palette.CONCRETE
			var coat: bool = (mi.material_override as StandardMaterial3D).albedo_texture == load(Coat.CLOTH)
			for i in range(0, v.size(), 3):
				var t := [at * v[i], at * v[i + 1], at * v[i + 2]]
				var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()      # which way it faces, however it is lit
				if hand:
					for p: Vector3 in [(t[0] + t[1]) / 2.0, (t[1] + t[2]) / 2.0, (t[0] + t[2]) / 2.0, (t[0] + t[1] + t[2]) / 3.0, t[0] * 0.9 + t[1] * 0.05 + t[2] * 0.05, t[1] * 0.9 + t[0] * 0.05 + t[2] * 0.05, t[2] * 0.9 + t[1] * 0.05 + t[0] * 0.05, t[0] * 0.6 + t[1] * 0.2 + t[2] * 0.2, t[1] * 0.6 + t[0] * 0.2 + t[2] * 0.2]:
						skin.append([p, n])
				elif minf(minf(t[0].y, t[1].y), t[2].y) < 1.15:
					var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
					var on_body := coat and uv[i].y * Coat.SIZE < Coat.BODY.end.y and absf((man.global_basis * n).dot(up_of_coat)) < 0.7
					cloth.append([t[0], t[1], t[2], n, [uv[i], uv[i + 1], uv[i + 2]] if on_body else null])
		var frayed := cloth.filter(func(t: Array) -> bool: return t[4] != null)
		var whole := cloth.filter(func(t: Array) -> bool: return t[4] == null)
		for way in 2:
			for turn in range(-widest, widest + 1, 15 if crouched else 10):
				for up: float in [0.0, 12.0, 25.0, 40.0]:
					var eye := Vector3.BACK.rotated(Vector3.RIGHT, deg_to_rad(-up)).rotated(Vector3.UP, deg_to_rad(turn) + way * PI)
					for q: Array in skin:
						if (q[1] as Vector3).dot(eye) <= 0.01:
							continue
						lines += 1
						var gap := false
						var shut := false
						for t: Array in frayed:
							var hit := _through(q[0], eye, t)
							if hit != Vector3.INF:
								var px := ((t[4][0] * hit.x + t[4][1] * hit.y + t[4][2] * hit.z) as Vector2) * Coat.SIZE
								if holes.get_pixelv(Vector2i(px.posmod(Coat.SIZE))).a < 0.5:
									gap = true
								else:
									shut = true
									break
						if not gap or shut:
							continue
						gaps += 1
						if not whole.any(func(t: Array) -> bool: return _through(q[0], eye, t) != Vector3.INF):
							seen += 1
	print("the torn hem, %s: %d lines from the skin of his hands to an eye, %d cross a gap, %d of them see the skin" % ["crouched" if crouched else "upright", lines, gaps, seen])
	_check(gaps > 50 and seen == 0, "%s, the skin of his hands is seen through the torn hem on %d of %d lines" % ["crouched" if crouched else "upright", seen, gaps])

# Where a line from `from` to an eye that way crosses a triangle turned towards the eye: its three shares, or INF.
func _through(from: Vector3, eye: Vector3, t: Array) -> Vector3:
	if (t[3] as Vector3).dot(eye) <= 0.0001:
		return Vector3.INF
	var a: Vector3 = t[0]
	var e1: Vector3 = t[1] - a
	var e2: Vector3 = t[2] - a
	var h := eye.cross(e2)
	var d := e1.dot(h)
	if absf(d) < 1e-9:
		return Vector3.INF
	var s := from - a
	var u := s.dot(h) / d
	if u < 0.0 or u > 1.0:
		return Vector3.INF
	var q := s.cross(e1)
	var v := eye.dot(q) / d
	if v < 0.0 or u + v > 1.0 or e2.dot(q) / d < 0.0005:
		return Vector3.INF
	return Vector3(1.0 - u - v, u, v)

# Each sole: the old box to 1 cm, flat, at the old height, wider than the upper, 2.5 cm thick; the toe low, the heel a step; the
# leg thick at the hip, thin over the boot. [what, sole's width and length, radius, length of a bone]
func _legs() -> void:
	for q: Array in [["on foot", Vector2(0.165, 0.31), BumFigure.LEG_R, BumFigure.LEG_LEN / 2.0], ["in the saddle", Vector2(0.130, 0.29), 0.082, 0.40]]:
		for side: float in [1.0, -1.0]:
			var r: float = q[2]
			var parts := [Kit.sole(q[1], side), Kit.boot(q[1], side), Kit.thigh(q[3], r, side, 8), Kit.shin(q[3], r, side, 8, q[3])]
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
