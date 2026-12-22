# Sample scene of #648: today's code-painted walls next to walls made from photos, in depot-like dark.
# Open scenes/photo_tex_sample.tscn and press F6, or take the pictures with tools/photo_tex_shot.gd. No map uses it.
# Every wall is 6 x 3 m; a pair is TODAY (left) | PHOTO (right). Pairs start at multiples of 3 m, where panel_wall has its seams.
extends Node3D

const PaletteScript := preload("res://scripts/palette.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

const WALL := Vector2(6.0, 3.0)
const PAIR := 12.0  # metres from pair to pair
const FIRST_X := -24.0
# label, today's material, photo material, where the photo comes from
const PAIRS := [
	["CEGŁA", "brick_red_sooty", "brick_cc0", "ZDJĘCIE CC0"],
	["CEGŁA", "brick_red_sooty", "brick_own", "ZDJĘCIE NASZE"],
	["LAMPERIA", "lamperia", "lamperia_own", "ZDJĘCIE NASZE"],
	["PŁYTA", "panel_wall", "panel_cc0", "ZDJĘCIE CC0"],
]

func _ready() -> void:
	_box("Floor", Vector3(70, 0.2, 40), Vector3(0, -0.1, 14), "concrete_floor_dirty")
	for i in PAIRS.size():
		var p := PAIRS[i] as Array
		var x := FIRST_X + PAIR * i
		_box("Today%d" % i, Vector3(WALL.x, WALL.y, 0.3), Vector3(x + 3.0, 1.5, -0.15), p[1])
		_photo_wall("Photo%d" % i, p[2], Vector3(x + 9.0, 1.5, 0.0))
		_label("%s  DZIŚ" % p[0], Vector3(x + 3.0, 3.25, 0.05))
		_label("%s  %s" % [p[0], p[3]], Vector3(x + 9.0, 3.25, 0.05))
		_lamp(Vector3(x + 6.0, 3.35, 2.3), i)
		_pipe(Vector3(x + 6.0, 2.86, 0.42), i)
	for i in PAIRS.size() + 1:
		_box("Post%d" % i, Vector3(0.24, 3.6, 0.24), Vector3(FIRST_X + PAIR * i, 1.8, 0.14), "concrete_floor_dirty")
	_environment()
	var retro := CanvasLayer.new()
	retro.name = "Retro"
	retro.set_script(RetroPass)
	add_child(retro)

# The photo texture covers the whole wall once, so it sits on a quad; the box behind only gives thickness and a shadow.
func _photo_wall(n: String, mat: String, pos: Vector3) -> void:
	_box(n + "Body", Vector3(WALL.x, WALL.y, 0.28), pos - Vector3(0, 0, 0.16), "panel_wall")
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
	mi.material_override = load("res://materials/ps1/%s.tres" % mat) as Material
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

# A heating pipe along the pair, off the wall: its hard shadow falls on both walls the same way.
func _pipe(pos: Vector3, i: int) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = PAIR
	cm.radial_segments = 6
	var mi := MeshInstance3D.new()
	mi.name = "Pipe%d" % i
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = Vector3(0, 0, 90.4)  # it sags a little
	mi.material_override = load("res://materials/ps1/pipe_steel_rust.tres") as Material
	add_child(mi)

# One weak bulb in a tin shade per pair, in the middle, so both walls get the same light.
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
