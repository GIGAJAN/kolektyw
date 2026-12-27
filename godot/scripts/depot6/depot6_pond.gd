# The angler's pond of depot 6 (#1155): the old water pond of the steam sheds, between the station and the loco shed. The hollow itself is
# ground (Depot6Relief, patch "pond"); here are the sheet of water and the jetty. The water is shallow everywhere: you and the guards wade
# through it, and it is loud to walk in (Depot6Surface answers "water"). Numbers: data/depot6/pond.json. Pictures and shapes:
# tools/depot_pond_surface.py (the water), set "pond" of tools/bake_depot_props.py (jetty, the angler's things), tools/depot_pond_reeds.py.
class_name Depot6Pond
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "pond"

static func build(parent: Node3D) -> Dictionary:
	var d := GameData.load_data("depot6/pond")
	for r: Rect2 in Depot6Relief.holes():
		var c := r.get_center()
		var plane := PlaneMesh.new()
		plane.size = r.size
		var mi := MeshInstance3D.new()
		mi.name = "PondWater"
		mi.mesh = plane
		mi.material_override = load("res://materials/depot6_props/pond_water.tres")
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

# What stands, lies and grows there, into a zone: the jetty's boards, the angler's place, the rubbish in the water, the reeds.
static func dress(zone: Depot6Zone) -> Dictionary:
	var d := GameData.load_data("depot6/pond")
	for piece: String in d["things"]:
		var t: Array = d["things"][piece]
		var a := deg_to_rad(t[2])
		Depot6Shapes.place(zone, SET, piece, {"o": Vector2(t[0], t[1]), "vv": Vector2(sin(a), cos(a)), "fy": 0.0})
	for s: Array in d["solids"]:
		zone.collider(s[0], s[1], s[2], s[3], s[4], s[5])
	return {"grown": Depot6PondGrowth.build(zone, d)}

# Where no tree of the new grove may stand (Depot6Relief.no_tree): in the hollow, on or beside a path, where people go down. Far from the
# pond the answer is always no, so the groves of the meadow stay as they are.
static func no_tree(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	for r: Rect2 in Depot6Relief.holes():
		if r.grow(4.0).has_point(q):
			return Depot6Relief.at(x, z) < -0.02 or Depot6PondGrowth.clearance(GameData.load_data("depot6/pond")).call(q) < 0.8
	return false

# The mud on the finished ground map: all of the bottom and the shore, up the bank in tongues, and round it a little bare earth. Nothing
# follows the rect of the patch, so the cut in the flat floor cannot be seen.
static func paint(p: Depot6GroundMap.Painter, g: Dictionary) -> void:
	var m: Dictionary = GameData.load_data("depot6/pond")["mud"]
	var n := Depot6GroundBlend.noise(g["blend"])
	var soft := float(m["soft"])
	for r: Rect2 in Depot6Relief.holes():
		var px := p.px(r.position.x, r.position.y, r.end.x, r.end.y)
		for y in range(px.position.y, px.end.y):
			for x in range(px.position.x, px.end.x):
				var q := p.org + (Vector2(x, y) + Vector2(0.5, 0.5)) / p.res
				var down := -Depot6Relief.at(q.x, q.y)
				if down <= 0.0:
					continue
				var from := float(m["up"]) + float(m["wander"]) * (0.75 * Depot6GroundBlend._wave(n, q, float(m["wander_m"]), 14.0) + 0.35 * Depot6GroundBlend._wave(n, q, 0.8, 15.0))
				_raise(p.imgs["mud"], x, y, smoothstep(from - soft, from + soft, down))
				_raise(p.imgs["dirt"], x, y, 0.85 * smoothstep(from - float(m["earth"]) - soft, from - float(m["earth"]) + soft, down))
	Depot6Infra._spots(p, "mud", GameData.load_data("depot6/pond")["trodden"], n)
	# down the middle of the paths round it the ground never dries: a ragged string of mud, so they can be followed in the grass
	var paths: Array = GameData.load_data("depot6/infra")["paths"]
	var hw := float(m["path_half"])
	for pa: Dictionary in paths.filter(func(q: Dictionary) -> bool: return String(q["id"]).begins_with("pond")):
		for s: Array in Depot6GroundBlend.curve(pa, g["blend"], n):
			var at: Vector2 = s[0]
			var box := p.px(at.x - hw - 0.4, at.y - hw - 0.4, at.x + hw + 0.4, at.y + hw + 0.4)
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					var q := p.org + (Vector2(x, y) + Vector2(0.5, 0.5)) / p.res
					var full := float(m["path"]) + 0.3 * Depot6GroundBlend._wave(n, q, 2.4, 18.0)
					_raise(p.imgs["mud"], x, y, clampf(full * (1.0 - maxf(q.distance_to(at) - hw, 0.0) / 0.4), 0.0, 1.0))

static func _raise(im: Image, x: int, y: int, w: float) -> void:
	if w > im.get_pixel(x, y).r:
		im.set_pixel(x, y, Color(w, w, w))
