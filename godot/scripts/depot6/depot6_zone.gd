# Depot 6: one zone of the map = a merge buffer (meshes) + a list of box colliders, turned into nodes by finish().
# Colours are LOGICAL keys of shells.json "colors" (brick, silicate...) that resolve to palette.gd names.
class_name Depot6Zone
extends RefCounted

var zone_name: String
var cfg: Dictionary
var merge := Depot6Merge.new()
var boxes: Array = []  # colliders: [centre Vector3, size Vector3, yaw float]
var tris := 0
var meshes := 0
var _shapes := {}  # size key -> shared BoxShape3D

func _init(zname: String, shells: Dictionary, chunk: float) -> void:
	zone_name = zname
	cfg = shells
	merge.cell = chunk

func palette_name(key: String) -> String:
	return String((cfg["colors"] as Dictionary).get(key, "CONCRETE"))

# A coloured axis-aligned box; solid = also a collider. Skips degenerate boxes.
func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String, solid := true) -> void:
	if x1 - x0 < 0.005 or z1 - z0 < 0.005 or y1 - y0 < 0.005:
		return
	merge.box(x0, x1, y0, y1, z0, z1, palette_name(colour))
	if solid:
		collider(x0, x1, y0, y1, z0, z1)

func collider(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, yaw := 0.0) -> void:
	boxes.append([Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), yaw])

# A flat strip between two points (rails, ballast, curved roads), `w` wide, from y0 to y1. Not solid.
func strip(ax: float, az: float, bx: float, bz: float, w: float, y0: float, y1: float, colour: String) -> void:
	var d := Vector2(bx - ax, bz - az)
	if d.length() < 0.01:
		return
	var s := Vector2(-d.y, d.x).normalized() * (w * 0.5)
	merge.prism(PackedVector2Array([Vector2(ax, az) + s, Vector2(bx, bz) + s, Vector2(bx, bz) - s, Vector2(ax, az) - s]), y0, y1, palette_name(colour))

# A box turned by yaw (radians) round its centre: used for the leaning graveyard wagon.
func turned_box(cx: float, cz: float, half_l: float, half_w: float, y0: float, y1: float, yaw: float, colour: String, solid := true) -> void:
	var u := Vector2(cos(yaw), -sin(yaw))
	var v := Vector2(sin(yaw), cos(yaw))
	var c := Vector2(cx, cz)
	merge.prism(PackedVector2Array([c + u * half_l + v * half_w, c + u * half_l - v * half_w, c - u * half_l - v * half_w, c - u * half_l + v * half_w]), y0, y1, palette_name(colour))
	if solid:  # square collider round the turned footprint
		var e := absf(u.x) * half_l + absf(v.x) * half_w
		var f := absf(u.y) * half_l + absf(v.y) * half_w
		collider(cx - e, cx + e, y0, y1, cz - f, cz + f, 0.0)

# Port of worksKit wall(): a wall along `axis` ("x": runs along x, c0..c1 is its z thickness; "z": the other way)
# from a0 to a1, height h above `base`, with openings [{a, b, top}] left free (a lintel stays above each gap).
func wall(axis: String, a0: float, a1: float, c0: float, c1: float, h: float, colour: String, openings: Array = [], solid := true, base := 0.0) -> void:
	var from := a0
	for o in openings:
		_wall_piece(axis, from, o["a"], c0, c1, base, base + h, colour, solid)
		_wall_piece(axis, o["a"], o["b"], c0, c1, base + float(o["top"]), base + h, colour, solid)
		from = o["b"]
	_wall_piece(axis, from, a1, c0, c1, base, base + h, colour, solid)

func _wall_piece(axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, colour: String, solid: bool) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	if axis == "z":
		box(c0, c1, y0, y1, a, b, colour, solid)
	else:
		box(a, b, y0, y1, c0, c1, colour, solid)

# Meshes (distance-switched) and one StaticBody3D with a BoxShape3D per collider. Returns the zone node.
func finish(parent: Node3D, range_end: float, margin: float, cast_shadow := true) -> Node3D:
	var node := Node3D.new()
	node.name = zone_name
	parent.add_child(node)
	for mi in merge.build(node, range_end, margin, cast_shadow):
		meshes += 1
		tris += int(mi.get_meta("tris"))
	if not boxes.is_empty():
		var body := StaticBody3D.new()
		body.name = "Colliders"
		node.add_child(body)
		for bx in boxes:
			var size: Vector3 = bx[1]
			var key := "%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
			var shape: BoxShape3D = _shapes.get(key)
			if shape == null:
				shape = BoxShape3D.new()
				shape.size = size
				_shapes[key] = shape
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = bx[0]
			if absf(float(bx[2])) > 1e-6:
				cs.rotation.y = bx[2]
			body.add_child(cs)
	return node
