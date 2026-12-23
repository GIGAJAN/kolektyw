# The two working sheds on the allotments (#832), and the anvil behind the stove shed (#836): puts their baked look on the site and adds what works in them: colliders, the
# paraffin lamp, the smoke, the stove and the stripping bench. Both stations are the cellar's own (stove_station.gd, strip_station.gd):
# the same burn, the same minigame, and the same copper, because the stash is in the save and not in a place. The cellar keeps its own.
# Numbers: data/plots/sheds.json. Called by plots_site.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const StoveStation := preload("res://scripts/stove_station.gd")
const StripStation := preload("res://scripts/strip_station.gd")
const ScrapStation := preload("res://scripts/scrap_station.gd")
const Merge := preload("res://scripts/plots/plots_merge.gd")
const SHADOWS := preload("res://scripts/plots/plots_layers.gd").BENCH_SHED  # own render layer: only it throws its lamp's shadow (#1001)
const ANVIL := preload("res://scripts/plots/plots_layers.gd").ANVIL  # what the lamp over the anvil throws a shadow of
const PropModel := preload("res://scripts/dismantle_model.gd")
const SHADOW_FROM := 0.25  # embers (0.12) light too little to be worth the draw calls of their shadow
const LOOKS := {"stove": preload("res://places/plots/shed_stove_look.scn"), "bench": preload("res://places/plots/shed_bench_look.scn")}

var lamp: OmniLight3D
var lit := true:  # from dusk to dawn (plots_daylight.gd, #979)
	set(on):
		lit = on
		if lamp != null:
			lamp.visible = on
			_glass.emission_energy_multiplier = 1.0 if on else 0.0
			_glass.albedo_color = _clear if on else Pal.CAB_GLASS
		if work != null:
			work.visible = on
			_work_glass.emission_enabled = on
var smoke: CPUParticles3D
var work: OmniLight3D  # the lantern on the back wall of the stove shed, over the anvil (#1049)
var _work_glass: StandardMaterial3D

var _cfg: Dictionary
var _stove: Node3D
var _smoke_left := 0.0
var _smoke_gone := 0.0   # when the last puff has dissolved
var _clear: Color        # the lamp glass as it is painted
var _glass: StandardMaterial3D
var _noise := FastNoiseLite.new()
var _t := 0.0

static func build(site: Node3D) -> void:
	var s: Node3D = new()
	s.name = "Sheds"
	s._cfg = GameData.load_data("plots/sheds")
	site.add_child(s)
	s._stations(site)

# From a shed's own frame to the site's.
static func place(shed: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(shed["ry"]))), Vector3(shed["at"][0], 0, shed["at"][1]))

func _ready() -> void:
	for title: String in LOOKS:
		var shed := Node3D.new()
		shed.name = title.capitalize()
		shed.transform = place(_cfg[title])
		add_child(shed)
		shed.add_child((LOOKS[title] as PackedScene).instantiate())
		for b: Dictionary in _cfg[title]["bodies"]:
			_body(shed, b)
	_glass = (get_node("Bench/Look/LampGlass") as MeshInstance3D).material_override as StandardMaterial3D
	_clear = _glass.albedo_color
	_lamp(_cfg["bench"]["lamp"])
	_smoke(_cfg["stove"])

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _color(title: String) -> Color:
	return (Pal as GDScript).get_script_constant_map()[title]

func _body(shed: Node3D, b: Dictionary) -> void:
	var box := BoxShape3D.new()
	box.size = _v(b["box"])
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.name = String(b["name"])
	body.position = _v(b["at"])
	body.add_child(shape)
	shed.add_child(body)

func _lamp(c: Dictionary) -> void:
	lamp = OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = _v(c["at"])
	lamp.light_color = _color(c["color"])
	lamp.light_energy = float(c["light"]["energy"])
	lamp.omni_range = float(c["light"]["range"])
	lamp.omni_attenuation = float(c["light"]["attenuation"])
	lamp.light_specular = 0.0
	lamp.shadow_enabled = true  # the walls keep it in: outside only the gaps and the open front show it
	lamp.shadow_caster_mask = SHADOWS
	for g: GeometryInstance3D in get_node("Bench").find_children("*", "GeometryInstance3D", true, false):
		g.layers |= SHADOWS
	get_node("Bench").add_child(lamp)
	_noise.seed = int(_cfg["bench"]["seed"])
	_noise.frequency = 1.0

