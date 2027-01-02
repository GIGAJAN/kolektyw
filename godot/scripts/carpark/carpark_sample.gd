# The look sample of the night car park (#860, first piece of the catalytic-converter raids #859): the lot, its garages, cars and booth. Only to judge the look.
# Open it: F9 in the cellar until "Parking (próbka)", or F6 on res://scenes/places/carpark_sample.tscn in the editor. No map leads here, nothing is saved here.
# Numbers: data/carpark/sample.json. What you see is baked (tools/bake_carpark_sample.py, tools/build_carpark_sample.gd); this script adds what the data
# places: lamps, dark edge with the far panel blocks, ground further out, colliders, spawn, and depot 6's fat pixels.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const Pal := preload("res://scripts/palette.gd")

var _cfg: Dictionary

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("carpark/sample")
	var names := ["LampCars", "LampGarages"]
	for i in names.size():
		LampPost.build(self, _cfg["lamps"][i]).name = names[i]
	_bulb()
	DarkEdge.build(self, _cfg["edge"], ($WorldEnvironment as WorldEnvironment).environment)
	_far_ground()
	_colliders()
	_spawn()
	_retro()
	_skip_title()

# The bare bulb over the booth's door: weak, warm, no shadows (only the lamp over the cars throws them).
func _bulb() -> void:
	var b: Dictionary = _cfg["bulb"]
	var booth: Dictionary = _cfg["booth"]
	var colour := (Pal.new().get_script() as GDScript).get_script_constant_map()[String(b["color"])] as Color
	var light := OmniLight3D.new()
	light.name = "BoothBulb"
	light.position = Vector3(booth["at"][0], 0, booth["at"][1]) + Basis(Vector3.UP, deg_to_rad(float(booth["ry"]))) * Vector3(b["at"][0], float(b["at"][1]) - 0.07, b["at"][2])
	light.light_color = colour
	light.light_energy = float(b["energy"])
	light.omni_range = float(b["range"])
	add_child(light)
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.08
	ball.radial_segments = 8
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	var mi := MeshInstance3D.new()
	mi.name = "Glass"
	mi.mesh = ball
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_child(mi)

