# A light haze of dust motes around the player (cheap GPUParticles3D, ~100 specks). They are lit like everything else,
# so they are nearly invisible in the dark and catch the flashlight and the lamps. Follows the player; settings from
# data/place_setup.json under <place id>/"dust": {amount, box [x,y,z], size, colour (a Palette name), alpha, drift [x,y,z], lifetime}.
extends GPUParticles3D

const GameData := preload("res://scripts/game_data.gd")
const PALETTE_PATH := "res://scripts/palette.gd"  # colours are looked up by name, from data

@export var place_id := ""

var _follow: Node3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # follows the player per drawn frame (#701)
	var cfg := (GameData.load_data("place_setup").get(place_id, {}) as Dictionary).get("dust", {}) as Dictionary
	if cfg.is_empty():
		return
	var box := cfg["box"] as Array
	var drift := Vector3(cfg["drift"][0], cfg["drift"][1], cfg["drift"][2])
	var palette := load(PALETTE_PATH) as GDScript
	var colour: Color = palette.get_script_constant_map()[String(cfg["colour"])]
	colour.a = float(cfg["alpha"])

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(box[0], box[1], box[2]) * 0.5
	pm.direction = drift.normalized()
	pm.spread = 40.0
	pm.initial_velocity_min = drift.length() * 0.5
	pm.initial_velocity_max = drift.length() * 1.5
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true  # a slow wobble, so the motes do not drift in straight lines
	pm.turbulence_noise_strength = 0.3
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	process_material = pm

	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.roughness = 1.0
	var quad := QuadMesh.new()
	var size := float(cfg["size"])
	quad.size = Vector2(size, size)
	quad.material = mat
	draw_pass_1 = quad

	amount = int(cfg["amount"])
	lifetime = float(cfg["lifetime"])
	preprocess = lifetime  # the air is already dusty when you arrive
	local_coords = false
	visibility_aabb = AABB(-Vector3(box[0], box[1], box[2]), Vector3(box[0], box[1], box[2]) * 2.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = true
	_follow = get_parent().get_node_or_null("Player") as Node3D

func _process(_delta: float) -> void:
	if _follow != null:
		global_position = _follow.global_position + Vector3(0.0, 1.5, 0.0)