# From across the garden nobody can tell the shadow, and it costs 28 draw calls. (Light3D.distance_fade_shadow does not save them here:
# measured, the pictures are still drawn.)
func _near(what: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam == null or cam.global_position.distance_to(what.global_position) < float(_cfg["near_m"])

# Both are children of the site, as in the cellar.
func _stations(site: Node3D) -> void:
	var s: Dictionary = _cfg["stove"]["stove"]
	_stove = StoveStation.new()
	_stove.name = "Stove"
	_stove.set("box_centre", _v(s["box_centre"]))
	_stove.set("light_position", _v(s["light_position"]))
	_stove.transform = _spot("stove", s)
	site.add_child(_stove)
	for g: GeometryInstance3D in _stove.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = float(_cfg["small_things_m"])  # ten small meshes: from across the garden the drum in the look is enough
	# The torch and anvil (#1033), hot work: out in the open behind the stove shed. It brings its own anvil on a stump.
	var scrap: Node3D = ScrapStation.new()
	scrap.name = "ScrapStation"
	scrap.set("with_model", true)
	scrap.transform = _spot("stove", _cfg["stove"]["anvil"])
	site.add_child(scrap)
	_lantern(scrap)
	Merge.merge(scrap.get_node("AnvilProp")).visibility_range_end = float(_cfg["small_things_m"])
	var b: Dictionary = _cfg["bench"]["bench"]
	var strip: Node3D = StripStation.new()
	strip.name = "StripBench"
	strip.set("box_centre", _v(b["box_centre"]))
	strip.transform = _spot("bench", b)
	site.add_child(strip)
	for g: GeometryInstance3D in strip.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= SHADOWS

# A paraffin lantern on a nail in the wall, so that you see the anvil at night (#1049). Its tin and wire are one mesh, not the anvil's:
# that one is on a sheet of its own and is changed when level 2 is bought (#1050).
func _lantern(scrap: Node3D) -> void:
	var c: Dictionary = _cfg["stove"]["anvil"]["lamp"]
	var n := PropModel.node(scrap)
	n.name = "Lantern"
	n.position = _v(c["at"])
	n.rotation_degrees = Vector3(3.0, 20.0, 5.0)
	var tin := PropModel.mat(Pal.STEEL_DARK, Pal.RUST, 0.45, 0.6)
	PropModel.drum(n, 0.062, 0.05, Vector3(0, -0.105, 0), tin, 0.055, 8)   # the tank
	PropModel.drum(n, 0.05, 0.03, Vector3(0, 0.085, 0), tin, 0.028, 8)     # the chimney
	PropModel.drum(n, 0.02, 0.035, Vector3(0, 0.115, 0), tin, 0.024, 8)
	for s: float in [-1.0, 1.0]:  # the two side tubes and the handle
		PropModel.box(n, Vector3(0.011, 0.2, 0.011), Vector3(0.062 * s, -0.005, 0), tin)
		PropModel.box(n, Vector3(0.066, 0.008, 0.008), Vector3(0.03 * s, 0.185, 0), tin).rotation.z = -0.6 * s
	PropModel.box(n, Vector3(0.24, 0.02, 0.02), Vector3(0.10, 0.205, 0), tin)  # the nail it hangs on
	Merge.merge(n).visibility_range_end = float(_cfg["small_things_m"])
	_work_glass = StandardMaterial3D.new()
	_work_glass.albedo_color = Pal.CAB_GLASS
	_work_glass.roughness = 0.85
	_work_glass.emission = _color(c["color"])
	_work_glass.emission_enabled = true
	var glass := MeshInstance3D.new()
	glass.name = "LanternGlass"
	var shape := CylinderMesh.new()
	shape.top_radius = 0.032
	shape.bottom_radius = 0.042
	shape.height = 0.145
	shape.radial_segments = 8
	shape.rings = 1
	glass.mesh = shape
	glass.material_override = _work_glass
	glass.position = n.position
	glass.rotation = n.rotation
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.visibility_range_end = float(_cfg["small_things_m"])
	scrap.add_child(glass)
	work = OmniLight3D.new()
	work.name = "WorkLamp"
	work.position = n.position + _v(c["light"]["off"])
	work.light_color = _color(c["color"])
	work.light_energy = float(c["light"]["energy"])
	work.omni_range = float(c["light"]["range"])
	work.omni_attenuation = float(c["light"]["attenuation"])
	work.light_specular = 0.0
	work.shadow_enabled = true  # or it would shine through the wall into the shed
	work.shadow_caster_mask = ANVIL
	work.distance_fade_enabled = true  # like the lamp in the lean-to
	work.distance_fade_begin = 45.0
	work.distance_fade_length = 10.0
	scrap.add_child(work)
	for g: GeometryInstance3D in get_node("Stove/Look").find_children("*", "GeometryInstance3D", true, false):
		g.layers |= ANVIL

func _spot(shed: String, c: Dictionary) -> Transform3D:
	return place(_cfg[shed]) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(c["ry"]))), Vector3(c["at"][0], 0, c["at"][1]))

