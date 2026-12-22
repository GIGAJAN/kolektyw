# Sample scene of #648: walls made from photos, in depot-like dark (the comparison with the old drawn walls: docs/img/photo_tex/).
# Open scenes/photo_tex_sample.tscn and press F6, or take the pictures with tools/photo_tex_shot.gd. No map uses it.
# Every wall is 6 x 3 m, one per 12 m bay.
extends Node3D

const PaletteScript := preload("res://scripts/palette.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

const WALL := Vector2(6.0, 3.0)
const BAY := 12.0  # metres from wall to wall
const FIRST_X := -24.0
# label, photo material, where the photo comes from
const WALLS := [
	["CEGŁA", "brick_cc0", "ZDJĘCIE CC0"],
	["CEGŁA", "brick_own", "ZDJĘCIE NASZE"],
	["LAMPERIA", "lamperia_own", "ZDJĘCIE NASZE"],
	["PŁYTA", "panel_cc0", "ZDJĘCIE CC0"],
]

func _ready() -> void:
	_box("Floor", Vector3(70, 0.2, 40), Vector3(0, -0.1, 14), "js_concrete_dark")
	for i in WALLS.size():
		var p := WALLS[i] as Array
		var x := FIRST_X + BAY * i
		_photo_wall("Photo%d" % i, p[1], Vector3(x + 6.0, 1.5, 0.0))
		_label("%s  %s" % [p[0], p[2]], Vector3(x + 6.0, 3.25, 0.05))
		_lamp(Vector3(x + 6.0, 3.35, 2.3), i)
		_pipe(Vector3(x + 6.0, 2.86, 0.42), i)
	for i in WALLS.size() + 1:
		_box("Post%d" % i, Vector3(0.24, 3.6, 0.24), Vector3(FIRST_X + BAY * i, 1.8, 0.14), "js_concrete_dark")
	_environment()
	var retro := CanvasLayer.new()
	retro.name = "Retro"
	retro.set_script(RetroPass)
	add_child(retro)

# The photo texture covers the whole wall once, so it sits on a quad; the box behind only gives thickness and a shadow.
func _photo_wall(n: String, mat: String, pos: Vector3) -> void:
	_box(n + "Body", Vector3(WALL.x, WALL.y, 0.28), pos - Vector3(0, 0, 0.16), "js_concrete_dark")
	var q := QuadMesh.new()
	q.size = WALL
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = q
	mi.position = pos
	mi.material_override = load("res://materials/photo/%s.tres" % mat) as Material
	add_child(mi)

func _box(n: String, size: Vector3, pos: Vector3, mat: String) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = bm
	mi.position = pos
	mi.material_override = load("res://materials/js/%s.tres" % mat) as Material
	add_child(mi)

func _label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.006
	l.modulate = PaletteScript.PLASTER
	l.outline_modulate = PaletteScript.PANEL_DARK
	l.position = pos
	add_child(l)

# A heating pipe along the bay, off the wall, for its hard shadow.
func _pipe(pos: Vector3, i: int) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = BAY
	cm.radial_segments = 6
	var mi := MeshInstance3D.new()
	mi.name = "Pipe%d" % i
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = Vector3(0, 0, 90.4)  # it sags a little
	mi.material_override = load("res://materials/js/js_rust.tres") as Material
	add_child(mi)

# One weak bulb in a tin shade per bay.
func _lamp(pos: Vector3, i: int) -> void:
	var l := SpotLight3D.new()
	l.name = "Lamp%d" % i
	l.light_color = PaletteScript.FLASHLIGHT
	l.light_energy = 4.2
	l.spot_range = 11.0
	l.spot_angle = 74.0
	l.spot_angle_attenuation = 0.8
	l.spot_attenuation = 1.1
	l.shadow_enabled = true
	l.shadow_blur = 0.0
	l.position = pos
	l.rotation_degrees = Vector3(-38, 0, 0)
	add_child(l)

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = PaletteScript.FOG_DEPOT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = PaletteScript.GLASS_DIRTY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = PaletteScript.FOG_DEPOT
	env.fog_density = 1.0
	env.fog_depth_begin = 5.8  # the depot's fog
	env.fog_depth_end = 48.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
