# What you see while you lie under a car (#862): the view goes down and slides in under the sill, your torch on the exhaust,
# sparks off the cut and the words at the bottom. Only pictures: the game of it is catalytic_car.gd. Numbers: data/carpark/cut.json.
extends Node3D

const Caption := preload("res://scripts/world_caption.gd")
const BEAM := preload("res://materials/title/beam_spot.png")

var camera: Camera3D
var caption: Caption
var sparks_on := false
var sparks_count := 70     # the grinder throws far more (cut.json "tools")

var _cfg: Dictionary
var _torch: SpotLight3D
var _glow: OmniLight3D
var _bits: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _life := PackedFloat32Array()
var _from: Transform3D
var _mid: Transform3D
var _under: Transform3D
var _fov := 75.0

# from = your eyes, mid = down on the ground beside the car, under = the fixed pose; cut = where the blade is (all global).
func setup(cfg: Dictionary, eyes: Camera3D, mid: Transform3D, under: Transform3D, cut: Vector3) -> void:
	_cfg = cfg
	_from = eyes.global_transform
	_mid = mid
	_under = under
	_fov = eyes.fov
	top_level = true
	camera = Camera3D.new()
	camera.near = 0.02
	camera.far = eyes.far
	camera.cull_mask = eyes.cull_mask
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved per drawn frame
	add_child(camera)
	var t: Dictionary = cfg["torch"]
	_torch = SpotLight3D.new()
	_torch.light_color = Palette.TORCH_BULB
	if not Night.on() or bool(Night.part("underCar")["beamPicture"]):   # see data/night.json (#1083)
		_torch.light_projector = BEAM
	_torch.spot_angle = float(t["angle"])
	_torch.spot_range = float(t["range"])
	_torch.spot_attenuation = float(t["attenuation"])
	_torch.spot_angle_attenuation = 0.3
	_torch.light_specular = 0.2
	_torch.position = Vector3(t["offset"][0], t["offset"][1], t["offset"][2])
	camera.add_child(_torch)
	var s: Dictionary = cfg["sparks"]
	_glow = OmniLight3D.new()
	_glow.light_color = Palette.RUST_BRIGHT
	_glow.omni_range = float(s["lightRange"])
	_glow.top_level = true
	_glow.visible = false
	add_child(_glow)
	_glow.global_position = cut + Vector3.DOWN * 0.06
	var streak := BoxMesh.new()   # thin along its flight
	streak.size = Vector3(float(s["size"]), float(s["size"]), float(s["size"]) * 6.0)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.vertex_color_use_as_albedo = true
	streak.material = hot
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = streak
	var most := 0
	for tool: Dictionary in (cfg["tools"] as Dictionary).values():
		most = maxi(most, int(tool["sparks"]))
	mm.instance_count = most
	_bits = MultiMeshInstance3D.new()
	_bits.multimesh = mm
	_bits.top_level = true
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bits)
	_bits.global_position = cut
	_bits.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	for i in mm.instance_count:
		_pos.append(Vector3.ZERO)
		_vel.append(Vector3.ZERO)
		_life.append(0.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	caption = Caption.new()
	add_child(caption)
	caption.setup(cfg["caption"])
	caption.visible = false
	place(0.0)
	camera.make_current()

# 0 = your own eyes, 1 = under the car: first down, then sideways under the sill.
func place(k: float) -> void:
	var down := smoothstep(0.0, 1.0, clampf(k / 0.55, 0.0, 1.0))
	var slide := smoothstep(0.0, 1.0, clampf((k - 0.45) / 0.55, 0.0, 1.0))
	var t := _from.interpolate_with(_mid, down)
	camera.global_transform = t.interpolate_with(_under, slide)
	camera.fov = lerpf(_fov, float(_cfg["fov"]), k)
	_torch.light_energy = float(_cfg["torch"]["energy"]) * clampf(k * 2.0 - 0.6, 0.0, 1.0)

func _process(delta: float) -> void:
	var s: Dictionary = _cfg["sparks"]
	var mm := _bits.multimesh
	var born := 0
	for i in _pos.size():
		_life[i] -= delta
		if _life[i] <= 0.0:
			if sparks_on and i < sparks_count and born < sparks_count / 14:
				born += 1
				_pos[i] = Vector3.ZERO
				var out := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.9, 0.35), _rng.randf_range(-1.0, 0.4)).normalized()
				_vel[i] = out * float(s["speed"]) * _rng.randf_range(0.35, 1.0)
				_life[i] = float(s["lifeS"]) * _rng.randf_range(0.3, 1.0)
			else:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
		_vel[i] += Vector3.DOWN * float(s["gravity"]) * delta
		_pos[i] += _vel[i] * delta
		if _bits.global_position.y + _pos[i].y < 0.004:   # they skip on the asphalt
			_pos[i].y = 0.004 - _bits.global_position.y
			_vel[i].y *= -0.35
		var d := _vel[i].normalized()
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(d, Vector3.RIGHT if absf(d.y) > 0.95 else Vector3.UP), _pos[i]))
		var hot := clampf(_life[i] / float(s["lifeS"]) * 1.6, 0.0, 1.0)
		mm.set_instance_color(i, Palette.RUST_BRIGHT.lerp(Palette.FLASHLIGHT, hot))
	_glow.visible = sparks_on
	_glow.light_energy = float(s["light"]) * _rng.randf_range(0.5, 1.0)

func say(head: String, body: String, foot: String) -> void:
	caption.visible = true
	caption.write(head, body, foot)
