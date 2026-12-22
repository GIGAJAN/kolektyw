# Debug place (F8, #472): every PS1 texture as a row of three 3x3 m wall samples (light | base | heavy), built from
# data/ps1_pack.json so new textures show up on their own. Entries with "surface": "floor" also get a 3x3 m floor patch in front.
# Dim ambient light + fog + the retro pass + the player's torch: it shows how the textures read in the real game.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")

const SAMPLE := 3.0  # metres, wall width and height
const STEP := 4.5  # x distance between sample centres (1.5 m gaps)
const ROW_PITCH := 14.0  # z distance between rows: room to stand 10 m from a wall without a neighbour behind you
const LEVELS := ["light", "base", "heavy"]

func _ready() -> void:
	var cfg := GameData.load_data("ps1_pack")["PS1"] as Dictionary
	var texs := cfg["textures"] as Dictionary
	var count := texs.size()
	var length := ROW_PITCH * (count + 2) + 20.0
	_add_box("Ground", Vector3(40, 0.2, length), Vector3(0, -0.1, 12.0 - length * 0.5), PaletteScript.CONCRETE_DARK, true)
	var row := 0
	for name in texs:
		var e := texs[name] as Dictionary
		var z := -ROW_PITCH * row
		for i in 3:
			var x := (i - 1) * STEP
			var mat_name: String = name if i == 1 else "%s_%s" % [name, LEVELS[i]]
			var mat := load("res://materials/ps1/%s.tres" % mat_name) as Material
			var wall := _add_box("Wall_%s" % mat_name, Vector3(SAMPLE, SAMPLE, 0.3), Vector3(x, SAMPLE * 0.5, z), Color.WHITE, true)
			wall.get_node("Mesh").material_override = mat
			if String(e.get("surface", "")) == "floor":
				var patch := _add_box("Floor_%s" % mat_name, Vector3(SAMPLE, 0.02, SAMPLE), Vector3(x, 0.01, z + 0.15 + SAMPLE * 0.5), Color.WHITE, false)
				patch.get_node("Mesh").material_override = mat
			var label := Label3D.new()
			label.name = "Label_%s" % mat_name
			label.text = "%s\n%s" % [name, LEVELS[i]]
			label.font_size = 40
			label.pixel_size = 0.008
			label.modulate = PaletteScript.TEXT_PAPER
			label.outline_modulate = PaletteScript.PANEL_DARK
			label.position = Vector3(x, SAMPLE + 0.35, z + 0.2)
			add_child(label)
		row += 1
	# Wear-layer brick (#481): one more row, built from data/wear_layers.json
	var layers := GameData.load_data("wear_layers")["textures"] as Dictionary
	var lz := -ROW_PITCH * row
	var li := 0
	for lname in layers:
		var lx := (li - (layers.size() - 1) * 0.5) * STEP
		var lw := _add_box("Wall_%s" % lname, Vector3(SAMPLE, SAMPLE, 0.3), Vector3(lx, SAMPLE * 0.5, lz), Color.WHITE, true)
		lw.get_node("Mesh").material_override = load("res://materials/layers/%s.tres" % lname) as Material
		var ll := Label3D.new()
		ll.name = "Label_%s" % lname
		ll.text = "%s\n%s" % [layers[lname]["letter"], layers[lname]["name"]]
		ll.font_size = 40
		ll.pixel_size = 0.008
		ll.modulate = PaletteScript.TEXT_PAPER
		ll.outline_modulate = PaletteScript.PANEL_DARK
		ll.position = Vector3(lx, SAMPLE + 0.35, lz + 0.2)
		add_child(ll)
		li += 1
	_add_photo_row(-ROW_PITCH * (row + 1))
	_add_environment()

# Walls made from photos (#648): each texture is one whole 6 x 3 m wall, so it sits on a quad in front of the box.
func _add_photo_row(z: float) -> void:
	var names := ["brick_cc0", "brick_own", "lamperia_own", "panel_cc0"]
	for i in names.size():
		var x := (i - 1.5) * 7.5
		_add_box("Wall_photo_%s" % names[i], Vector3(6, SAMPLE, 0.3), Vector3(x, SAMPLE * 0.5, z), PaletteScript.CONCRETE_DARK, true)
		var q := QuadMesh.new()
		q.size = Vector2(6, SAMPLE)
		var mi := MeshInstance3D.new()
		mi.name = "Photo_%s" % names[i]
		mi.mesh = q
		mi.position = Vector3(x, SAMPLE * 0.5, z + 0.16)
		mi.material_override = load("res://materials/photo/%s.tres" % names[i]) as Material
		add_child(mi)

# A box with a mesh child "Mesh" (and, when `solid`, a StaticBody3D so the player cannot walk through it).
func _add_box(box_name: String, size: Vector3, pos: Vector3, colour: Color, solid: bool) -> Node3D:
	var holder := StaticBody3D.new() if solid else Node3D.new()
	holder.name = box_name
	holder.position = pos
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	mi.material_override = m
	holder.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		holder.add_child(cs)
	add_child(holder)
	return holder

# Dark hall like a cellar/depot: deep fog, almost no ambient, so the torch decides what you see.
func _add_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = PaletteScript.FOG_DEPOT
	env.fog_enabled = true
	env.fog_light_color = PaletteScript.FOG_DEPOT
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.03
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = PaletteScript.CONCRETE_DARK
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
