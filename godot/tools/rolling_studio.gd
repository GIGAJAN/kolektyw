# One rail vehicle of depot 6 alone on a piece of track, in seconds instead of the minutes the whole depot takes (needs a window: quiet.py):
#   python3 godot/tools/quiet.py --resolution 960x540 -s res://tools/rolling_studio.gd -- shots=<folder>/<prefix> [v=covered] [model=0] [only=side,end] [grey] [raw]
# v = a kind of data/depot6/rolling.json, model = its variant; v=wreck = a wreck of the graveyard, model = its number in wrecks.json, or loco. grey = one plain grey paint: only the shape is left to judge.
# raw = without the PS1 picture (retro pass). Views ending in _torch are lit by the hand torch alone. Prints triangles and surfaces.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
# name -> [eye, what it looks at] in the vehicle's frame: z along, x across, y above the rail head
const VIEWS := {
	"side": [Vector3(-9.5, 1.9, 0.0), Vector3(0.0, 2.1, 0.0)],
	"far": [Vector3(-26.0, 1.6, -9.0), Vector3(0.0, 2.2, 0.0)],
	"quarter": [Vector3(-6.2, 1.9, -11.0), Vector3(0.0, 2.1, -2.6)],
	"quarter_back": [Vector3(6.2, 1.9, 11.0), Vector3(0.0, 2.1, 2.6)],
	"end": [Vector3(-1.6, 1.6, -11.5), Vector3(0.0, 2.2, -6.4)],
	"end_ladder": [Vector3(1.6, 1.6, 11.5), Vector3(0.0, 2.2, 6.4)],
	"bogie": [Vector3(-3.6, 0.7, -5.6), Vector3(-1.0, 0.65, -4.4)],
	"under": [Vector3(-3.4, 0.35, 0.6), Vector3(0.0, 0.8, 0.0)],
	"under_low": [Vector3(-1.9, 0.15, 1.9), Vector3(0.0, 0.75, -0.6)],
	"roof": [Vector3(-6.0, 7.2, -9.5), Vector3(0.0, 4.2, -1.5)],
	"coupling": [Vector3(-1.5, 1.5, -8.4), Vector3(-0.1, 1.0, -6.6)],
	"hatch": [Vector3(-3.0, 2.6, 3.0), Vector3(-1.5, 3.4, 4.2)],
	"wall_torch": [Vector3(-2.7, 1.45, 3.4), Vector3(-1.5, 1.9, 2.6)],
	"bogie_torch": [Vector3(-2.3, 1.2, -5.2), Vector3(-1.0, 0.6, -4.2)],
	"door_torch": [Vector3(-3.2, 1.45, 0.9), Vector3(-1.5, 2.2, 0.0)],
}

