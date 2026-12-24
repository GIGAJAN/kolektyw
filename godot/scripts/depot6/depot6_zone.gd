# Depot 6: one zone of the map = a merge buffer (meshes) + a list of box colliders, turned into nodes by finish().
# Colours are LOGICAL keys of shells.json "colors" (brick, silicate...) that resolve to palette.gd names.
class_name Depot6Zone
extends RefCounted

var zone_name: String
var cfg: Dictionary
var merge := Depot6Merge.new()
var boxes: Array = []  # colliders: [centre Vector3, size Vector3, yaw float, pitch float]
var tris := 0
var lamp_nodes: Array = []  # flickering lamp bulbs (own mesh + material): [{pos, size, flicker, seed}] (#466)
var lights: Array = []  # weak real downward lights of cobra lamps: [{pos, cfg}] (#478)
var meshes := 0
var custom_meshes: Array = []  # ready-made ArrayMeshes (the groves, #490): [{mesh, pos, radius, tris, optional yaw, name}]
var shapes: Array = []  # placed real-shaped props (#801): Depot6Shapes.place() fills it, finish() merges it (#809)
var _shapes := {}  # size key -> shared BoxShape3D

func _init(zname: String, shells: Dictionary, chunk: float) -> void:
	zone_name = zname
	cfg = shells
	merge.cell = chunk

func palette_name(key: String) -> String:
	if key.begins_with("ps1:") or key.begins_with("js:") or key.begins_with("flat:") or key.begins_with("layer:") or key.begins_with("ground:") or key.begins_with("roof:") or key.begins_with("shed:") or key.begins_with("roll:") or key.begins_with("photo:") or key.begins_with("prop:") or key.begins_with(WallPhoto.PREFIX):  # PS1 texture pack material (#472), see Depot6Merge.material
		return key
	return String((cfg["colors"] as Dictionary).get(key, "CONCRETE"))

# A coloured axis-aligned box; solid = also a collider. Skips degenerate boxes.
func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String, solid := true) -> void:
	if x1 - x0 < 0.005 or z1 - z0 < 0.005 or y1 - y0 < 0.005:
		return
	merge.box(x0, x1, y0, y1, z0, z1, palette_name(colour))
	if solid:
		collider(x0, x1, y0, y1, z0, z1)

# yaw turns the box round Y, pitch tilts it about X (ramps): rotation = (pitch, yaw, 0).
func collider(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, yaw := 0.0, pitch := 0.0) -> void:
	boxes.append([Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), yaw, pitch])

# A box with holes cut out of its footprint (rectangle subtraction), so the ground can have pits and tunnels.
# `holes` = Array of Rect2 (x, z, w, d in plan coordinates). colour "" = collider only (no mesh).
func box_cut(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String, holes: Array, solid := true) -> void:
	var xs: Array = [x0, x1]
	for h in holes:
		for x in [(h as Rect2).position.x, (h as Rect2).end.x]:
			if x > x0 + 1e-6 and x < x1 - 1e-6:
				xs.append(x)
	xs.sort()
	for i in range(xs.size() - 1):
		var xa: float = xs[i]
		var xb: float = xs[i + 1]
		if xb - xa < 0.005:
			continue
		var cuts: Array = []  # z intervals of the holes that span this whole column
		for h in holes:
			var r: Rect2 = h
			if r.position.x <= xa + 1e-6 and r.end.x >= xb - 1e-6:
				cuts.append([r.position.y, r.end.y])
		cuts.sort_custom(func(p, q): return p[0] < q[0])
		var z := z0
		for c in cuts:
			if c[0] > z:
				_piece(xa, xb, y0, y1, z, minf(c[0], z1), colour, solid)
			z = maxf(z, c[1])
			if z >= z1:
				break
		if z < z1:
			_piece(xa, xb, y0, y1, z, z1, colour, solid)

func _piece(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String, solid: bool) -> void:
	if x1 - x0 < 0.005 or z1 - z0 < 0.005:
		return
	if colour == "":
		collider(x0, x1, y0, y1, z0, z1)
	else:
		box(x0, x1, y0, y1, z0, z1, colour, solid)

# A box in a frame laid along direction d (unit, plan coordinates) from `o`: a = along d, c = across (left of d = (-d.y, d.x)).
# Used by track furniture and wagons. solid = one collider turned by the same yaw.
func obox(o: Vector2, d: Vector2, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, colour: String, solid := false) -> void:
	if a1 - a0 < 0.005 or c1 - c0 < 0.005 or y1 - y0 < 0.005:
		return
	var mid := o + d * ((a0 + a1) * 0.5) + Vector2(-d.y, d.x) * ((c0 + c1) * 0.5)
	var yaw := atan2(-d.y, d.x)
	turned_box(mid.x, mid.y, (a1 - a0) * 0.5, (c1 - c0) * 0.5, y0, y1, yaw, colour, false)
	if solid:
		collider(mid.x - (a1 - a0) * 0.5, mid.x + (a1 - a0) * 0.5, y0, y1, mid.y - (c1 - c0) * 0.5, mid.y + (c1 - c0) * 0.5, yaw)

