class_name Depot6Moon
extends RefCounted
# The moon of depot 6 (#648): the disc in the sky, the moonlight and the painted window patches all take their direction and
# strength from data/depot6/lamps.json "moon", so shadows always fall away from the moon you see. The numbers in depot6.tscn
# are only what the editor shows.

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")

static func numbers() -> Dictionary:
	return GameData.load_data("depot6/lamps")["moon"]

## From the ground towards the moon. yaw is counted like the player's: 0 looks -z, 90 looks -x.
static func direction() -> Vector3:
	var m := numbers()
	var yaw := deg_to_rad(float(m["yaw"]))
	var up := deg_to_rad(float(m["height"]))
	return Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))

## The way the moonlight travels.
static func travel() -> Vector3:
	return -direction()

static func apply(map: Node) -> void:
	var m := numbers()
	var light := map.get_node_or_null("Moon") as DirectionalLight3D
	if light != null:
		light.basis = Basis.looking_at(travel())
		light.light_energy = float(m["energy"])
		light.light_color = (Pal as GDScript).get_script_constant_map()[String(m["color"])]
		light.shadow_enabled = true
		light.shadow_blur = float(m["shadowBlur"])
		light.directional_shadow_max_distance = float(m["shadowDistance"])
		light.directional_shadow_mode = {1: DirectionalLight3D.SHADOW_ORTHOGONAL, 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS}[int(m["shadowSplits"])]
	var we := map.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment.sky != null:
		var sky := we.environment.sky.sky_material as ShaderMaterial
		var d: Dictionary = m["disc"]
		sky.set_shader_parameter("moon_dir", direction())
		sky.set_shader_parameter("moon_size", float(d["size"]))
		sky.set_shader_parameter("moon_pixels", float(d["pixels"]))
		sky.set_shader_parameter("moon_dirt", float(d["dirt"]))
		sky.set_shader_parameter("moon_vis", float(d["vis"]))
		sky.set_shader_parameter("moon_cloud_max", float(d["cloudMax"]))
		sky.set_shader_parameter("moon_halo", 0.0)
