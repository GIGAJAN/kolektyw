# The inside of the bogie hall of depot 6 (#1277): for now one sample, the wheel-repair post in the north bay (wheel lathe, two removed
# wheelsets, what lies round them) and the only lamp in the hall that still burns. Props come from Depot6HallParts like those of the other
# halls; only the rail stubs, swarf, oil and the lamp are built here. Places and numbers: data/depot6/bogie_inside.json.
# Call before the zone is finished.
class_name Depot6BogieInside
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const STEEL := "STEEL_DARK"
const RAIL := "prop:steel_dark"  # parts of data/obj_sheets.json: the plain rust paint is too red for rails and swarf
const SWARF := ["prop:greasy", "prop:junk"]

# Returns {boxes: [[centre, size], ...] of the props' colliders}.
static func build(zone: Depot6Zone, cfg: Dictionary) -> Dictionary:
	var d := GameData.load_data("depot6/bogie_inside")
	var inter := GameData.load_data("depot6/interiors")
	var fl := float(cfg["floorH"])
	var first := zone.boxes.size()
	zone.merge.remap = (inter["ps1"] as Dictionary).merged(Depot6PropPhoto.cfg()["remap"], true)  # the same painted steel and wood as in the other halls
	for p: Dictionary in d["props"]:
		zone.merge.prop_pt = Vector2(float(p["x"]), float(p["z"]))
		Depot6HallParts.make(zone, p, inter["defs"], fl + float(p.get("y", 0.0)))
	zone.merge.prop_pt = Vector2(INF, INF)
	zone.merge.remap = inter["ps1"]
	for r: Dictionary in d["rails"]:
		_rails(zone, r, fl, float(cfg["tracks"]["gauge"]))
	for i in (d["stains"] as Array).size():
		_stain(zone, d["stains"][i], fl + 0.004 + 0.003 * i)
	for s: Dictionary in d["swarf"]:
		_swarf(zone, s, fl)
	_lamp(zone, d["lamp"])
	for s: Dictionary in d["solids"]:
		zone.collider(s["x"][0], s["x"][1], fl + float(s["y"][0]), fl + float(s["y"][1]), s["z"][0], s["z"][1])
	zone.merge.remap = {}
	return {"boxes": zone.boxes.slice(first)}

# Two loose lengths of rail on sleepers, wooden wedges by the wheels. No collider: the wheelset on them has one.
static func _rails(zone: Depot6Zone, r: Dictionary, fl: float, gauge: float) -> void:
	var x := float(r["x"])
	var z := float(r["z"])
	var hl := float(r["l"]) / 2.0
	var top := fl + float(r["h"])
	var mid := fl + 0.07
	for s: float in [-1.0, 1.0]:
		var a := x + s * (hl - 0.35)
		zone.turned_box(a, z + s * 0.05, 0.11, gauge / 2.0 + 0.3, fl, mid, s * 0.03, "WOOD_DARK", false)
		var c := z + s * (gauge / 2.0 + 0.035)
		var off := s * 0.09  # nobody cut them to one length
		zone.merge.box(x - hl + off, x + hl + off, mid, mid + 0.025, c - 0.065, c + 0.065, RAIL)
		zone.merge.box(x - hl + off, x + hl + off, mid + 0.025, top - 0.035, c - 0.012, c + 0.012, RAIL)
		zone.merge.box(x - hl + off, x + hl + off, top - 0.035, top, c - 0.035, c + 0.035, "prop:steel")

# A puddle of old oil with an uneven edge.
static func _stain(zone: Depot6Zone, s: Dictionary, y: float) -> void:
	var part := Depot6HallParts.part("pool", "piece")
	var pts := _blob(Vector2(float(s["x"]), float(s["z"])), float(s["r"]), 11, int(s["seed"]), 0.72)
	zone.merge.prism_uv(pts, y - 0.003, y, [part], part, Vector2(1, 0))

# Points round a middle, each at its own distance (least..1 of r).
static func _blob(c: Vector2, r: float, n: int, dice: int, least: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r * rng.randf_range(least, 1.0))
	return out