# A flat strip between two points (rails, ballast, curved roads), `w` wide, from y0 to y1. Not solid.
func strip(ax: float, az: float, bx: float, bz: float, w: float, y0: float, y1: float, colour: String) -> void:
	var d := Vector2(bx - ax, bz - az)
	if d.length() < 0.01:
		return
	var s := Vector2(-d.y, d.x).normalized() * (w * 0.5)
	merge.prism(PackedVector2Array([Vector2(ax, az) + s, Vector2(bx, bz) + s, Vector2(bx, bz) - s, Vector2(ax, az) - s]), y0, y1, palette_name(colour))

# One flat-shaded triangle (outward normal n), merged like boxes: fence pyramids.
func tri(p: Vector3, q: Vector3, r: Vector3, n: Vector3, colour: String) -> void:
	merge.tri(p, q, r, n, palette_name(colour))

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
var wall_seed := 0.5  # building seed 0..1 for the brick wall shader, set by depot6_walls.emit_walls (#501)

# Plaster / concrete WALLS (not props, slabs or facade trim: those go through box()) get the wall wear shader like brick (#552).
const WEAR_WALL := {"plaster": "js:js_plaster_wall", "concrete": "js:js_concrete_wall", "darkConcrete": "js:js_concrete_dark_wall"}

# holes (#579): VISUAL-only rects [{a0, a1, y0, y1}] (steel windows, glass blocks): the mesh is cut around them, the collider stays whole.
func wall(axis: String, a0: float, a1: float, c0: float, c1: float, h: float, colour: String, openings: Array = [], solid := true, base := 0.0, holes: Array = []) -> void:
	colour = WEAR_WALL.get(colour, colour)
	if colour in ["brick", "brickDark", "silicate"] or colour in WEAR_WALL.values() or colour.begins_with(WallPhoto.PREFIX):  # the whole wall shares its top and building seed, so streaks start at the real eaves (#501)
		merge.wall_data = Vector2(base + h, wall_seed)
	var from := a0
	for o in openings:
		_wall_piece(axis, from, o["a"], c0, c1, base, base + h, colour, solid, holes)
		_wall_piece(axis, o["a"], o["b"], c0, c1, base, base + float(o.get("bottom", 0.0)), colour, solid, holes)  # sill of a real window (#507)
		_wall_piece(axis, o["a"], o["b"], c0, c1, base + float(o["top"]), base + h, colour, solid, holes)
		from = o["b"]
	_wall_piece(axis, from, a1, c0, c1, base, base + h, colour, solid, holes)
	merge.wall_data = Vector2(INF, 0.5)

# Only the colliders of wall(): the look comes from a baked shape (#804).
func wall_collider(axis: String, a0: float, a1: float, c0: float, c1: float, h: float, openings: Array = [], base := 0.0) -> void:
	var from := a0
	for o in openings + [{"a": a1, "b": a1, "top": h}]:
		for p in [[from, o["a"], base, base + h], [o["a"], o["b"], base, base + float(o.get("bottom", 0.0))], [o["a"], o["b"], base + float(o["top"]), base + h]]:
			if p[1] - p[0] < 0.01 or p[3] - p[2] < 0.01:
				continue
			if axis == "z":
				collider(c0, c1, p[2], p[3], p[0], p[1])
			else:
				collider(p[0], p[1], p[2], p[3], c0, c1)
		from = o["b"]

func _wall_piece(axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, colour: String, solid: bool, holes: Array = []) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	if not holes.is_empty():
		var inside := holes.filter(func(hh): return hh["a1"] > a and hh["a0"] < b and hh["y1"] > y0 and hh["y0"] < y1)
		if not inside.is_empty():
			_wall_piece_cut(axis, a, b, c0, c1, y0, y1, colour, solid, inside)
			return
	if colour in ["brick", "brickDark", "silicate"] and b - a > 1.5 * _split():
		# Long brick wall: the mesh is cut every few metres so each piece can pick its own wear (#466); one collider.
		var n := ceili((b - a) / _split())
		for i in n:
			var a2 := a + (b - a) * float(i) / float(n)
			var b2 := a + (b - a) * float(i + 1) / float(n)
			if axis == "z":
				merge.box(c0, c1, y0, y1, a2, b2, palette_name(colour))
			else:
				merge.box(a2, b2, y0, y1, c0, c1, palette_name(colour))
		if solid:
			collider(c0, c1, y0, y1, a, b) if axis == "z" else collider(a, b, y0, y1, c0, c1)
		return
	if colour.begins_with(WallPhoto.PREFIX):  # photo brick outside, old brick inside, the same one collider (#660)
		WallPhoto.piece(merge, colour, axis, a, b, c0, c1, y0, y1)
		if solid:
			collider(c0, c1, y0, y1, a, b) if axis == "z" else collider(a, b, y0, y1, c0, c1)
		return
	if axis == "z":
		box(c0, c1, y0, y1, a, b, colour, solid)
	else:
		box(a, b, y0, y1, c0, c1, colour, solid)

