# The foreman's gallery of depot 6 wears photo surfaces (#608, #648): the baked pictures (512 px, mipmaps, palette colours only, at most
# 24), and nothing of the gallery, its stairs, ladder or booth is left in a flat colour or an old ps1 / js material.
#   godot --headless --path godot -s res://test/depot6_gallery_photo_test.gd
# How: every triangle of the built map whose middle lies inside the space of the deck, handrails, posts, stairs or booth must have a photo shader.
# Prints "DEPOT6_GALLERY_PHOTO OK" (exit 0) or "DEPOT6_GALLERY_PHOTO FAIL: ..." (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TEX := "res://textures/photo/"
var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _pictures(c: Dictionary) -> void:
	var pal := {}
	for col in (Palette.new().get_script() as GDScript).get_script_constant_map().values():
		if col is Color:
			pal[(col as Color).to_html(false)] = true
	for f: String in (c["pictures"] as Array) + (c["paint"] as Array):
		var img := (load(TEX + f + ".png") as Texture2D).get_image()
		_check(img.has_mipmaps(), f + " has no mipmaps: it would shimmer")
		_check(img.get_width() == 512 and img.get_height() == 512, f + " is not 512 px")
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				seen[img.get_pixel(x, y).to_html(false)] = true
		var foreign := seen.keys().filter(func(h: String) -> bool: return not pal.has(h))
		_check(seen.size() <= 24, "%s has %d colours" % [f, seen.size()])
		_check(foreign.is_empty(), "%s: %d colours outside the palette" % [f, foreign.size()])

func _box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> AABB:
	return AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0)).grow(0.005)

# The space each part fills, from the map's data.
func _spaces() -> Dictionary:
	var lv: Dictionary = GameData.load_data("depot6/levels")
	var lc: Dictionary = GameData.load_data("depot6/shells")["levels"]
	var out := {}
	for e: Dictionary in lv["ELEVATED"]:
		if e["id"] != "galLok":
			continue
		var r := Depot6Levels.rect(e["rect"])
		var h := float(e["h"])
		var t := float(lc["rail"]["t"])
		var ps := float(lc["post"])
		var top := h + float(lc["rail"]["h"])
		out["deck"] = _box(r.position.x, r.end.x, h - float(lc["slabT"]), h, r.position.y, r.end.y)
		out["rail z0"] = _box(r.position.x, r.end.x, h, top, r.position.y, r.position.y + t)
		out["rail z1"] = _box(r.position.x, r.end.x, h, top, r.end.y - t, r.end.y)
		out["rail x1"] = _box(r.end.x - t, r.end.x, h, top, r.position.y, r.end.y)
		out["posts z0"] = _box(r.position.x, r.end.x, 1.0, h - 0.2, r.position.y, r.position.y + ps)
		out["posts z1"] = _box(r.position.x, r.end.x, 1.0, h - 0.2, r.end.y - ps, r.end.y)
	for s: Dictionary in lv["STAIRS_UP"]:
		if s["id"] in ["stGalW", "stGalE"]:
			var r := Depot6Levels.rect(s["rect"])
			out[s["id"]] = _box(r.position.x, r.end.x, 0.05, float(s["to"]), r.position.y, r.end.y)
	var b: Dictionary = GameData.load_data("depot6/interiors")["halls"]["halaLok"]["booth"]
	var f := float(b["floor"])
	out["booth"] = _box(float(b["x0"]) - 0.1, float(b["x1"]) + 0.1, f, f + float(b["wallH"]) + float(b["roofT"]), float(b["z0"]) - 0.1, float(b["z1"]) + 0.1)
	return out

# Under a flight stand things of the hall: only a band round the slope is the stairs. stGalW climbs along +z, stGalE along -x.
func _on_flight(id: String, p: Vector3) -> bool:
	for s: Dictionary in GameData.load_data("depot6/levels")["STAIRS_UP"]:
		if s["id"] == id:
			var r := Depot6Levels.rect(s["rect"])
			var t := (p.z - r.position.y) / r.size.y if s["up"] == "+z" else (r.end.x - p.x) / r.size.x
			return absf(p.y - t * float(s["to"])) < 0.3
	return false

func _photo(mat: Material) -> bool:
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.get_file().ends_with("_photo.gdshader")

func _run() -> void:
	var c := GameData.load_data("gallery_photo")
	_pictures(c)
	root.get_node("Places").set("autostart", false)
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var spaces := _spaces()
	var hits := {}   # part -> triangles with the gallery's own shader
	var bad := {}    # "part: material" -> triangles
	var kinds := {}
	var meshes := 0
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or ["Player", "Loot"].has(String(b.get_path_to(mi)).get_slice("/", 0)):  # not the map
			continue
		if String(b.get_path_to(mi)).contains("/%s/" % MoonPatches.NAME):  # light overlays copied from the walkway's shape, not walkway surfaces; the walkway underneath is still checked
			continue
		var xf := mi.global_transform
		var whole := xf * mi.get_aabb()
		if not spaces.values().any(func(a: AABB) -> bool: return a.intersects(whole)):
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			var own: bool = mat is ShaderMaterial and (mat as ShaderMaterial).shader == Depot6GalleryPhoto.SHADER
			if own:
				meshes += 1
				for uv: Vector2 in arr[Mesh.ARRAY_TEX_UV]:
					kinds[c["kinds"][roundi(uv.x)]] = true
			for i in range(0, (idx as PackedInt32Array).size() if idx != null else v.size(), 3):
				var m := (v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0 if idx != null else (v[i] + v[i + 1] + v[i + 2]) / 3.0
				m = xf * m
				for part: String in spaces:
					if not (spaces[part] as AABB).has_point(m) or (part.begins_with("stGal") and not _on_flight(part, m)):
						continue
					if own:
						hits[part] = int(hits.get(part, 0)) + 1
					elif not _photo(mat):
						var key := "%s: %s %s" % [part, b.get_path_to(mi), mat.resource_path if mat != null and mat.resource_path != "" else str(mat)]
						bad[key] = int(bad.get(key, 0)) + 1
	for part: String in spaces:
		_check(int(hits.get(part, 0)) > 0, part + " has no photo surface")
	for k: String in c["kinds"]:
		if k == "locker":  # worn only in the workshops' service rooms (#606)
			continue
		_check(kinds.has(k), "nothing is dressed as '%s'" % k)
	for k: String in bad:
		_check(false, "%d triangles without a photo surface in %s" % [bad[k], k])
	_check(meshes == 4, "%d gallery meshes (want steel of the loco hall, steel of the workshops, booth, ladder)" % meshes)  # all walkways of one hall are one mesh since #896
	print("gallery triangles per part: ", hits)
	if _fails.is_empty():
		print("DEPOT6_GALLERY_PHOTO OK (%d meshes, %d kinds of surface)" % [meshes, kinds.size()])
	else:
		print("DEPOT6_GALLERY_PHOTO FAIL: ", "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
