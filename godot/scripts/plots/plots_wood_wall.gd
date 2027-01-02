# The wood round the allotments stops you (#1189): with the gate open the old road, the clearing and the strip outside
# the fence can be walked and ridden, but never in among the trunks. One invisible body along the whole of edge.line and edge.more
# (scripts/outdoor/dark_edge.gd draws it and has no colliders), moved towards the garden so that you stop at the brush.
# Numbers: data/plots/site.json "woodWall". Test: test/plots_road_test.gd.
extends RefCounted

const WoodLine := preload("res://scripts/outdoor/wood_line.gd")

static func build(parent: Node3D, cfg: Dictionary) -> void:
	var n: Dictionary = cfg["woodWall"]
	var h := float(n["height"])
	var thick := float(n["thick"])
	var line := loop(cfg["edge"], float(n["inside"]))
	var body := StaticBody3D.new()
	body.name = "WoodWall"
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var box := BoxShape3D.new()
		box.size = Vector3(a.distance_to(b) + thick, h, thick)  # longer by its own thickness: the corners close
		var c := CollisionShape3D.new()
		c.shape = box
		var mid := (a + b) * 0.5
		c.transform = Transform3D(Basis(Vector3.UP, -(b - a).angle()), Vector3(mid.x, h * 0.5, mid.y))
		body.add_child(c)
	for s: Array in stops(cfg):
		var box := BoxShape3D.new()
		box.size = Vector3(float(cfg["edge"]["more"]["by"]) * 2.0 + 1.0, h, thick)
		var c := CollisionShape3D.new()
		c.shape = box
		c.transform = Transform3D(Basis(Vector3.UP, -(s[1] as Vector2).angle() - PI / 2.0), Vector3(s[0].x, h * 0.5, s[0].y))
		body.add_child(c)
	parent.add_child(body)

# Where each way on from the fork is shut for now (#1191 takes you on into the fog there): [the spot, the direction of the way], woodWall.stop metres
# along it. The road is seen to go on past it, so you stop while it still leads into the dark.
static func stops(cfg: Dictionary) -> Array:
	var out := []
	for path: Array in cfg["edge"].get("more", {}).get("arms", []):
		var left := float(cfg["woodWall"]["stop"])
		for i in path.size() - 1:
			var a := Vector2(path[i][0], path[i][1])
			var b := Vector2(path[i + 1][0], path[i + 1][1])
			if left <= a.distance_to(b):
				out.append([a.move_toward(b, left), (b - a).normalized()])
				break
			left -= a.distance_to(b)
	assert(out.size() == cfg["edge"].get("more", {}).get("arms", []).size(), "woodWall.stop lies past the end of an arm")
	return out

# The closed line drawn `inside` metres towards its middle, as (x, z) corners.
static func loop(edge: Dictionary, inside: float) -> PackedVector2Array:
	var out := Geometry2D.offset_polygon(WoodLine.loop(edge), -inside, Geometry2D.JOIN_MITER)
	assert(out.size() == 1, "the edge of the wood pinches into %d loops" % out.size())
	return out[0]