# Dull autumn grass round the lot and the mud drive that leaves the gate: depot 6's ground recipe with a map of its own. A hair below the painted lot.
func _far_ground() -> void:
	var g: Array = _cfg["fence"]["gate"]
	var x := (float(g[0]) + float(g[1])) * 0.5
	var paths := [{"w": 4.6, "pts": [[x, 8.0], [x, 13.0], [x - 2.0, 20.0], [x - 9.0, 40.0]]}, {"w": 1.1, "pts": [[-30.0, 12.0], [-3.0, 11.6], [x, 12.5], [30.0, 14.0]]}]
	var area := {"minX": -40.0, "maxX": 40.0, "minZ": -30.0, "maxZ": 40.0}
	var map := Depot6GroundMap.build({"ITEMS": []}, {"MAP": area, "TRACKS": []}, {"AREAS": [], "ROADS": [], "PATHS": paths, "FENCES": []}, GameData.load_data("depot6/ground"))
	var mat := Depot6GroundMap.material().duplicate() as ShaderMaterial
	for k: String in Depot6GroundMap.KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(map["images"][k]))
	mat.set_shader_parameter("map_rect", map["rect"])
	mat.set_shader_parameter("map_on", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = plane
	mi.position.y = -0.03
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# [centre, size] of four blocks where the wheels of a car that stands high are, from the ground up to `top` (where the
# car's own box starts): lying, one crawls between them, not through a tyre (#1243). Numbers: data/carpark/site.json.
static func wheel_boxes(at: Vector2, ry: float, top: float) -> Array:
	var w: Dictionary = GameData.load_data("carpark/site")["cars"]["wheels"]
	var out := []
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var off := Basis(Vector3.UP, deg_to_rad(ry)) * Vector3(x * float(w["x"]), 0.0, z * float(w["z"]))
			out.append([Vector3(at.x + off.x, top * 0.5, at.y + off.z), Vector3(w["size"][0], top, w["size"][1])])
	return out

func _colliders() -> void:
	_box("GroundBody", Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	for car: String in ["saloon_1", "saloon_2", "estate_3"]:
		var c: Dictionary = _cfg["cars"][car]
		var s: Array = c["size"]
		var low := 0.34 if c.has("nose") else 0.0  # the estate stands high: its box starts at the sills, so one can look and later crawl under
		var up := 0.08 if c.has("nose") else 0.0
		_box(car.to_pascal_case(), Vector3(c["at"][0], (float(s[1]) + low) * 0.5 + up, c["at"][1]), Vector3(s[0], float(s[1]) - low, s[2]), float(c["ry"]))
		if low > 0.0:
			var i := 0
			for w: Array in wheel_boxes(Vector2(c["at"][0], c["at"][1]), float(c["ry"]), low + up):
				_box("%sWheel%d" % [car.to_pascal_case(), i], w[0], w[1], float(c["ry"]))
				i += 1
	var g: Dictionary = _cfg["garages"]
	var z := float(g["z0"])
	var deep := float(g["depth"])
	for i in (g["row"] as Array).size():
		var q: Dictionary = g["row"][i]
		var w := float(q["w"])
		var front := float(g["x"]) + float(q["set"])
		if q.has("open"):  # walls round a real room, the right leaf is out of the way
			_box("Garage%dBack" % i, Vector3(front - deep, 1.2, z - w * 0.5), Vector3(0.1, 2.4, w))
			_box("Garage%dNear" % i, Vector3(front - deep * 0.5, 1.2, z), Vector3(deep, 2.4, 0.08))
			_box("Garage%dFar" % i, Vector3(front - deep * 0.5, 1.2, z - w), Vector3(deep, 2.4, 0.08))
			_box("Garage%dRoof" % i, Vector3(front - deep * 0.5, 2.2, z - w * 0.5), Vector3(deep, 0.3, w))
			_box("Garage%dLeaf" % i, Vector3(front, 1.0, z - w * 0.25), Vector3(0.08, 2.0, w * 0.5))
			var a := deg_to_rad(float(q["open"]))
			var leaf := w * 0.5 - 0.13
			_box("Garage%dBentLeaf" % i, Vector3(front + sin(a) * leaf * 0.5, 1.0, z - w + 0.13 + cos(a) * leaf * 0.5), Vector3(0.12, 1.8, leaf), float(q["open"]))
		else:
			_box("Garage%d" % i, Vector3(front - deep * 0.5, 1.2, z - w * 0.5), Vector3(deep, 2.4, w + 0.07), float(q["turn"]))
		z -= w + 0.07
	var b: Dictionary = _cfg["booth"]
	_box("Booth", Vector3(b["at"][0], float(b["h"]) * 0.5, b["at"][1]), Vector3(b["size"][0], b["h"], b["size"][1]), float(b["ry"]))
	var f: Dictionary = _cfg["fence"]
	var x1 := float(f["x1"])
	var z0 := float(f["z0"])
	var z1 := float(f["z1"])
	_span("FenceNorth", -15.1, x1, z0)
	_span("FenceSouthLeft", -15.1, float(f["gate"][0]), z1)
	_span("FenceSouthRight", float(f["gate"][1]), x1, z1)
	_box("FenceEast", Vector3(x1, 1.5, 0), Vector3(0.12, 3.0, z1 - z0))
	_box("FenceWest", Vector3(-15.1, 1.5, 8.0), Vector3(0.12, 3.0, 3.6))
	var t: Dictionary = _cfg["tyres"]
	var n := (t["x"] as Array).size()
	_box("Tyres", Vector3(t["x"][0], 0.16, float(t["z"]) - float(t["step"]) * (n - 1) * 0.5), Vector3(0.3, 0.32, float(t["step"]) * n))
	_box("TyreStack", Vector3(12.8, 0.29, 8.5), Vector3(0.62, 0.58, 0.62))
	var w: Dictionary = _cfg["bounds"]
	_box("BoundLeft", Vector3(w["x"][0], 3, 13), Vector3(0.5, 6, 9))
	_box("BoundRight", Vector3(w["x"][1], 3, 13), Vector3(0.5, 6, 9))
	_box("BoundFront", Vector3(5, 3, w["z"][1]), Vector3(20, 6, 0.5))

func _span(title: String, x0: float, x1: float, z: float) -> void:
	_box(title, Vector3((x0 + x1) * 0.5, 1.5, z), Vector3(x1 - x0, 3.0, 0.12))

func _box(title: String, centre: Vector3, size: Vector3, ry := 0.0) -> void:
	var s := BoxShape3D.new()
	s.size = size
	var c := CollisionShape3D.new()
	c.shape = s
	var body := StaticBody3D.new()
	body.name = title
	body.position = centre
	body.rotation_degrees.y = ry
	body.add_child(c)
	add_child(body)

func _spawn() -> void:
	var s: Dictionary = _cfg["spawn"]
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], s["at"][1], s["at"][2]))
	($Spawn as Marker3D).transform = t
	($Player as Node3D).transform = t

# The same fat pixels as depot 6 (data/retro.json gives them by scene name; this scene only borrows that entry).
func _retro() -> void:
	var r := RetroPass.new()
	r.name = "RetroPass"
	add_child(r)
	var cfg := RetroPass.for_place(GameData.load_data("retro")["RETRO"], "depot6")
	r.set("_cfg", cfg)
	var mat := r.get("_mat") as ShaderMaterial
	mat.set_shader_parameter("levels", float(cfg["levels"]))
	mat.set_shader_parameter("strength", float(cfg["dither"]))
	r.call("_apply")

# The title comes up over whatever scene was started; for the sample it is only in the way.
func _skip_title() -> void:
	var menu := get_node_or_null("/root/Menu")
	if menu == null or DisplayServer.get_name() == "headless" or get_tree().current_scene != self:
		return
	while menu.get("_mode") != "title":
		await get_tree().process_frame
	menu.call("_close")
