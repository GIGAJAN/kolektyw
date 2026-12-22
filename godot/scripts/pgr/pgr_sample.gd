# The look sample of the collective farm (#854, first piece of the new raid place #853): a cowshed wall and the yard in front of it. Only to judge the look.
# Open it: `godot --path godot res://scenes/places/pgr_sample.tscn`, or F6 on the scene in the editor. No map leads here and nothing is saved here.
# Numbers: data/pgr/sample.json. What you see is baked (tools/bake_pgr_sample.py, tools/build_pgr_sample.gd); this script adds what the data places:
# lamp post, dark wood, ground further out, colliders, spawn, and depot 6's fat pixels.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const FLOOR := 0.05  # the feet stand here: on the mud, a little below the slabs

var _cfg: Dictionary

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("pgr/sample")
	LampPost.build(self, _cfg["lamp"])
	DarkEdge.build(self, _cfg["edge"], ($WorldEnvironment as WorldEnvironment).environment)
	_far_ground()
	_colliders()
	_spawn()
	_retro()
	_skip_title()

# Dull autumn grass and a mud track that runs on past the painted yard on both sides: depot 6's ground recipe with a map of its own.
func _far_ground() -> void:
	var road: Dictionary = _cfg["road"]
	var z := (float(road["z0"]) + float(road["z1"])) * 0.5
	var paths := [{"w": 5.2, "pts": [[-44.0, z + 1.5], [-9.0, z], [9.0, z], [44.0, z - 2.0]]}, {"w": 2.6, "pts": [[-9.0, 2.4], [9.0, 2.2]]}]
	var area := {"minX": -40.0, "maxX": 40.0, "minZ": -20.0, "maxZ": 40.0}
	var map := Depot6GroundMap.build({"ITEMS": []}, {"MAP": area, "TRACKS": []}, {"AREAS": [], "ROADS": [], "PATHS": paths, "FENCES": []}, GameData.load_data("depot6/ground"))
	var mat := Depot6GroundMap.material().duplicate() as ShaderMaterial
	for k: String in Depot6GroundMap.KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(map["images"][k]))
	mat.set_shader_parameter("map_rect", map["rect"])
	mat.set_shader_parameter("map_on", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _colliders() -> void:
	_box("GroundBody", Vector3(0, FLOOR - 0.5, 0), Vector3(120, 1, 120))
	var w: Dictionary = _cfg["wall"]
	var g: Dictionary = w["gate"]
	var t := float(w["thick"])
	var deep := float(w["depth"])
	var high := 4.5
	var x0 := float(w["x0"])
	var x1 := float(w["x1"])
	_span("WallLeft", x0, float(g["x0"]), 0.0, high, -t, 0.03)
	_span("WallRight", float(g["x1"]), x1, 0.0, high, -t, 0.03)
	_span("WallOverGate", float(g["x0"]), float(g["x1"]), float(g["h"]), high, -t, 0.03)
	_span("EndLeft", x0, x0 + t, 0.0, high, -deep, -t)
	_span("EndRight", x1 - t, x1, 0.0, high, -deep, -t)
	_span("InsideLeft", x0 + t, 0.7, 0.0, high, -deep, -t)    # the part of the shed you can see into: 4.6 x 4 m
	_span("InsideRight", 5.3, x1 - t, 0.0, high, -deep, -t)
	_span("InsideBack", x0, x1, 0.0, high, -deep, -4.25)
	_span("FeedLedge", 3.74, 4.16, 0.0, 0.55, -4.1, -0.9)
	var a: Dictionary = _cfg["apron"]
	_span("Apron", float(a["x0"]), float(a["x1"]), 0.0, float(a["h"]), 0.0, float(a["z1"]))
	_span("InsideFloor", 0.7, 5.3, 0.0, float(a["h"]), -deep, 0.0)
	var lx := float(g["leafX"])
	var lw := float(g["leafW"]) * 0.5
	_span("Gate", lx - lw, lx + lw, 0.0, float(g["railY"]), 0.12, 0.21)
	var q: Dictionary = _cfg["trough"]
	var s: Array = q["size"]
	_box("Trough", Vector3(q["at"][0], s[1] * 0.5, q["at"][1]), Vector3(s[0], s[1], s[2]), float(q["ry"]))
	var c: Dictionary = _cfg["churn"]
	_box("Churn", Vector3(c["at"][0], 0.42, c["at"][1]), Vector3(0.32, 0.6, 0.32))
	var h: Dictionary = _cfg["harrow"]
	_box("Harrow", Vector3(h["at"][0], 0.55, h["at"][1] - 0.2), Vector3(float(h["size"][0]) + 0.1, 1.1, 0.5))
	var y: Dictionary = _cfg["tyre"]
	_box("Tyre", Vector3(y["at"][0], 0.17, y["at"][1]), Vector3(float(y["r"]) * 1.8, 0.32, float(y["r"]) * 1.8), 45.0)
	var b: Dictionary = _cfg["bounds"]
	var bx: Array = b["x"]
	var bz: Array = b["z"]
	_span("BoundLeft", bx[0] - 1.0, bx[0], 0.0, 6.0, bz[0], bz[1])
	_span("BoundRight", bx[1], bx[1] + 1.0, 0.0, 6.0, bz[0], bz[1])
	_span("BoundFront", bx[0], bx[1], 0.0, 6.0, bz[1], bz[1] + 1.0)
	_span("BoundBackLeft", bx[0], x0, 0.0, 6.0, bz[0] - 1.0, bz[0])
	_span("BoundBackRight", x1, bx[1], 0.0, 6.0, bz[0] - 1.0, bz[0])

func _span(title: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	_box(title, Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5, Vector3(x1 - x0, y1 - y0, z1 - z0))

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
