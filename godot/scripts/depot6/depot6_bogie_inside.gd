# The inside of the bogie hall of depot 6 (#1277): the wheel-repair post in the north bay with the only lamp that still burns, wheelsets and
# removed bogies on the three tracks, a bogie frame in pieces under the crane, the changing room and the tool store of the annex. Props come
# from Depot6HallParts like those of the other halls, bogies from Depot6RunningGear; only what neither has is built here.
# Places and numbers: data/depot6/bogie_inside.json. Call before the zone is finished.
class_name Depot6BogieInside
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const STEEL := "STEEL_DARK"
const RAIL := "prop:steel_dark"  # parts of data/obj_sheets.json: the plain rust paint is too red for rails and swarf
const SWARF := ["prop:greasy", "prop:junk"]

# Returns {boxes: [[centre, size], ...] of the props' colliders, trusses: [AABB, ...]}.
static func build(zone: Depot6Zone, cfg: Dictionary, host: Node) -> Dictionary:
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
	var lamp := Depot6BogieLamp.new()
	lamp.setup(d["lamp"])
	host.add_child(lamp)
	for s: Dictionary in d["solids"]:
		zone.collider(s["x"][0], s["x"][1], fl + float(s["y"][0]), fl + float(s["y"][1]), s["z"][0], s["z"][1])
	for q: Array in d["wedges"]:
		zone.turned_box(float(q[0]), float(q[1]), 0.09, 0.06, fl, fl + 0.13, 0.15, "WOOD_DARK", false)
	_bogies(zone, d, fl, float(cfg["tracks"]["railTop"]))
	for s: Dictionary in d["shapes"]:
		Depot6Shapes.place(zone, s["set"], s["piece"], {"o": Vector2(s["at"][0], s["at"][1]), "vv": Vector2(s["face"][0], s["face"][1]), "fy": fl})
		if s.has("solid"):
			var b: Array = s["solid"]
			zone.collider(b[0], b[1], fl, fl + float(b[4]), b[2], b[3])
	_lockers(zone, d["lockers"], fl)
	for h: Dictionary in d["hooks"]:
		_hooks(zone, h, fl)
	var trusses := Depot6BogieTrusses.build(zone, d["trusses"])
	zone.merge.remap = {}
	return {"boxes": zone.boxes.slice(first), "trusses": trusses}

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

# The whole bogies and the one in pieces: one mesh, so one draw.
static func _bogies(zone: Depot6Zone, d: Dictionary, fl: float, rail: float) -> void:
	var f: Dictionary = d["frame"]
	var o := Vector3(f["x"], 0.0, f["z"])
	var p := Pen.new()
	for b: Dictionary in d["bogies"]:
		var along_x: bool = b["ax"] == "x"
		var y := rail + float(b["lift"])
		p.xf = Transform3D(Basis(Vector3.UP, PI / 2.0 if along_x else 0.0), Vector3(float(b["x"]), y, float(b["z"])) - o)
		Gear.bogie(p, 0.0, 0.95)
		var half := Vector2(1.43, 1.19) if along_x else Vector2(1.19, 1.43)
		var low := fl if float(b["lift"]) <= 0.0 else y + 0.17  # a lifted one: its trestles have boxes of their own
		zone.collider(float(b["x"]) - half.x, float(b["x"]) + half.x, low, y + 0.95, float(b["z"]) - half.y, float(b["z"]) + half.y)
	_frame(zone, p, f, fl, o)
	var made := Kit.mesh([[p, Kit.paint_material("gear", GameData.load_data("depot6/vl10")["gearLook"])]])
	zone.custom_meshes.append({"mesh": made["mesh"], "pos": o, "radius": made["radius"], "tris": made["tris"], "name": "BogieHallGear"})

# One side frame and the bolster stand on trestles, the other side frame lies on two blocks beside them, its outside up.
static func _frame(zone: Depot6Zone, p: Pen, f: Dictionary, fl: float, o: Vector3) -> void:
	var x := float(f["x"])
	var z := float(f["z"])
	var y := fl + float(f["h"]) - 0.165  # the side frame's belly rests on the trestle
	p.xf = Transform3D(Basis.IDENTITY, Vector3(x, y, z) - o)
	Gear.side_frame(p, -1.0)
	p.paint("steel", Pen.GEAR, 0.25)  # the bolster, the same outline as in Depot6RunningGear.bogie()
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-1.10, 0.56), Vector2(-0.80, 0.52), Vector2(-0.45, 0.40), Vector2(0.45, 0.40),
		Vector2(0.80, 0.52), Vector2(1.10, 0.56), Vector2(1.10, 0.665), Vector2(0.55, 0.78), Vector2(-0.55, 0.78), Vector2(-1.10, 0.665)]), [], -0.19, 0.19)
	p.lathe(Vector3(0, 0.77, 0), Vector3.UP, Vector3.BACK, [Vector2(0.21, 0.0), Vector2(0.16, 0.09), Vector2(0.0, 0.09)], 8)
	zone.collider(x - 1.19, x - 0.9, y + 0.165, y + 0.81, z - 1.2, z + 1.2)
	zone.collider(x - 0.9, x + 1.1, y + 0.53, y + 0.86, z - 0.19, z + 0.19)
	var right := float(f["flatX"])
	p.xf = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(right + 0.165, fl + 0.1 - 0.94, z + 0.12) - o)
	Gear.side_frame(p, 1.0)
	p.xf = Transform3D.IDENTITY
	for s: float in [-0.8, 0.95]:
		zone.turned_box(right - 0.36, z + s, 0.42, 0.07, fl, fl + 0.1, s * 0.08, "WOOD_DARK", false)
	zone.collider(right - 0.66, right, fl, fl + 0.36, z - 1.09, z + 1.33)