# A piece with window holes (#579): a band under, a band over (full length), and the strips between the holes. Rows of windows
# above each other (the three floors of the office) are cut row by row, so the wall between two floors stays. Visual only: the collider is one box for the whole piece, as without holes.
func _wall_piece_cut(axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, colour: String, solid: bool, holes: Array) -> void:
	holes.sort_custom(func(p, q): return p["y0"] < q["y0"])
	var row_top: float = holes[0]["y1"]
	for hh in holes:
		if hh["y0"] > row_top + 0.01:  # the next row starts here: split halfway between the rows
			var cut := (row_top + float(hh["y0"])) * 0.5
			_wall_piece(axis, a, b, c0, c1, y0, cut, colour, false, holes)
			_wall_piece(axis, a, b, c0, c1, cut, y1, colour, false, holes)
			if solid:
				collider(c0, c1, y0, y1, a, b) if axis == "z" else collider(a, b, y0, y1, c0, c1)
			return
		row_top = maxf(row_top, hh["y1"])
	holes.sort_custom(func(p, q): return p["a0"] < q["a0"])
	var hy0 := y1
	var hy1 := y0
	for hh in holes:
		hy0 = minf(hy0, maxf(y0, hh["y0"]))
		hy1 = maxf(hy1, minf(y1, hh["y1"]))
	_wall_piece(axis, a, b, c0, c1, y0, hy0, colour, false)
	_wall_piece(axis, a, b, c0, c1, hy1, y1, colour, false)
	var from := a
	for hh in holes:
		_wall_piece(axis, from, maxf(from, hh["a0"]), c0, c1, hy0, hy1, colour, false)
		if float(hh["y0"]) > hy0 + 0.01:  # a hole that starts higher or ends lower than its neighbours: wall under it and over it
			_wall_piece(axis, maxf(from, hh["a0"]), hh["a1"], c0, c1, hy0, hh["y0"], colour, false)
		if float(hh["y1"]) < hy1 - 0.01:
			_wall_piece(axis, maxf(from, hh["a0"]), hh["a1"], c0, c1, hh["y1"], hy1, colour, false)
		from = maxf(from, hh["a1"])
	_wall_piece(axis, from, b, c0, c1, hy0, hy1, colour, false)
	if solid:
		collider(c0, c1, y0, y1, a, b) if axis == "z" else collider(a, b, y0, y1, c0, c1)

func _split() -> float:
	return float(Depot6Merge._d6().get("wallSplit", 8.0))

# Meshes (distance-switched) and one StaticBody3D with a BoxShape3D per collider. Returns the zone node.
func finish(parent: Node3D, range_end: float, margin: float, cast_shadow := true) -> Node3D:
	var node := Node3D.new()
	node.name = zone_name
	parent.add_child(node)
	for mi in merge.build(node, range_end, margin, cast_shadow):
		meshes += 1
		tris += int(mi.get_meta("tris"))
	for cm in custom_meshes:  # same distance switch as the merged meshes
		var cmi := MeshInstance3D.new()
		cmi.mesh = cm["mesh"]
		cmi.position = cm["pos"]
		cmi.rotation.y = float(cm.get("yaw", 0.0))
		if cm.has("name"):
			cmi.name = String(cm["name"])
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cm.get("shadow", cast_shadow) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a mesh may opt out (grass, #558)
		if range_end > 0.0:
			cmi.visibility_range_end = range_end + float(cm["radius"])
			cmi.visibility_range_end_margin = margin
		cmi.set_meta("tris", cm["tris"])
		node.add_child(cmi)
		meshes += 1
		tris += int(cm["tris"])
	Depot6Shapes.merge(self, node, range_end, margin, cast_shadow)  # counts its own meshes and tris
	for ln in lamp_nodes:
		var lamp := Depot6LampFlicker.new()
		lamp.position = ln["pos"]
		lamp.setup(ln["size"], ln["flicker"], float(ln["seed"]), ln.get("opts", {}))
		node.add_child(lamp)
		meshes += 1
	for lt in lights:  # parented to the zone node, so they switch off with the zone
		var sl := Depot6CobraLamps.make_light(lt["cfg"])
		sl.position = lt["pos"]
		node.add_child(sl)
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
			if absf(float(bx[2])) > 1e-6 or absf(float(bx[3])) > 1e-6:
				cs.rotation = Vector3(bx[3], bx[2], 0.0)
			body.add_child(cs)
	return node
