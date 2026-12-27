# The angler's pond of depot 6 (#1155): the old water pond of the steam sheds, between the station and the loco shed. The hollow itself is
# ground (Depot6Relief, patch "pond"); here are the sheet of water and the jetty. The water is shallow everywhere: you and the guards wade
# through it, and it is loud to walk in (Depot6Surface answers "water"). Numbers: data/depot6/pond.json.
class_name Depot6Pond
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func build(parent: Node3D) -> Dictionary:
	var d := GameData.load_data("depot6/pond")
	for r: Rect2 in Depot6Relief.holes():
		var c := r.get_center()
		var plane := PlaneMesh.new()
		plane.size = r.size
		var mi := MeshInstance3D.new()
		mi.name = "PondWater"
		mi.mesh = plane
		mi.material_override = load("res://materials/depot6_props/water_surface.tres")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(c.x, Depot6Relief.at(c.x, c.y) + Depot6Relief.water(c.x, c.y), c.y)
		parent.add_child(mi)
	var b: Array = d["jetty"]["box"]
	var body := StaticBody3D.new()
	body.name = "Jetty"
	body.set_meta("surface", String(d["jetty"]["surface"]))
	parent.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(b[0] + b[1], b[2] + b[3], b[4] + b[5]) * 0.5
	body.add_child(cs)
	return {"jetty": AABB(cs.position - shape.size * 0.5, shape.size)}
