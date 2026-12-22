# Depot 6 signal box, weigher's hut, platform furniture, graveyard and growth from photos (#713): the baked pictures (size, palette colours
# only, at most 24), and that each of these places really wears them.
#   godot --headless --path godot -s res://test/depot6_old_photo_test.gd
extends SceneTree

const TEX := "res://textures/photo/"
var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	_run()

func _shaders(node: Node) -> Dictionary:
	var out := {}
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as ShaderMaterial
			if m != null:
				var id := m.shader.resource_path.get_file().get_basename()
				out[id] = int(out.get(id, 0)) + 1
	return out

func _run() -> void:
	var pal := {}
	for c in (Palette.new().get_script() as GDScript).get_script_constant_map().values():
		if c is Color:
			pal[(c as Color).to_html(false)] = true
	for n: String in ["old_floor", "old_timber", "old_cream", "old_felt", "old_glass", "old_silicate_clean", "old_silicate_soot1", "old_silicate_soot3", "old_silicate_damp2", "old_silicate_wash2", "growth_cards", "growth_bark"]:
		var img := (load(TEX + n + ".png") as Texture2D).get_image()
		_check(img.has_mipmaps(), n + " has no mipmaps: it would shimmer")
		_check(maxi(img.get_width(), img.get_height()) <= 512, n + " is bigger than 512 px")
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					seen[c.to_html(false)] = true
		_check(seen.size() <= 24, "%s has %d colours" % [n, seen.size()])
		for h in seen:
			_check(pal.has(h), "%s: #%s is not in the palette" % [n, h])
	root.get_node("Places").set("autostart", false)
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var box := _shaders(b.old_models["nastawnia"]["node"])
	for id in ["old_photo", "hall_wall_photo", "hall_concrete_photo", "wall_photo"]:
		_check(box.has(id), "the signal box has no %s: %s" % [id, box])
	var yard := _shaders(b.old_models["graveyard"]["node"])
	_check(int(yard.get("rolling_wear", 0)) == 13, "12 dead wagons and the loco should wear the rolling stock's paint: %s" % yard)
	_check(yard.has("old_photo"), "the stacks have no photo surface")
	_check(_shaders(b.zone_nodes["trees"]).keys() == ["growth_photo"], "groves: %s" % _shaders(b.zone_nodes["trees"]))
	_check(int(_shaders(b.zone_nodes["old"]).get("growth_photo", 0)) >= 6, "the graveyard growth is missing")
	var hut := b.zone_nodes["yard"].get_node_or_null("WeigherHut") as MeshInstance3D
	_check(hut != null and hut.mesh.get_surface_count() == 4, "the weigher's hut has no skin of its own")
	_check(b.zone_nodes["old"].get_node_or_null("PlatformFurniture") != null, "no benches and posts on the platform")
	if _fails.is_empty():
		print("DEPOT6_OLD_PHOTO OK (signal box %s)" % box)
	else:
		print("DEPOT6_OLD_PHOTO FAIL: ", "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
