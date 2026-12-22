# The farm's real buildings (#856): the two cowsheds and the workshop. What you see is baked (tools/bake_pgr_farm.py, tools/build_pgr_farm.gd),
# what stops you comes from data/pgr/solids.json, where they stand from data/pgr/buildings.json. Used by pgr_site.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const LOOK := "res://places/pgr/farm_%s.scn"
const BUILDINGS := ["cowshed_a", "cowshed_b", "workshop"]

# Adds "Farm_<id>" (the look) and "B_<id>" (the walls' body; what stands outside the walls has a body of its own, "Out_<id>") for each building.
static func build(parent: Node3D) -> void:
	var cfg := GameData.load_data("pgr/buildings")
	var solids := GameData.load_data("pgr/solids")
	for id: String in BUILDINGS:
		var where := Vector3(cfg[id]["at"][0], 0, -float(cfg[id]["at"][1]))
		var look := (load(LOOK % id) as PackedScene).instantiate() as Node3D
		look.name = "Farm_" + id
		look.position = where
		parent.add_child(look)
		var bodies := {false: _body(parent, "B_" + id, where), true: _body(parent, "Out_" + id, where)}
		for s: Dictionary in solids[id]:
			_add_shape(bodies[bool(s["out"])], s)

# The pit reaches below the ground: [x0, x1, z0, z1] in world metres, the hole pgr_site.gd leaves in the ground.
static func pit_rect() -> Rect2:
	var w: Dictionary = GameData.load_data("pgr/buildings")["workshop"]
	var x: Array = w["pit"]["x"]
	var z: Array = w["pit"]["z"]
	return Rect2(float(w["at"][0]) + float(x[0]), -float(w["at"][1]) + float(z[0]), float(x[1]) - float(x[0]), float(z[1]) - float(z[0]))

static func _body(parent: Node3D, title: String, where: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = where
	parent.add_child(body)
	return body

static func _add_shape(body: StaticBody3D, s: Dictionary) -> void:
	var c := CollisionShape3D.new()
	if s.has("hull"):
		var pts := PackedVector3Array()
		for p: Array in s["hull"]:
			pts.append(Vector3(p[0], p[1], p[2]))
		var hull := ConvexPolygonShape3D.new()
		hull.points = pts
		c.shape = hull
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(s["s"][0], s["s"][1], s["s"][2])
		c.shape = box
		c.position = Vector3(s["c"][0], s["c"][1], s["c"][2])
		c.rotation_degrees = Vector3(s["r"][0], s["r"][1], s["r"][2])
	c.name = String(s["n"])
	body.add_child(c, true)
