# The locomotives of depot 6 alone on a piece of track (needs a window: quiet.py); the sister of rolling_studio.gd, with views for a shunter
# and the VL10 with its bogies, jacks and props:
#   python3 godot/tools/quiet.py --resolution 960x540 -s res://tools/loco_studio.gd -- shots=<folder>/<prefix> [v=tgm|vl10] [only=a,b] [grey] [raw]
# grey = one plain paint: only the shape is left to judge. Views ending in _torch are lit by the hand torch alone.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
# name -> [eye, what it looks at]: x across, y above the rail head, z along
const VIEWS := {
	"tgm": {
		"side": [Vector3(7.8, 1.9, 0.0), Vector3(0.0, 2.05, 0.0)],
		"other": [Vector3(-7.8, 1.9, 0.0), Vector3(0.0, 2.05, 0.0)],
		"quarter": [Vector3(5.4, 1.9, 7.6), Vector3(0.0, 1.9, 0.6)],
		"back": [Vector3(5.2, 1.9, -7.6), Vector3(0.0, 2.0, -1.4)],
		"nose": [Vector3(1.4, 1.7, 8.2), Vector3(0.0, 1.9, 3.0)],
		"rods": [Vector3(3.6, 0.8, 0.6), Vector3(0.6, 0.75, -0.4)],
		"cab": [Vector3(4.2, 2.0, -3.6), Vector3(1.0, 2.3, -3.0)],
		"top": [Vector3(5.2, 6.2, 5.4), Vector3(0.0, 2.8, 0.2)],
		"glass": [Vector3(1.8, 3.6, 1.2), Vector3(0.4, 3.4, -1.9)],
		"plate_torch": [Vector3(3.0, 1.7, -1.6), Vector3(1.4, 2.3, -2.7)],
		"rods_torch": [Vector3(2.9, 1.5, 1.6), Vector3(0.9, 0.7, 0.0)],
		"plate": [Vector3(3.6, 2.3, -2.3), Vector3(1.4, 2.28, -2.64)],
		"plate_other": [Vector3(-3.6, 2.3, -2.3), Vector3(-1.4, 2.28, -2.64)],
		"louvres": [Vector3(4.2, 2.0, 2.4), Vector3(1.0, 2.0, 1.2)],
		"beam": [Vector3(1.2, 1.7, 7.2), Vector3(0.0, 1.2, 4.4)],
		"under": [Vector3(0.45, 0.1, 5.6), Vector3(0.75, 0.75, 1.5)],
		"far": [Vector3(18.0, 1.7, 14.0), Vector3(0.0, 1.9, 0.0)],
	},
	"vl10": {
		"side": [Vector3(-13.5, 1.9, -8.2), Vector3(0.0, 2.2, -8.2)],
		"whole": [Vector3(-19.0, 1.9, -16.0), Vector3(0.0, 2.0, 0.0)],
		"other": [Vector3(13.5, 1.9, -8.2), Vector3(0.0, 2.2, -8.2)],
		"front": [Vector3(1.6, 1.7, -22.0), Vector3(0.0, 2.2, -16.0)],
		"quarter": [Vector3(-6.0, 1.7, -21.5), Vector3(0.0, 2.1, -13.0)],
		"opened": [Vector3(-4.6, 1.7, -4.6), Vector3(-1.2, 2.2, -3.2)],
		"jacks": [Vector3(-6.4, 1.6, 1.0), Vector3(-0.6, 1.3, 5.4)],
		"bogie": [Vector3(-3.6, 1.6, 17.6), Vector3(0.0, 0.6, 21.7)],
		"props": [Vector3(-5.8, 1.6, 6.0), Vector3(-6.5, 0.4, 9.5)],
		"roof": [Vector3(-6.5, 7.6, -15.0), Vector3(0.0, 4.4, -8.5)],
		"bellows": [Vector3(-5.0, 1.7, -2.2), Vector3(0.0, 2.6, 0.4)],
		"side_torch": [Vector3(-3.2, 1.6, -10.4), Vector3(-1.5, 2.1, -12.2)],
		"cab_torch": [Vector3(-3.4, 1.6, -17.6), Vector3(-0.6, 2.2, -15.6)],
	},
}

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var arg := {"v": "tgm", "shots": "", "only": ""}
	for a in OS.get_cmdline_user_args():
		arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	await process_frame
	var world := Node3D.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # the camera jumps from view to view
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Palette.COAL.lerp(Palette.CONCRETE, 0.35)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Palette.CONCRETE_LIGHT
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 60.0
	world.add_child(key)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	var torch := SpotLight3D.new()  # the hand torch as the player has it
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	var src := player.find_child("Flashlight", true, false) as SpotLight3D
	for p in ["light_color", "light_energy", "spot_range", "spot_angle", "spot_attenuation", "spot_angle_attenuation"]:
		torch.set(p, src.get(p))
	player.free()
	torch.position = Vector3(0.15, -0.12, 0)
	cam.add_child(torch)
	var stand := Node3D.new()
	world.add_child(stand)
	if arg["v"] == "tgm":
		var mi := MeshInstance3D.new()
		mi.mesh = Depot6Tgm.model()["mesh"]
		mi.name = "Shunter"
		stand.add_child(mi)
	else:
		# the real builder on a straight track; turned so that z runs along the loco, section A (west) towards -z
		var cfg: Dictionary = GameData.load_data("depot6/shells")
		var zone := Depot6Zone.new("studio", cfg, 0.0)
		var tr: Variant = Depot6Tracks.find(GameData.load_data("depot6/tracks")["TRACKS"], "t6")
		var info: Dictionary = Depot6VL10.build(func(_h: Variant) -> Depot6Zone: return zone, [tr], cfg)
		var node := zone.finish(stand, 0.0, 0.0)
		Depot6VL10.attach_labels(node)
		var c: Vector2 = info["centre"]
		stand.transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(-c.x, -float(info["rt"]), -c.y))
	_track(world)
	for mi: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		var tris := 0
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
			if arg.has("grey"):
				mi.set_surface_override_material(s, _plain(Palette.CONCRETE))
		print("STUDIO %s: %d triangles, %d surfaces, %s" % [mi.name, tris, mi.mesh.get_surface_count(), mi.mesh.get_aabb()])
	if not arg.has("raw"):
		var retro := RetroPass.new()
		world.add_child(retro)
		retro.set("_cfg", RetroPass.for_place(GameData.load_data("retro")["RETRO"], "depot6"))
		retro.call("_apply")
	var only: PackedStringArray = String(arg["only"]).split(",", false)
	var views: Dictionary = VIEWS[arg["v"]]
	for id: String in views:
		if arg["shots"] == "" or not only.is_empty() and id not in only:
			continue
		var night := id.ends_with("_torch")
		key.visible = not night
		torch.visible = night
		var way: Vector3 = views[id][1] - views[id][0]
		key.rotation = Vector3(deg_to_rad(-36), atan2(-way.x, -way.z) + 0.65, 0)   # always from behind the eye, a bit aside
		env.environment.ambient_light_energy = 0.04 if night else 0.35
		cam.position = views[id][0]
		cam.look_at(views[id][1])
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s_%s.png" % [arg["shots"], id])
	print("LOCO STUDIO OK")
	quit(0)

func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m

func _track(world: Node3D) -> void:
	var parts := [[Vector3(-30, -0.4, -40), Vector3(30, -0.16, 40), Palette.DIRT]]
	for s: float in [-0.8, 0.8]:
		parts.append([Vector3(s - 0.04, -0.12, -28), Vector3(s + 0.04, 0.0, 28), Palette.RUST])
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[1] - p[0]
		b.material = _plain(p[2])
		mi.mesh = b
		mi.position = (p[0] + p[1]) * 0.5
		world.add_child(mi)
