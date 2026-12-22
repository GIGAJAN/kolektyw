# Pictures of the allotment sample (#827) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/plots_shots.gd -- out=<absolute folder> [only=wide,fence_2m] [bright] [mesh=card|wires] [walk]
# bright = the same picture with the ambient light at BRIGHT and no fog, to judge the surfaces (file name ends in _brightened). mesh = how the wire
# is drawn, for comparing: card = the plain hard cut, wires = real thin geometry, none = as in the game. walk = eight steps of 2 cm
# sideways at 15 m from the fence, prints how much the picture of the fence changes per step (flicker).
extends SceneTree

# name -> eye position, yaw, pitch, torch on
const VIEWS := {
	"wide": [Vector3(1.6, 1.7, 5.9), 13.0, -9.0, false],
	"shed_6m": [Vector3(0.6, 1.7, 3.6), 33.0, 0.0, false],
	"shed_planks_torch": [Vector3(-1.0, 1.7, -1.3), 62.0, -8.0, true],
	"shed_door_torch": [Vector3(-3.0, 1.7, 0.75), 3.0, -15.0, true],
	"shed_lock_torch": [Vector3(-3.55, 1.7, -0.25), 14.0, -40.0, true],
	"fence_2m_torch": [Vector3(-0.1, 1.7, -2.35), 0.0, -21.0, true],
	"fence_15m": [Vector3(0.8, 1.7, 10.6), 0.0, -2.0, false],
	"fence_15m_torch": [Vector3(0.8, 1.7, 10.6), 0.0, -2.0, true],
	"ground_tree_torch": [Vector3(2.5, 1.7, 1.9), -20.0, -11.0, true],
	"puddle_torch": [Vector3(-0.8, 1.7, 4.3), 22.0, -24.0, true],
}
const BRIGHT := 7.0
const CELL := 0.078  # metres between wires, as painted in plots_shapes.py

var _cam: Camera3D

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var bright := false
	var walk := false
	var mesh := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("mesh="):
			mesh = a.substr(5)
		bright = bright or a == "bright"
		walk = walk or a == "walk"
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var place := (load("res://scenes/places/plots_sample.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 40:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	if bright:
		var env := (place.get_node("WorldEnvironment") as WorldEnvironment).environment
		env.ambient_light_energy = BRIGHT
		env.fog_enabled = false
	_fence_as(place, mesh)
	paused = true  # the player's hands would drag the torch behind when the camera jumps
	var head := player.get_node("Head") as Node3D
	var torch := player.get_node("Head/Camera3D/Flashlight") as Node3D
	for v in VIEWS:
		if not only.is_empty() and not only.has(v):
			continue
		var s := VIEWS[v] as Array
		player.position = s[0] - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3]
		for i in 12:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s/%s%s%s.png" % [out, v, "" if mesh == "" else "_" + mesh, "_brightened" if bright else ""])
		print("SHOT %s draw_calls=%d primitives=%d" % [v, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if walk:
			await _walk(player)
	quit(0)

# How much the middle of the picture changes when the eye moves 2 cm: a steady fence changes little, a flickering one a lot.
func _walk(player: Node3D) -> void:
	var sum := 0.0
	var before: Image = null
	for step in 9:
		await process_frame
		await process_frame
		await process_frame
		var img := root.get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_NEAREST)
		if before != null:
			var n := 0
			var d := 0.0
			for y in range(int(img.get_height() * 0.44), int(img.get_height() * 0.56)):
				for x in range(int(img.get_width() * 0.40), int(img.get_width() * 0.60)):
					d += absf(img.get_pixel(x, y).get_luminance() - before.get_pixel(x, y).get_luminance())
					n += 1
			sum += d / n
		before = img
		player.position.x += 0.02
	print("WALK mean change per step: %.5f" % (sum / 8.0))

func _fence_as(place: Node, kind: String) -> void:
	var fence := place.get_node("Look/FenceCut") as MeshInstance3D
	if kind == "card":
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://materials/plots/fence.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		fence.material_override = m
	elif kind == "wires":
		fence.visible = false
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 0
		for way in [-1.0, 1.0]:
			var u := -1.6
			while u < 6.6:
				var a := Vector2(u, 0.0)
				var b := Vector2(u + way * 1.5, 1.5)
				u += CELL
				if minf(a.x, b.x) < 0.0 or maxf(a.x, b.x) > 5.0:
					continue
				var f := func(p: Vector2, dx: float) -> Vector3: return Vector3(-1.75 + p.x + dx, p.y + 0.05, -4.4)
				for q in [f.call(a, 0.0), f.call(b, 0.0), f.call(b, 0.0035), f.call(a, 0.0), f.call(b, 0.0035), f.call(a, 0.0035)]:
					st.set_normal(Vector3.BACK)
					st.add_vertex(q)
				n += 2
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = load("res://scripts/palette.gd").FENCE_GREY
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		place.add_child(mi)
		print("wires: %d triangles for 5 m" % n)
