# Loading screen pictures (#1172), step 1 of 2: photographs the real models of a place in separate layers, which
# tools/bake_loading_art.py then lights and paints into godot/materials/loading/<place>.png. Needs a window:
#   python godot/tools/quiet.py --resolution 768x432 -s res://tools/bake_loading_art.gd -- <place> <folder for the layers> [views=<name,name>]
# views= : only looks for a camera: one plain picture of each view in "scout" of data/loading_art.json ({name: {at, fov}}, add it while looking).
# Layers of a picture: albedo (paint without light), empty (the same without the people), depth, and one lit picture for every entry of "lights" (that light alone, hard shadows).
# With "stage3d" (the allotments) tools/loading_garden_stage.gd first lays the place out anew, and one more layer, ids, says which pixel belongs to what.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DEPTH_SHADER := "shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, cull_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float far_m;
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float d = clamp(sqrt(-v.z / v.w / far_m), 0.0, 1.0) * 255.0;  // the root keeps the near metres fine in 16 bits
	ALBEDO = lin(vec3(floor(d) / 255.0, fract(d), 0.0));
}"

var _scene: Node3D
var _cam: Camera3D
var _env: Environment
var _out := ""

func _initialize() -> void:
	_run()

func _run() -> void:
	seed(1)
	var args := OS.get_cmdline_user_args()
	var place := String(args[0])
	_out = String(args[1])
	var cfg: Dictionary = GameData.load_data("loading_art")[place]
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("GameState").state["minutes"] = float(cfg.get("clock", 1320))
	Depot6Guards.dog_seed = 1  # the same men with the same dogs on the same spots every time
	Depot6Guards.dog_chance_override = 1.0
	Depot6Guards.roll_places = false
	root.disable_3d = true  # nothing is drawn while the place is built and the guards wait for their mesh: much faster
	_scene = (load("res://scenes/places/%s.tscn" % cfg["scene"]) as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	var player := _scene.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 90:
		await process_frame
	if cfg.has("stage"):  # the allotments' elevator, built as far as this
		_scene.get_node("ElevatorSite").call("set_stage", int(cfg["stage"]))
	for i in 5:
		await process_frame
	paused = true
	_stage(player)
	if "nodes" in args:
		_scene.print_tree_pretty()
	for n: String in cfg.get("hide", []):
		var gone := _scene.get_node_or_null(n) as Node3D
		if gone == null:
			push_error("loading art: nothing to hide at %s" % n)
		else:
			gone.visible = false
	for f: Dictionary in cfg.get("figures", []):
		_put(f)
	var garden: RefCounted = null
	if cfg.has("stage3d"):  # a place that has to be laid out anew for its picture
		garden = (load("res://tools/loading_garden_stage.gd") as GDScript).new()
		garden.call("build", _scene, cfg["stage3d"])
	root.disable_3d = false
	var only := ""
	for a in args:
		if a.begins_with("views="):
			only = a.substr(6)
	if only != "":
		for l: Dictionary in cfg["lights"]:
			_light(l)
		for n: String in cfg["scout"]:
			if only == "all" or n in only.split(","):
				_look(cfg["scout"][n])
				await _shot("scout_" + n)
		_end()
		return
	_look(cfg["camera"])
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	await _shot("albedo")
	root.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	var quad := _depth_quad(float(cfg["far"]))
	await _shot("depth")
	quad.queue_free()
	for l: Dictionary in cfg["lights"]:
		var light := _light(l)
		await _shot("light_" + String(l["name"]))
		light.queue_free()
	for f: Dictionary in cfg.get("figures", []):  # the same picture without the people: the difference is their outline
		(_scene.find_child(String(f["node"]), true, false) as Node3D).visible = false
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	await _shot("empty")
	if garden != null:
		garden.call("show_ids", _scene)
		await _shot("ids")
	_end()

# The farm never comes back from quit() with software Vulkan; every picture is on the disk by now.
func _end() -> void:
	OS.kill(OS.get_process_id())

# Everything of the game that is not the place itself goes away: hands, HUD, screen effects, every light, fog and distance fading.
func _stage(player: Node3D) -> void:
	player.visible = false
	_scene.process_mode = Node.PROCESS_MODE_DISABLED  # nothing may switch its own lamps on again
	for n in root.find_children("*", "CanvasLayer", true, false):
		n.free()
	for n in _scene.find_children("*", "Light3D", true, false):
		(n as Light3D).visible = false
	for n in _scene.find_children("*", "GPUParticles3D", true, false):
		(n as Node3D).visible = false
	for n in _scene.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = 0.0
		(n as GeometryInstance3D).visibility_range_begin = 0.0
	if "cells" in _scene:
		for c in _scene.cells.cells:
			(c["interior"] as Node3D).visible = true
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.0
	(_scene.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment = _env
	_cam = Camera3D.new()
	_cam.environment = _env
	_scene.add_child(_cam)
	_cam.make_current()
	root.scaling_3d_scale = 1.0

func _look(v: Dictionary) -> void:
	var at: Array = v["at"]
	_cam.position = Vector3(at[0], at[1], at[2])
	_cam.rotation_degrees = Vector3(at[4], at[3], v.get("roll", 0.0))
	_cam.fov = float(v["fov"])
	_cam.far = 400.0

func _put(f: Dictionary) -> void:
	var n := _scene.find_child(String(f["node"]), true, false) as Node3D
	if n == null:
		push_error("loading art: no node %s" % f["node"])
		return
	n.global_position = Vector3(f["at"][0], f["at"][1], f["at"][2])
	n.rotation.y = deg_to_rad(float(f["yaw"]))
	n.visible = true
	if f.has("dog"):
		var dog := n.get_node("Dog") as Node3D
		dog.global_position = Vector3(f["dog"]["at"][0], f["dog"]["at"][1], f["dog"]["at"][2])
		dog.rotation.y = deg_to_rad(float(f["dog"]["yaw"]))
		n.reset_physics_interpolation()
		dog.reset_physics_interpolation()
		dog.call("_draw_leash")

func _light(l: Dictionary) -> Node3D:
	if l["kind"] == "ambient":
		var none := Node3D.new()
		_scene.add_child(none)
		_env.ambient_light_energy = float(l["energy"])
		none.tree_exiting.connect(func() -> void: _env.ambient_light_energy = 0.0)
		return none
	var light: Light3D
	if l["kind"] == "sun":
		light = DirectionalLight3D.new()
		(light as DirectionalLight3D).directional_shadow_max_distance = 160.0
	elif l["kind"] == "spot":
		light = SpotLight3D.new()
		(light as SpotLight3D).spot_range = float(l["range"])
		(light as SpotLight3D).spot_angle = float(l["angle"])
		(light as SpotLight3D).spot_attenuation = float(l["fall"])
	else:
		light = OmniLight3D.new()
		(light as OmniLight3D).omni_range = float(l["range"])
		(light as OmniLight3D).omni_attenuation = float(l["fall"])
	light.light_energy = float(l["energy"])
	light.shadow_enabled = true
	light.shadow_blur = 0.0
	light.light_specular = 0.0
	_scene.add_child(light)
	if l.has("at"):
		light.position = Vector3(l["at"][0], l["at"][1], l["at"][2])
	light.rotation_degrees = Vector3(l.get("pitch", 0.0), l.get("yaw", 0.0), 0.0)
	return light

func _depth_quad(far_m: float) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = DEPTH_SHADER
	m.set_shader_parameter("far_m", far_m)
	q.material_override = m
	q.extra_cull_margin = 16384.0
	_cam.add_child(q)
	q.position.z = -1.0
	return q

func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	var t := Time.get_ticks_msec()
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("LAYER %s %dx%d (%d ms)" % [name, root.size.x, root.size.y, t])