# ---- smoke over the pipe: hard-edged puffs that are eaten away from the rim as they rise, no soft fog

func _smoke(shed: Dictionary) -> void:
	var c: Dictionary = shed["smoke"]
	smoke = CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position = Vector3(-float(shed["size"][0]) * 0.5 - float(shed["pipe"]["out"]) - 0.13, float(shed["pipe"]["top"]) + 0.05, float(shed["stove"]["at"][1]) + 0.03)
	smoke.emitting = false
	smoke.amount = int(c["puffs"])
	smoke.lifetime = float(c["seconds"])
	smoke.use_fixed_seed = true
	smoke.seed = int(shed["seed"])
	smoke.local_coords = false
	smoke.direction = Vector3.UP
	smoke.spread = 9.0
	smoke.initial_velocity_min = float(c["rise"]) * 0.8
	smoke.initial_velocity_max = float(c["rise"]) * 1.2
	smoke.gravity = Vector3(c["wind"][0], 0.0, c["wind"][1])
	smoke.angle_max = 360.0
	smoke.angular_velocity_max = 14.0
	smoke.angular_velocity_min = -14.0
	var born := float(c["size"][0])
	var grow := Curve.new()
	grow.add_point(Vector2(0, born / float(c["size"][1])))
	grow.add_point(Vector2(1, 1))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0.5))
	smoke.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * float(c["size"][1])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _puff(int(shed["seed"]), _color(c["color"]))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	quad.material = mat
	smoke.mesh = quad
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_node("Stove").add_child(smoke)

# One puff, 24 px: blotches of the smoke's colour; alpha says how long each pixel holds out before it is gone.
static func _puff(own: int, ink: Color) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = own
	n.frequency = 0.13
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var k := n.get_noise_2d(x, y)
			var r := Vector2(x - 11.5, y - 11.5).length() / 12.0
			var tone := 0.75 + 0.25 * roundf(1.0 + 2.0 * n.get_noise_2d(x + 50.0, y))
			img.set_pixel(x, y, Color(ink.r * tone, ink.g * tone, ink.b * tone, clampf(1.25 - r * 0.85 + k * 0.9, 0.0, 1.0) if r + k * 0.5 < 0.85 else 0.0))
	return ImageTexture.create_from_image(img)

# A wick in a draught, as in the lean-to; and smoke for as long as the stove works, and a while after.
func _process(delta: float) -> void:
	_t += delta
	var c: Dictionary = _cfg["bench"]["lamp"]
	var k := 1.0 + float(c["flicker"]) * _noise.get_noise_1d(_t * float(c["speed"]))
	k -= float(c["dip"]) * smoothstep(0.30, 0.55, _noise.get_noise_1d(1000.0 + _t * float(c["dips"]) * 4.0))
	lamp.light_energy = float(c["light"]["energy"]) * k
	lamp.shadow_enabled = _near(lamp)
	if work != null:
		work.light_energy = float(_cfg["stove"]["anvil"]["lamp"]["light"]["energy"]) * k
		work.shadow_enabled = _near(work)
	_glass.emission_energy_multiplier = k if lit else 0.0
	if _stove == null:
		return
	if _stove.get("burning"):
		_smoke_left = float(_cfg["stove"]["smoke"]["after"])
	var fire: Light3D = _stove.get("fire").light
	fire.shadow_enabled = fire.light_energy > SHADOW_FROM and _near(fire)
	_smoke_left = maxf(0.0, _smoke_left - delta)
	smoke.emitting = _smoke_left > 0.0
	if smoke.emitting:
		_smoke_gone = _t + smoke.lifetime
	smoke.visible = _t < _smoke_gone
