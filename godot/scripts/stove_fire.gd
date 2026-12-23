# The barrel stove shows its own work (#682), instead of a bar on the screen: in the fire door a black tangle of cable burns
# down to glowing bare wire, the red heat climbs the drum up to its pipe, and the light from the door grows and dies again.
# Hangs on the stove node; x = out of the fire door, y = up, z = along the door, origin on the floor under the drum.
# Numbers: data/stove_fire.json. The inside of the firebox: shaders/stove_mouth.gdshader.
extends Node3D

const Art := preload("res://scripts/stove_fire_art.gd")
const Upgrades := preload("res://scripts/station_upgrades.gd")
const MOUTH := preload("res://shaders/stove_mouth.gdshader")
const HEAT := preload("res://shaders/stove_heat.gdshader")

var shown := 0.0      # the work fraction the stove shows now, 0..1 (for the test)
var working := false
var copper_heat := 0.0  # 1 right after the work, 0 when the wire has gone cold
var light: SpotLight3D

var _cfg: Dictionary
var _mouth: ShaderMaterial
var _heat: ShaderMaterial
var _loaded := false   # there is cable or bare wire in the firebox
var _hot: Array = []  # the red heat on the drum and on its pipe
var _brick: MeshInstance3D
var _energy := 0.0
var _flame := 0.0
var _climb := 0.0
var _time := 0.0
var _held := false     # tools/shot.gd: a frozen moment, values jump instead of easing

func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	_energy = float(cfg["idle_light"])
	_build_mouth()
	_build_door()
	_build_heat()
	_build_light()
	_push()

# ---- what the stove station calls ----

func start(metal: Color) -> void:
	_mouth.set_shader_parameter("c_metal", metal)
	shown = 0.0
	copper_heat = 0.0
	working = true
	_loaded = true

func set_work(fraction: float) -> void:
	shown = clampf(fraction, 0.0, 1.0)

func finish() -> void:
	shown = 1.0
	working = false
	copper_heat = 1.0

# A frozen moment for screenshots; done = the work is over, flames out.
func hold(fraction: float, done: bool) -> void:
	start(Palette.COPPER)
	set_work(fraction)
	if done:
		finish()
	_held = true

# [light energy, flame height, heat climb] at a work fraction, straight lines between the rows of "stages".
func stage(fraction: float) -> Array[float]:
	var rows: Array = _cfg["stages"]
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		if fraction <= float(b[0]) or i == rows.size() - 1:
			var k := clampf(inverse_lerp(float(a[0]), float(b[0]), fraction), 0.0, 1.0)
			return [lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k)]
	return [0.0, 0.0, 0.0]

func _process(delta: float) -> void:
	_time += delta
	var want: Array[float] = [float(_cfg["idle_light"]), 0.0, 0.0]
	if working:
		want = stage(shown)
	var k := 1.0 if _held else minf(1.0, delta * float(_cfg["ease"]))
	_energy += (want[0] - _energy) * k
	_flame += (want[1] - _flame) * k
	if _held or want[2] > _climb:
		_climb = want[2] if working else 0.25
	else:  # steel cools slower than the fire dies
		_climb = maxf(want[2], _climb - delta / float(_cfg["drum_cool_seconds"]))
	if not working and copper_heat > 0.0 and not _held:
		copper_heat = maxf(0.0, copper_heat - delta / float(_cfg["copper_glow_seconds"]))
		if copper_heat == 0.0:
			_loaded = false  # cold: raked out, only embers are left
	_push()

func _push() -> void:
	var tick := floorf(_time / float(_cfg["tick"]))
	# The light jumps with the flame pictures, a few times a second, like the fire of an old game.
	var l: Dictionary = _cfg["light"]
	var restless := 0.6 * sin(tick * 1.9) + 0.4 * sin(tick * 3.7 + 1.0)
	light.light_energy = _energy * (1.0 + float(l["flicker"]) * restless * clampf(_flame * 2.0, 0.25, 1.0))
	_mouth.set_shader_parameter("tick", tick)
	_mouth.set_shader_parameter("work", shown if _loaded else -1.0)
	_mouth.set_shader_parameter("glow", 0.8 if working else copper_heat)
	_mouth.set_shader_parameter("flame", _flame)
	_mouth.set_shader_parameter("embers", 0.42 + 0.4 * _flame)
	_heat.set_shader_parameter("climb", _climb)

# From level 2 the drum is walled in (#1050): the heat no longer shows on it, only on the tin flue round its pipe.
func set_level_look(level: int) -> void:
	var walled := level >= 2
	if walled == (_brick != null):
		return
	if walled:
		_brick = Upgrades.brick_stove(self)
		_brick.visibility_range_end = (_hot[0] as GeometryInstance3D).visibility_range_end
	else:
		_brick.free()
		_brick = null
	(_hot[0] as Node3D).visible = not walled
	(_hot[1] as Node3D).scale = Vector3(1.40, 1.0, 1.40) if walled else Vector3.ONE

# ---- building ----

