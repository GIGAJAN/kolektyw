# The old water works outside the fence, where the wild dump was (#1125): three open basins with a footbridge, a valve and a thick
# main, a hall with four pressure filters and a small laboratory. The house and the footbridge are plan data (buildings.json 'suw',
# levels.json); the rest is here. Reads data/depot6/water_station.json. The valve that
# drains the basins: depot6_water_valve.gd.
class_name Depot6WaterStation
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "water"
const FACES := {"N": Vector2(0, 1), "S": Vector2(0, -1), "E": Vector2(1, 0), "W": Vector2(-1, 0)}

static func _rect(q: Array) -> Rect2:
	return Rect2(q[0], q[2], q[1] - q[0], q[3] - q[2])

# What the basins cut out of the ground.
static func holes() -> Array:
	return (GameData.load_data("depot6/water_station")["basins"]["cells"] as Array).map(_rect)

# out = the zone of the building's walls, inn = its hall cell (drawn only from near by).
static func build(out: Depot6Zone, inn: Depot6Zone) -> void:
	var d := GameData.load_data("depot6/water_station")
	_basins(out, d["basins"])
	for m: Array in d["mains"]:  # the thick pipes: two boxes each, near enough to an octagon to climb over
		var r := float(m[4])
		out.collider(m[0], m[1], 0.0, m[3] + r * 0.92, m[2] - r * 0.38, m[2] + r * 0.38)
		out.collider(m[0], m[1], 0.0, m[3] + r * 0.38, m[2] - r * 0.92, m[2] + r * 0.92)
	_round(out, Vector2(d["tank"]["at"][0], d["tank"]["at"][1]), d["tank"]["r"], 0.0, d["tank"]["h"])
	var f: Dictionary = d["filters"]
	for x: float in f["x"]:
		_round(inn, Vector2(x, f["z"]), f["r"], 0.0, f["h"])
	var c: Array = d["labCeiling"]
	out.collider(c[0], c[1], c[2], c[3], c[4], c[5])
	for part: Array in [[out, "outside"], [inn, "inside"]]:
		for q: Dictionary in d[part[1]]:
			Depot6Shapes.place(part[0], SET, String(q["piece"]), {"o": Vector2(q["at"][0], q["at"][2]), "vv": FACES[q["face"]], "fy": float(q["at"][1])})
		for s: Array in d["solids_" + part[1]]:
			(part[0] as Depot6Zone).collider(s[0], s[1], s[2], s[3], s[4], s[5])

# The wall between the hall and the laboratory. Built before the brick rooms are dressed (Depot6Strip.build), which give it the same
# photo brick as the walls round it; returns what they need to know, as in Depot6Annex.
static func partition(inn: Depot6Zone) -> Dictionary:
	var p: Dictionary = GameData.load_data("depot6/water_station")["partition"]
	inn.wall("z", p["z"][0], p["z"][1], p["x"][0], p["x"][1], p["h"], "silicate", [{"a": p["door"][0], "b": p["door"][1], "top": p["door"][2]}])
	return {"aabb": AABB(Vector3(p["x"][0], 0.0, p["z"][0]), Vector3(p["x"][1] - p["x"][0], p["h"], p["z"][1] - p["z"][0])), "windows": [], "color": "silicate", "zone": inn, "host": "suw",
		"doors": [Rect2(p["x"][0], p["door"][0], p["x"][1] - p["x"][0], p["door"][1] - p["door"][0])], "doorTop": float(p["door"][2])}

# An upright cylinder as four turned boxes (an octagon and a bit).
static func _round(zone: Depot6Zone, c: Vector2, r: float, y0: float, y1: float) -> void:
	for i in 4:
		zone.collider(c.x - r * 0.98, c.x + r * 0.98, y0, y1, c.y - r * 0.2, c.y + r * 0.2, PI * 0.25 * i)

# Walls round and between the cells, from the floor to the rim, and the steps. The floors are bodies of their own: dress().
static func _basins(zone: Depot6Zone, b: Dictionary) -> void:
	var r: Array = b["rect"]
	zone.box_cut(r[0], r[1], float(b["floor"]) - float(b["floorT"]), b["rim"], r[2], r[3], "concrete", holes())
	for s: Array in b["steps"]:
		zone.box(s[0], s[1], s[2], s[3], s[4], s[5], "concrete")

# What needs nodes of its own: the floors under water (their steps sound and carry like water) and the surface.
static func dress(parent: Node3D) -> void:
	var b: Dictionary = GameData.load_data("depot6/water_station")["basins"]
	var body := StaticBody3D.new()
	body.name = "BasinFloors"
	body.set_meta("surface", "water")
	parent.add_child(body)
	for c: Array in b["cells"]:
		var q := _rect(c)
		var shape := BoxShape3D.new()
		shape.size = Vector3(q.size.x, b["floorT"], q.size.y)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(q.get_center().x, float(b["floor"]) - float(b["floorT"]) * 0.5, q.get_center().y)
		body.add_child(cs)
	parent.add_child(_sheet("BasinSilt", b["cells"], float(b["floor"]), load("res://materials/depot6_props/water_silt.tres")))  # painted by tools/depot_water_silt.py
	parent.add_child(_sheet("BasinWater", b["cells"], float(b["water"]), load("res://materials/depot6_props/water_surface.tres")))  # painted by tools/depot_water_surface.py

# One flat sheet over all three basins at height y.
static func _sheet(node_name: String, cells: Array, y: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in cells:
		var plane := PlaneMesh.new()
		plane.size = _rect(c).size
		st.append_from(plane, 0, Transform3D(Basis.IDENTITY, Vector3(_rect(c).get_center().x, y, _rect(c).get_center().y)))
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