# other places to look from at the longer coach, the open, the tank and the flat wagon (flat_wheels and flat_rails use those of flat)
const MORE := {
	"tank": {
		"side": [Vector3(-8.6, 1.9, 0.0), Vector3(0.0, 2.1, 0.0)],
		"side2": [Vector3(8.6, 1.9, 0.0), Vector3(0.0, 2.1, 0.0)],
		"quarter": [Vector3(-6.0, 1.8, -9.2), Vector3(0.0, 2.1, -1.8)],
		"quarter_back": [Vector3(6.0, 1.8, 9.2), Vector3(0.0, 2.1, 1.8)],
		"end": [Vector3(-1.6, 1.6, -10.0), Vector3(0.0, 2.2, -5.4)],
		"dome": [Vector3(-3.6, 5.6, -3.0), Vector3(0.0, 4.0, 0.0)],
		"cradle": [Vector3(-3.6, 1.2, -2.6), Vector3(-0.8, 1.7, -1.3)],
		"low": [Vector3(-3.6, 0.6, 2.2), Vector3(0.0, 1.0, -0.2)],
		"dent": [Vector3(-4.6, 1.9, 5.2), Vector3(-1.2, 2.2, 3.4)],
		"wall_torch": [Vector3(-3.0, 1.45, -0.9), Vector3(-1.3, 2.2, -0.2)],
		"door_torch": [Vector3(-2.9, 1.45, -4.0), Vector3(-1.3, 1.8, -2.6)],
	},
	"flat": {
		"side": [Vector3(-10.0, 1.8, 0.0), Vector3(0.0, 1.3, 0.0)],
		"quarter": [Vector3(-5.6, 2.2, -10.0), Vector3(0.0, 1.2, -2.4)],
		"quarter_back": [Vector3(5.6, 2.2, 10.0), Vector3(0.0, 1.2, 2.4)],
		"top": [Vector3(-4.2, 4.0, -5.2), Vector3(0.0, 1.3, -0.8)],
		"top2": [Vector3(4.2, 4.0, 5.2), Vector3(0.0, 1.3, 0.8)],
		"end": [Vector3(-1.8, 1.7, -10.4), Vector3(0.0, 1.2, -6.4)],
		"flap": [Vector3(-3.4, 1.5, 1.2), Vector3(-1.4, 1.1, -0.6)],
		"low": [Vector3(-3.6, 0.6, 2.2), Vector3(0.0, 1.0, -0.2)],
		"wall_torch": [Vector3(-3.0, 1.6, 0.9), Vector3(-1.3, 1.3, -0.4)],
		"door_torch": [Vector3(-2.6, 1.7, -4.6), Vector3(-0.3, 1.4, -2.6)],
	},
	"coach": {
		"side": [Vector3(-16.0, 1.9, 0.0), Vector3(0.0, 2.1, 0.0)],
		"far": [Vector3(-32.0, 1.6, -14.0), Vector3(0.0, 2.2, 0.0)],
		"quarter": [Vector3(-6.6, 1.9, -17.0), Vector3(0.0, 2.0, -7.5)],
		"quarter_back": [Vector3(6.6, 1.9, 17.0), Vector3(0.0, 2.0, 7.5)],
		"end": [Vector3(-2.2, 1.7, -16.6), Vector3(0.0, 2.2, -11.8)],
		"end_ladder": [Vector3(2.2, 1.7, 16.6), Vector3(0.0, 2.2, 11.8)],
		"bogie": [Vector3(-3.9, 0.8, -10.0), Vector3(-1.0, 0.62, -8.5)],
		"drive": [Vector3(3.6, 0.7, 5.6), Vector3(1.0, 0.7, 7.0)],
		"under": [Vector3(-4.6, 0.45, -1.0), Vector3(0.0, 0.9, 0.6)],
		"under_low": [Vector3(4.4, 0.5, 1.0), Vector3(0.0, 0.9, 2.4)],
		"roof": [Vector3(-6.0, 7.2, -15.5), Vector3(0.0, 3.8, -6.5)],
		"roof_back": [Vector3(5.0, 6.4, 15.5), Vector3(0.0, 3.8, 8.0)],
		"windows": [Vector3(-3.6, 1.9, 6.6), Vector3(-1.4, 2.3, 4.6)],
		"number": [Vector3(-3.2, 2.2, 0.8), Vector3(-1.4, 3.2, -0.2)],
		"door": [Vector3(-3.8, 1.8, 12.6), Vector3(-1.4, 1.9, 11.0)],
		"door2": [Vector3(3.8, 1.8, -12.6), Vector3(1.4, 1.9, -11.0)],
		"wall_torch": [Vector3(-3.0, 1.45, 3.4), Vector3(-1.4, 2.1, 1.9)],
		"door_torch": [Vector3(-3.2, 1.45, 12.0), Vector3(-1.4, 2.1, 10.9)],
		"bogie_torch": [Vector3(-2.6, 1.2, -9.6), Vector3(-1.0, 0.6, -8.4)],
	},
	"wreck": {
		"side": [Vector3(-7.4, 1.7, 0.0), Vector3(0.0, 1.9, 0.0)],
		"side2": [Vector3(7.4, 1.7, 0.0), Vector3(0.0, 1.9, 0.0)],
		"quarter": [Vector3(-5.0, 1.8, -7.8), Vector3(0.0, 1.8, -1.4)],
		"quarter_back": [Vector3(5.0, 1.8, 7.8), Vector3(0.0, 1.8, 1.4)],
		"roof": [Vector3(-4.6, 6.6, -6.2), Vector3(0.0, 2.8, -0.4)],
		"roof_back": [Vector3(4.6, 6.6, 6.2), Vector3(0.0, 2.8, 0.4)],
		"bogie": [Vector3(-3.1, 0.75, -3.6), Vector3(-1.0, 0.65, -2.5)],
		"low": [Vector3(-3.4, 0.5, 2.0), Vector3(0.0, 1.0, -0.2)],
		"loco_side": [Vector3(-11.5, 2.4, 0.0), Vector3(0.0, 1.6, 0.0)],
		"loco_side2": [Vector3(11.5, 2.4, 0.0), Vector3(0.0, 1.6, 0.0)],
		"loco_front": [Vector3(-4.2, 2.2, -12.4), Vector3(0.0, 1.8, -6.6)],
		"loco_back": [Vector3(4.4, 2.4, 12.4), Vector3(0.0, 1.9, 6.0)],
		"loco_top": [Vector3(-4.6, 5.2, -2.0), Vector3(0.0, 1.8, -5.6)],
		"loco_wheels": [Vector3(-4.2, 1.2, -2.6), Vector3(-0.8, 0.8, -0.8)],
		"near": [Vector3(-3.6, 1.7, -1.6), Vector3(-0.4, 1.7, 0.6)],
		"near2": [Vector3(3.6, 1.7, 2.4), Vector3(0.4, 1.9, 0.6)],
		"wall_torch": [Vector3(-2.9, 1.45, 3.0), Vector3(-1.3, 1.9, 2.2)],
	},
	"open": {
		"inside": [Vector3(-2.6, 4.4, -4.6), Vector3(0.3, 1.9, -1.6)],
		"inside2": [Vector3(2.4, 4.4, 5.6), Vector3(-0.3, 1.9, 2.4)],
		"flaps": [Vector3(-3.3, 0.55, 1.6), Vector3(-0.8, 1.05, 0.2)],
		"door_torch": [Vector3(-1.0, 4.4, -7.6), Vector3(0.0, 1.8, -3.6)],
	},
}

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var arg := {"v": "covered", "model": "0", "shots": "", "only": ""}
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
	key.rotation_degrees = Vector3(-36, -128, 0)
	key.shadow_enabled = true
	world.add_child(key)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	var torch := SpotLight3D.new()  # the hand torch as the player has it (npc and place lights are left out)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	var src := player.find_child("Flashlight", true, false) as SpotLight3D
	for p in ["light_color", "light_energy", "spot_range", "spot_angle", "spot_attenuation", "spot_angle_attenuation"]:
		torch.set(p, src.get(p))
	player.free()
	torch.position = Vector3(0.15, -0.12, 0)
	cam.add_child(torch)

	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var rolling: Dictionary = GameData.load_data("depot6/rolling")
	var zone := Depot6Zone.new("studio", cfg, 0.0)
	if arg["v"] == "wreck":  # one of the graveyard's: model = its place in data/depot6/wrecks.json
		var made := Depot6Wrecks.loco() if arg["model"] == "loco" else Depot6Wrecks.model(int(arg["model"]))
		zone.custom_meshes.append({"mesh": made["mesh"], "pos": Vector3(0, float(cfg["tracks"]["railTop"]), 0), "yaw": 0.0, "radius": made["radius"], "tris": made["tris"], "name": "wreck"})
	else:
		Depot6Rolling._wagon(zone, Vector2.ZERO, Vector2(0, 1), atan2(-1.0, 0.0), rolling["kinds"][arg["v"]], cfg, int(arg["model"]))
	var vehicle := zone.finish(world, 0.0, 0.0)
	var rt := float(cfg["tracks"]["railTop"])
	vehicle.position.y = -rt
	_track(world)
	for mi: MeshInstance3D in vehicle.find_children("*", "MeshInstance3D", true, false):
		var tris := 0
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
			if arg.has("grey"):
				mi.set_surface_override_material(s, _plain(Palette.CONCRETE))
		print("STUDIO %s %s: %d triangles, %d surfaces, %s" % [arg["v"], mi.name, tris, mi.mesh.get_surface_count(), mi.mesh.get_aabb()])
	if not arg.has("raw"):
		var retro := RetroPass.new()
		world.add_child(retro)
		var c := RetroPass.for_place(GameData.load_data("retro")["RETRO"], "depot6")
		retro.set("_cfg", c)
		retro.call("_apply")
	var only: PackedStringArray = String(arg["only"]).split(",", false)
	var views := VIEWS.duplicate()
	views.merge(MORE.get(String(arg["v"]).get_slice("_", 0), {}), true)
	for id: String in views:
		if not only.is_empty() and id not in only:
			continue
		var night := id.ends_with("_torch")
		key.visible = not night
		torch.visible = night
		key.rotation_degrees.y = (128.0 if views[id][0].z <= 1.0 else 52.0) * (1.0 if views[id][0].x > 0.0 else -1.0)  # always from behind the eye, a bit aside
		env.environment.ambient_light_energy = 0.04 if night else 0.35
		cam.position = views[id][0]
		cam.look_at(views[id][1])
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s_%s.png" % [arg["shots"], id])
	print("ROLLING STUDIO OK")
	quit(0)

func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m

func _track(world: Node3D) -> void:
	var parts := [[Vector3(-30, -0.4, -30), Vector3(30, -0.18, 30), Palette.DIRT]]
	for s: float in [-0.8, 0.8]:
		parts.append([Vector3(s - 0.04, -0.12, -14), Vector3(s + 0.04, 0.0, 14), Palette.RUST])
	for i in 43:
		parts.append([Vector3(-1.3, -0.22, i * 0.65 - 13.8), Vector3(1.3, -0.12, i * 0.65 - 13.54), Palette.WOOD_DARK])
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[1] - p[0]
		b.material = _plain(p[2])
		mi.mesh = b
		mi.position = (p[0] + p[1]) * 0.5
		world.add_child(mi)