func _build_mouth() -> void:
	var m: Dictionary = _cfg["mouth"]
	var x := float(m["front"])
	var w := float(m["half_width"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.RIGHT)
	var lo := float(m["bottom"])
	var hi := float(m["top"])
	for v: Vector3 in [Vector3(x, lo, w), Vector3(x, hi, w), Vector3(x, hi, -w), Vector3(x, lo, w), Vector3(x, hi, -w), Vector3(x, lo, -w)]:
		st.add_vertex(v)
	_mouth = ShaderMaterial.new()
	_mouth.shader = MOUTH
	_mouth.set_shader_parameter("pile", Art.pile(int(_cfg["seed"])))
	var inks := {"c_black": Palette.NEAR_BLACK, "c_soot": Palette.SOOT, "c_sheath": Palette.CABLE_BLACK, "c_metal": Palette.COPPER,
		"c_red": Palette.WARNING_RED, "c_fire": Palette.FIRE, "c_hot": Palette.FLASHLIGHT}
	for n: String in inks:
		_mouth.set_shader_parameter(n, inks[n])
	_mouth.set_shader_parameter("exposure", float(_cfg["fire_exposure"]))
	_add(st.commit(), _mouth, false)

func _add(mesh: Mesh, mat: Material, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# A welded steel frame round the taller door, and the upper door leaf hanging open above the old one.
func _build_door() -> void:
	var m: Dictionary = _cfg["mouth"]
	var x := float(m["front"])
	var w := float(m["half_width"])
	var lo := float(m["bottom"])
	var hi := float(m["top"])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Art.steel(int(_cfg["seed"]))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 3.1
	mat.roughness = 0.85
	mat.metallic_specular = 0.1
	var bars := [  # centre, size, small lean: cut by hand, nothing quite square
		[Vector3(x - 0.05, lo - 0.014, 0.004), Vector3(0.13, 0.03, w * 2 + 0.08), 0.6],
		[Vector3(x - 0.05, hi + 0.017, -0.003), Vector3(0.125, 0.036, w * 2 + 0.075), -1.1],
		[Vector3(x - 0.055, (lo + hi) / 2, w + 0.016), Vector3(0.125, hi - lo + 0.03, 0.034), 0.5],
		[Vector3(x - 0.055, (lo + hi) / 2, -w - 0.015), Vector3(0.12, hi - lo + 0.02, 0.031), -0.7]]
	for b: Array in bars:
		var box := BoxMesh.new()
		box.size = b[1]
		var mi := _add(box, mat, true)
		mi.position = b[0]
		mi.rotation_degrees.x = b[2]
	var f: Dictionary = _cfg["flaps"]
	var hinge := Node3D.new()
	hinge.position = Vector3(x + 0.004, float(f["bottom"]) + float(f["height"]) / 2, w + 0.03)
	hinge.rotation_degrees = Vector3(0, float(f["angle"]), 0)
	add_child(hinge)
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.012, float(f["height"]), float(f["length"]))
	var door := _add(leaf, mat, true)
	remove_child(door)
	hinge.add_child(door)
	door.position.z = float(f["length"]) / 2
	door.rotation_degrees.x = float(f["tilt"])

func _build_heat() -> void:
	_heat = ShaderMaterial.new()
	_heat.shader = HEAT
	_heat.set_shader_parameter("c_red", Palette.WARNING_RED)
	_heat.set_shader_parameter("c_fire", Palette.FIRE)
	for t: Array in [[0.297, 0.1, 0.955, 28], [0.064, 0.98, 1.55, 12]]:  # drum, pipe: radius, bottom, top, sides
		_hot.append(_add(_tube(t[0], t[1], t[2], t[3]), _heat, false))

# An open tube in this node's own space, so the shader sees the real height above the floor on both.
func _tube(r: float, y0: float, y1: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var a := Vector3(cos(TAU * i / sides) * r, 0, sin(TAU * i / sides) * r)
		var b := Vector3(cos(TAU * (i + 1) / sides) * r, 0, sin(TAU * (i + 1) / sides) * r)
		var up0 := Vector3.UP * y0
		var up1 := Vector3.UP * y1
		for v: Vector3 in [a + up0, b + up1, a + up1, a + up0, b + up0, b + up1]:
			st.set_normal(Vector3(v.x, 0, v.z).normalized())
			st.add_vertex(v)
	return st.commit()

func _build_light() -> void:
	var l: Dictionary = _cfg["light"]
	light = SpotLight3D.new()
	light.light_color = Palette.FIRE
	light.light_specular = 0.0
	light.spot_range = float(l["range"])
	light.spot_angle = float(l["angle"])
	light.spot_attenuation = float(l["attenuation"])
	light.spot_angle_attenuation = 0.6
	light.shadow_enabled = true
	light.shadow_bias = 0.03
	light.shadow_blur = 0.4
	var o: Array = l["offset"]
	light.position = Vector3(o[0], o[1], o[2])
	light.rotation_degrees = Vector3(float(l["pitch"]), -90.0, 0.0)  # looks out of the door, a little down
	add_child(light)
