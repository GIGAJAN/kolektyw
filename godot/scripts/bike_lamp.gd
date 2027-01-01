# The dynamo lamp of the folding bike (#1182): a bottle dynamo rubbing the front tyre feeds the lamp on the front.
# No wheel turning, no light: dark when the bike stands or nobody rides, weak and wavering when slow, steady from
# flickerBelowSpeed on and brighter with speed up to lampFullSpeed. There is nothing in a 1980s dynamo to store light, so it is dark as soon as you stop
# (eased over easeSeconds, only so that it does not pop).
#   - the dynamo, its wire and tape: one mesh from the bike add-ons' picture (bike_hitch_art.gd "dynamo");
#   - the lit glass: a flat unshaded patch over the lens that fills in by a few dithered steps, never a halo;
#   - one real SpotLight3D, only while somebody rides, set up as the hand torch is (player.gd _setup_flashlight): no
#     shadows, so it costs one light without a shadow pass. It looks where the BIKE's front looks and leans with it.
# A child of the bike model's leaning mesh, standing where the front stands: turned on the kickstand, turning with
# the bar when ridden (so the light looks where the front wheel points). Stealth is not told about it (player_stealth.gd finds lamps by itself, but the rider is behind this one's
# cone): whether guards see it is a later task. Numbers: data/bike.json LAMP. Test: test/bike_lamp_test.gd.
extends Node3D

const Bike := preload("res://scripts/folding_bike.gd")
const Art := preload("res://scripts/bike_hitch_art.gd")
const GameData := preload("res://scripts/game_data.gd")
const SEED := 1182
const GLASS_R := 0.034              # the lit patch: just inside the lamp's rim on the model (0.036 m)
# The scissor that lets the dither's cells through: at the full step nearly all of them; kept off 0 and 1, where a scissor misbehaves.
const SCISSOR_FULL := 0.97
const SCISSOR_RANGE := [0.02, 0.99]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var cfg: Dictionary
var ride: Node              # ride_bike.gd: its `speed` and `rider` are all this reads
var light: SpotLight3D      # null while nobody rides
var level := 0.0            # 0..1, what the speed gives, eased
var flicker := 0.0          # 0..1 of the light lost this tick
var _glow: MeshInstance3D
var _glass: StandardMaterial3D
var _noise := FastNoiseLite.new()
var _t := 0.0

# On a bike model built by folding_bike.gd; `rider_of` is its ride_bike.gd. Safe to call twice.
static func attach(bike_model: Node3D, rider_of: Node) -> Node3D:
	var host := bike_model.get_node_or_null("Look") as Node3D
	if host == null:
		return null
	if host.has_node("Lamp"):
		return host.get_node("Lamp") as Node3D
	var lamp: Node3D = (load("res://scripts/bike_lamp.gd") as GDScript).new()
	lamp.name = "Lamp"
	lamp.set("ride", rider_of)
	host.add_child(lamp)
	return lamp

func _ready() -> void:
	cfg = GameData.load_data("bike")["LAMP"]
	_noise.seed = SEED
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	var dynamo := MeshInstance3D.new()
	dynamo.name = "Dynamo"
	dynamo.mesh = Art._mesh("dynamo")
	dynamo.material_override = Art._material()
	dynamo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dynamo)
	_glow = MeshInstance3D.new()
	_glow.name = "Glow"
	_glow.mesh = _disc()
	_glass = _glass_material()
	_glow.material_override = _glass
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.position = Bike.LAMP + Vector3(0.0075, 0.0, 0.0)
	_glow.visible = false
	add_child(_glow)
	_stand(false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(ride):
		return
	var ridden: bool = ride.get("rider") != null
	_stand(ridden)
	tick(delta, absf(float(ride.get("speed"))), ridden)

# The front of the bike's own mesh is turned on the kickstand; ridden, it turns with the bar, and bike_front.gd turns
# this lamp with it on every drawn frame.
func _stand(ridden: bool) -> void:
	if not ridden:
		transform = Bike.front_turn(Bike.TURN)

# The real light is in the scene only while somebody rides: a parked bike must not add a lamp to the place (the
# allotments count theirs: one by the gate, test/plots_site_test.gd; and stealth keeps a list of every lamp it meets).
func _beam() -> void:
	light = SpotLight3D.new()
	light.name = "Beam"
	light.light_color = Palette.TORCH_BULB
	light.light_energy = 0.0
	light.spot_range = float(cfg["rangeM"])
	light.spot_angle = float(cfg["angleDeg"])
	light.spot_angle_attenuation = float(cfg["edgeSoftness"])
	light.spot_attenuation = float(cfg["decay"])
	light.shadow_enabled = false   # as the hand torch: no shadow pass
	light.light_specular = 0.0
	# -z of the light along the bike's +X, then down by dipDeg
	light.transform = Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -deg_to_rad(float(cfg["dipDeg"]))), Bike.LAMP + Vector3(0.012, 0.0, 0.0))
	add_child(light)