# Steel lockers against the wall at x, looking to +x. The one left ajar is an empty box with its door turned out.
static func _lockers(zone: Depot6Zone, l: Dictionary, fl: float) -> void:
	const COAT := "prop:metal_green"
	var mg := zone.merge
	var x0 := float(l["x"])
	var x1 := x0 + float(l["d"])
	var w := float(l["w"])
	var top := fl + float(l["h"])
	var n := int(l["n"])
	for i in n:
		var a := float(l["z"]) + w * i
		var b := a + w - 0.006
		mg.prop_pt = Vector2(x0, a)
		if i == int(l["ajar"]):
			mg.box(x0, x0 + 0.015, fl, top, a, b, COAT)
			mg.box(x0, x1, fl, top, a, a + 0.015, COAT)
			mg.box(x0, x1, fl, top, b - 0.015, b, COAT)
			for y: float in [fl + 0.06, top - 0.35, top - 0.02]:
				mg.box(x0, x1, y, y + 0.02, a, b, COAT)
			var open := 0.42
			var mid := Vector2(x1, b) + Vector2(sin(open), -cos(open)) * (w / 2.0)
			zone.turned_box(mid.x, mid.y, 0.009, w / 2.0 - 0.01, fl + 0.07, top - 0.02, -open, COAT, false)
			continue
		mg.box(x0, x1, fl, top, a, b, COAT)
		mg.box(x1, x1 + 0.012, fl + 0.07, top - 0.03, a + 0.015, b - 0.015, COAT)
		for k in 3:
			mg.box(x1 + 0.012, x1 + 0.015, top - 0.2 - 0.05 * k, top - 0.18 - 0.05 * k, a + 0.1, b - 0.1, "SOOT")
		mg.box(x1 + 0.012, x1 + 0.035, fl + 0.95, fl + 1.07, a + 0.05, a + 0.075, "prop:steel")
	mg.prop_pt = Vector2(INF, INF)
	zone.collider(x0, x1, fl, top, float(l["z"]), float(l["z"]) + w * n)

# A board on the wall with coat hooks, or with what is left of the tools on their nails.
static func _hooks(zone: Depot6Zone, h: Dictionary, fl: float) -> void:
	var mg := zone.merge
	var x := float(h["x"])
	var s := float(h["face"])
	var z0 := float(h["z"][0])
	var z1 := float(h["z"][1])
	var y := fl + float(h["y"])
	var out := func(a: float, b: float, y0: float, y1: float, c0: float, c1: float, colour: String) -> void:
		mg.box(minf(x + s * a, x + s * b), maxf(x + s * a, x + s * b), y0, y1, c0, c1, colour)
	out.call(0.0, 0.025, y, y + float(h["h"]), z0, z1, "prop:wood")
	if h["hang"] == "hooks":
		for i in 5:
			var c := lerpf(z0 + 0.1, z1 - 0.1, i / 4.0)
			out.call(0.025, 0.09, y + 0.03, y + 0.045, c - 0.008, c + 0.008, STEEL)
			out.call(0.08, 0.095, y + 0.03, y + 0.075, c - 0.008, c + 0.008, STEEL)
		return
	# along, top, length, width of the handle, width of the head: spanners and a hammer, a gap where one is missing
	for t: Array in [[0.1, 0.45, 0.36, 0.028, 0.07], [0.22, 0.44, 0.3, 0.024, 0.06], [0.33, 0.46, 0.24, 0.02, 0.05], [0.6, 0.45, 0.33, 0.03, 0.13], [0.78, 0.43, 0.2, 0.02, 0.045]]:
		var c := z0 + float(t[0])
		var up := y + float(t[1])
		out.call(0.025, 0.04, up - float(t[2]), up - 0.05, c - float(t[3]) / 2.0, c + float(t[3]) / 2.0, "prop:steel_dark")
		out.call(0.025, 0.05, up - 0.05, up, c - float(t[4]) / 2.0, c + float(t[4]) / 2.0, "prop:steel")
