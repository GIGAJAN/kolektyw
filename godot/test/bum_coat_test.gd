# The kloszard's painted coat (#1237): the two pictures are a fresh bake with mipmaps; every coat part of him, on foot and in
# the saddle, lies on them inside its own piece; the room colour is still on the cloth; only the hem is cut out; what it costs.
#   godot --headless --path godot -s res://test/bum_coat_test.gd
# Prints "BUM COAT OK" (exit 0) or "BUM COAT FAIL: <reason>" (exit 1).
extends SceneTree

const Coat := preload("res://scripts/npc/bum_coat.gd")
const Art := preload("res://scripts/npc/bum_coat_art.gd")

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame   # the tree is not ready inside _initialize
	var fresh := Art.paint()
	var pictures := [Coat.CLOTH, Coat.DIRT]
	for i in 2:
		var baked: Image = (load(pictures[i]) as Texture2D).get_image()
		_check(baked.has_mipmaps(), "%s has no mipmaps" % pictures[i])
		baked.clear_mipmaps()
		baked.convert(Image.FORMAT_RGBA8)
		var wrong := 0
		for y in Coat.SIZE:
			for x in Coat.SIZE:
				var a := baked.get_pixel(x, y)
				var b := (fresh[i] as Image).get_pixel(x, y)
				if absf(a.a - b.a) > 0.01 or (a.a > 0.0 and maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b)) > 0.01):
					wrong += 1
		_check(wrong == 0, "%s is not a fresh bake (%d pixels): run tools/bake_bum_coat.gd" % [pictures[i], wrong])

	var pieces: Array = [Coat.BODY, Coat.YOKE, Coat.LINING, Coat.PATCH, Coat.COLLAR, Coat.ZIP] + Coat.CROWNS + Coat.UNDER + Coat.SLEEVES + Coat.POCKETS
	for i in pieces.size():
		for j in i:
			_check(not (pieces[i] as Rect2i).intersects(pieces[j]), "pieces %d and %d of the picture overlap" % [i, j])
	var man := BumFigure.create(Palette.BRICK, 3)
	root.add_child(man)
	var on_foot := _look_at(man, pieces)
	_check(on_foot[0] >= 15, "only %d coat parts on foot" % on_foot[0])
	man.set_riding(true)
	var riding := _look_at(man, pieces)
	_check(riding[0] >= 8, "only %d coat parts in the saddle" % riding[0])
	man.queue_free()
	if _fails.is_empty():
		print("BUM COAT OK (on foot %d parts, %d triangles; in the saddle %d parts, %d triangles)" % (on_foot + riding))
		quit(0)
	else:
		print("BUM COAT FAIL: " + "; ".join(_fails))
		quit(1)

# The seen coat parts: how many, how many triangles; each triangle whole inside one piece of the picture.
func _look_at(man: BumFigure, pieces: Array) -> Array:
	var parts := 0
	var triangles := 0
	var astray := 0
	for n: Node in man.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m == null or m.albedo_texture != load(Coat.CLOTH):   # the rest of him: bum_kit_test.gd
				continue
			parts += 1
			_check(m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "soft pixels on the coat")
			var uv: PackedVector2Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV]
			triangles += uv.size() / 3
			for i in range(0, uv.size(), 3):
				var mid := (uv[i] + uv[i + 1] + uv[i + 2]) / 3.0 * Coat.SIZE
				mid.x = fposmod(mid.x, Coat.SIZE)
				var whole := false
				for r: Rect2i in pieces:
					if r.has_point(Vector2i(mid)):
						whole = true
						var round_it: bool = r.size.x == Coat.SIZE     # the body and the collar go all the way round
						for k in 3:
							var p := uv[i + k] * Coat.SIZE
							if p.y < r.position.y - 0.01 or p.y > r.end.y + 0.01 or (not round_it and (p.x < r.position.x - 0.01 or p.x > r.end.x + 0.01)):
								whole = false
				astray += 0 if whole else 1
	_check(astray == 0, "%d triangles of the coat reach out of their piece of the picture" % astray)
	return [parts, triangles]
