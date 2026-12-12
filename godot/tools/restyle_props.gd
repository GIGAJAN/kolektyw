# Restyles the CC0 prop packs for our game (see data/props.json and docs/MOODBOARD.md section 5).
#   godot --headless --path godot -s res://tools/restyle_props.gd
# Reads the raw downloads from res://_local_assets (never committed; .gdignore keeps Godot from importing them),
# and for each listed prop: 1) pulls the colours toward grey and darker (faded), 2) snaps EVERY texel to the nearest
# moodboard palette colour (so the packs' bright greens and pinks become rust, wood, concrete and guard green),
# 3) sets the size in metres and puts the origin at the bottom centre, 4) saves godot/props/<pack>/<name>.glb
# and the size of each prop in godot/props/props_index.json (used for box colliders). Re-runnable.
extends SceneTree

# Moodboard section 2 colours the props may use (dark steel, rust, planks, concrete, moss, guard green, straw, paper).
const PALETTE := ["2b2d27", "14160f", "5a3a26", "5a4632", "41352a", "3e3022", "4a3f2e", "332c24", "8a4a35",
	"8f8d84", "5f5d56", "6a675e", "55534c", "7a786f", "8a9174", "4a4f3f", "4f5a45", "3d4232",
	"7a6c44", "a7adaf", "3a3d36"]
const FADE := 0.55   # how much colour is kept (1 = untouched); the packs are much more colourful than our cellar
var _darken := 0.7

var _pal: Array[Color] = []

func _init() -> void:
	for h in PALETTE:
		_pal.append(Color(h))
	var cfg := JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json")) as Dictionary
	var index := {}
	for pack in cfg:
		if pack.begins_with("_"):
			continue
		var pc := cfg[pack] as Dictionary
		_darken = float(pc.get("darken", 0.7))
		for pname in pc["props"]:
			var size := _convert(pack, pname, String(pc["dir"]), pc["props"][pname] as Dictionary)
			if size != Vector3.ZERO:
				index["%s/%s" % [pack, pname]] = [snappedf(size.x, 0.01), snappedf(size.y, 0.01), snappedf(size.z, 0.01)]
	var f := FileAccess.open("res://props/props_index.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(index, "  "))
	f.close()
	print("RESTYLE OK: %d props" % index.size())
	quit()

func _convert(pack: String, pname: String, pattern: String, c: Dictionary) -> Vector3:
	var path := ProjectSettings.globalize_path(pattern % ([pname, pname] if pattern.count("%s") == 2 else [pname]))
	var scene: Node
	var state: GLTFState
	var doc: GLTFDocument
	if path.ends_with(".fbx"):
		state = FBXState.new()
		doc = FBXDocument.new()
	else:
		state = GLTFState.new()
		doc = GLTFDocument.new()
	if doc.append_from_file(path, state, 0, path.get_base_dir()) != OK:
		push_error("cannot read " + path)
		return Vector3.ZERO
	scene = doc.generate_scene(state)
	var done := {}
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null or done.has(mat):
				continue
			done[mat] = true
			_restyle_material(mat)
	# AABB of everything in the scene's own space, then scale and put the bottom centre at the origin.
	var box := _scene_aabb(scene)
	var axis := {"x": 0, "y": 1, "z": 2}[String(c["axis"])] as int
	var k := float(c["metres"]) / box.size[axis]
	var holder := Node3D.new()
	holder.name = pname
	holder.add_child(scene)
	scene.owner = holder
	scene.name = "Model"
	holder.scale = Vector3.ONE * k
	scene.position = Vector3(-(box.position.x + box.size.x / 2.0), -box.position.y, -(box.position.z + box.size.z / 2.0))
	_set_owner(scene, holder)
	var st2 := GLTFState.new()
	var d2 := GLTFDocument.new()
	d2.append_from_scene(holder, st2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://props/%s" % pack))
	d2.write_to_filesystem(st2, ProjectSettings.globalize_path("res://props/%s/%s.glb" % [pack, pname]))
	var size := box.size * k
	holder.free()
	print("%s/%s -> %.2f x %.2f x %.2f m" % [pack, pname, size.x, size.y, size.z])
	return size

func _set_owner(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_set_owner(ch, o)

func _scene_aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != root.get_parent():
			if n is Node3D:
				t = (n as Node3D).transform * t
			n = n.get_parent()
		# t now includes root's own transform; the glb root should not move the model, so drop it
		var a := t * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box

func _restyle_material(mat: StandardMaterial3D) -> void:
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.metallic_specular = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var tex := mat.albedo_texture
	if tex != null:
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var cache := {}
		for y in img.get_height():
			for x in img.get_width():
				var p := img.get_pixel(x, y)
				var key := p.to_rgba32()
				if not cache.has(key):
					cache[key] = _nearest(_fade(p), p.a)
				img.set_pixel(x, y, cache[key])
		var t2 := ImageTexture.create_from_image(img)
		t2.resource_name = tex.resource_name
		mat.albedo_texture = t2
		mat.albedo_color = Color.WHITE
	else:
		mat.albedo_color = _nearest(_fade(mat.albedo_color), mat.albedo_color.a)

func _fade(c: Color) -> Color:
	var g := c.get_luminance()
	return Color(lerpf(g, c.r, FADE), lerpf(g, c.g, FADE), lerpf(g, c.b, FADE)) * _darken

func _nearest(c: Color, alpha: float) -> Color:
	var best := _pal[0]
	var bd := 1e9
	for p in _pal:
		# redmean-ish weights: the eye is most sensitive to green
		var d := 2.0 * pow(p.r - c.r, 2) + 4.0 * pow(p.g - c.g, 2) + 3.0 * pow(p.b - c.b, 2)
		if d < bd:
			bd = d
			best = p
	return Color(best.r, best.g, best.b, alpha)
