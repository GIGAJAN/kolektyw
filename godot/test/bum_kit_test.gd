# Everything on the kloszard but his coat (#1237): the two pictures are a fresh bake with mipmaps, no two pieces overlap, no part
# of him is left in a flat colour, every triangle lies inside one piece, and where his hands hang inside the coat its hem has no
# hole for them to show through. Three seeds: each hat and beard.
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
	var seen := [0, 0, 0, 0]
	for look: int in [1, 3, 4, 15839]:
		var man := BumFigure.create(Palette.BRICK, look)
		root.add_child(man)
		var foot := _look_at(man, pieces)
		man.set_riding(true)
		seen = foot + _look_at(man, pieces)
		man.queue_free()
	if _fails.is_empty():
		print("BUM KIT OK (all of him: on foot %d surfaces, %d triangles; in the saddle %d surfaces, %d triangles)" % seen)
		quit(0)
	else:
		print("BUM KIT FAIL: " + "; ".join(_fails))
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