# A low heap of steel turnings with curls sticking out of it.
static func _swarf(zone: Depot6Zone, s: Dictionary, fl: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s["seed"])
	var c := Vector2(float(s["x"]), float(s["z"]))
	var r := float(s["r"])
	var h := float(s["h"])
	const N := 9
	var low := _blob(c, r, N, rng.randi(), 0.7)
	var ring: Array[Vector3] = []
	for i in N:
		var m := c + Vector2.from_angle(TAU * (i + 0.3) / N) * r * rng.randf_range(0.35, 0.6)
		ring.append(Vector3(m.x, fl + h * rng.randf_range(0.5, 0.85), m.y))
	var tip := Vector3(c.x + r * 0.1, fl + h, c.y - r * 0.08)
	for i in N:
		var k := (i + 1) % N
		var a := Vector3(low[i].x, fl, low[i].y)
		var b := Vector3(low[k].x, fl, low[k].y)
		_face(zone, a, b, ring[i], SWARF[0])
		_face(zone, b, ring[k], ring[i], SWARF[1 if i % 3 == 0 else 0])
		_face(zone, ring[i], ring[k], tip, SWARF[i % 2])
	for i in 34:  # curls: thin bent strips seen from both sides
		var way := Vector2.from_angle(rng.randf() * TAU)
		var q := c + way * r * rng.randf_range(0.1, 1.15)
		var at := Vector3(q.x, fl + h * rng.randf_range(0.0, 0.5), q.y)
		var side := Vector3(-way.y, 0, way.x) * 0.012
		for step in 3:
			var to: Vector3 = at + Vector3(way.x, 0, way.y) * 0.035 + Vector3.UP * float([0.03, 0.005, -0.03][step])
			_face(zone, at - side, at + side, to, "prop:steel", true)
			_face(zone, at + side, to + side, to, "prop:steel", true)
			at = to

static func _face(zone: Depot6Zone, a: Vector3, b: Vector3, c: Vector3, colour: String, both := false) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
	zone.merge.tri(a, b, c, n, colour)
	if both:
		zone.merge.tri(a, b, c, -n, colour)

# A pipe arm from the pier, a tin shade, the bulb and its light.
static func _lamp(zone: Depot6Zone, l: Dictionary) -> void:
	var mg := zone.merge
	var wx := float(l["wall"][0])
	var wy := float(l["wall"][1])
	var z := float(l["wall"][2])
	var at := Vector3(l["at"][0], l["at"][1], l["at"][2])
	mg.box(wx - 0.03, wx, wy - 0.45, wy + 0.15, z - 0.09, z + 0.09, "RUST")  # plate on the wall
	mg.box(at.x - 0.02, wx - 0.03, wy - 0.02, wy + 0.02, z - 0.02, z + 0.02, STEEL)
	mg.extrude(PackedVector2Array([Vector2(wx - 0.03, wy - 0.4), Vector2(wx - 0.03, wy - 0.36), Vector2(wx - 0.9, wy - 0.02), Vector2(wx - 0.98, wy - 0.02)]), "z", z - 0.014, z + 0.014, STEEL)  # brace
	mg.box(at.x - 0.02, at.x + 0.02, at.y + 0.17, wy - 0.02, z - 0.02, z + 0.02, STEEL)
	Depot6HallParts.cyl(zone, at.x, z, at.y + 0.13, at.y + 0.2, 0.06, STEEL)
	const N := 10
	for i in N:  # the shade: outside painted green, inside once white
		var u := Vector2.from_angle(TAU * i / N)
		var v := Vector2.from_angle(TAU * (i + 1) / N)
		var m := (u + v).normalized()
		var n := Vector3(m.x, 0.9, m.y).normalized()
		var q := [Vector3(at.x + u.x * 0.2, at.y, z + u.y * 0.2), Vector3(at.x + v.x * 0.2, at.y, z + v.y * 0.2), Vector3(at.x + v.x * 0.055, at.y + 0.14, z + v.y * 0.055), Vector3(at.x + u.x * 0.055, at.y + 0.14, z + u.y * 0.055)]
		mg.quad(q[0], q[1], q[2], q[3], n, "LOCO_GREEN")
		mg.quad(q[0], q[1], q[2], q[3], -n, "PLASTER")
	Depot6HallParts.cyl(zone, at.x, z, at.y - 0.02, at.y + 0.1, 0.035, "TORCH_BULB@glow", 6)
	var light: Dictionary = (l["light"] as Dictionary).duplicate()
	light.merge({"color": Pal.TORCH_BULB, "wall": Vector2(light["aim"][0], light["aim"][1]).normalized(), "tag": "bogie_lamp"})
	zone.lights.append({"pos": Vector3(at.x, at.y - 0.05, z), "cfg": light})