func energy() -> float:
	return light.light_energy if light != null else 0.0

# What the lamp gives at this speed, flicker left out: 0..1.
func steady(speed: float, ridden: bool) -> float:
	if not ridden:
		return 0.0
	return clampf((speed - float(cfg["lampMinSpeed"])) / (float(cfg["lampFullSpeed"]) - float(cfg["lampMinSpeed"])), 0.0, 1.0)

# One tick: `speed` in m/s, `ridden` = somebody is in the saddle.
func tick(delta: float, speed: float, ridden: bool) -> void:
	level = move_toward(level, steady(speed, ridden), delta / float(cfg["easeSeconds"]))
	# A slow wheel does not give an even current: two waves of different length and now and then a deeper dip, by time
	# and a seed, so it never looks like a sine. Gone from flickerBelowSpeed up.
	_t += delta * float(cfg["flickerPerSecond"])
	var slow := 1.0 - clampf((speed - float(cfg["lampMinSpeed"])) / (float(cfg["flickerBelowSpeed"]) - float(cfg["lampMinSpeed"])), 0.0, 1.0)
	var shape: Dictionary = cfg["flickerShape"]
	var wave := float(shape["level"]) + float(shape["slowWave"]) * _noise.get_noise_1d(_t) + float(shape["fastWave"]) * _noise.get_noise_1d(_t * float(shape["fastTimes"]) + 40.0)
	if _noise.get_noise_1d(_t * float(shape["dipTimes"]) + 90.0) > float(shape["dipAbove"]):
		wave += float(shape["dip"])
	flicker = clampf(wave, 0.0, 1.0) * slow * float(cfg["flickerDepth"])
	var now := level * (1.0 - flicker)
	if ridden and light == null:
		_beam()
	elif not ridden and now <= 0.0 and light != null:
		light.free()
		light = null
	if light != null:
		light.light_energy = float(cfg["energy"]) * now
		light.visible = now > 0.0
	# the glass: whole steps only, each a denser dither
	var steps := float(cfg["glowSteps"])
	var step := ceilf(now * steps) / steps
	_glow.visible = step > 0.0
	_glass.alpha_scissor_threshold = clampf(1.0 - step * SCISSOR_FULL, SCISSOR_RANGE[0], SCISSOR_RANGE[1])

# ---- the lit glass ----

static func _disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := TAU * i / 7.0
		var b := TAU * (i + 1) / 7.0
		for p: Vector2 in [Vector2.ZERO, Vector2(cos(a), sin(a)) * GLASS_R, Vector2(cos(b), sin(b)) * GLASS_R]:
			st.set_normal(Vector3.RIGHT)
			st.set_uv(p * Bike.PPM / 4.0)   # one cell of the dither is one pixel of the bike's picture
			st.add_vertex(Vector3(0.0, p.y, p.x))
	return st.commit()

# A 4 x 4 ordered dither in the alpha: the higher the step, the more of its cells pass the scissor.
static func _glass_material() -> StandardMaterial3D:
	var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for i in 16:
		img.set_pixel(i % 4, i / 4, Color(1.0, 1.0, 1.0, 1.0 - (float(BAYER[i]) + 0.5) / 16.0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Palette.TORCH_BULB
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_BACK   # seen from the front only: from the saddle the lamp's body hides it
	return m
