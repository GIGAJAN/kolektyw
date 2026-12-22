# The cellar wardrobe itself (#679): the box, two doors on their hinges, and while it is open the stored things on its shelves.
# It stands in the live cellar as a child of the Stash node and takes the place of the plain old model there. Its own frame:
# x right as you face it, y up from the floor, z towards you, 0 = the front edge. The player's collision stays the place's own.
# One heap per kind = one mesh. Which place a kind has and how many pieces are drawn: data/stash_view.json.
extends Node3D

const Things := preload("res://scripts/stash_cupboard_things.gd")
const Items := preload("res://scripts/bag_sack_items.gd")
const Paint := preload("res://scripts/stash_cupboard_art.gd")
const HALF := 0.5    # half its width
const DEEP := 0.55
const FOOT := 0.12
const TOP := 1.85
const DOOR_H := 1.73

var heaps := {}        # id -> {node, rest: Transform3D, at: Vector3 (its middle, own frame), half: Vector2, drawn: int, layer: String}
var swing := 0.0       # 0 = shut, 1 = open
var want_open := false: set = _want

var _cfg: Dictionary
var _doors: Array[Node3D] = []
var _tin: Node3D
var _b := Things.new()

func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	_add(_b.build(_box), self)
	for d in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3(-HALF if d == 0 else HALF, 0, 0)
		add_child(hinge)
		_add(_b.build(_door.bind(d)), hinge)
		var inside := Node3D.new()  # the frame of what hangs on it: x right as you look at the board, z out of it
		inside.rotation.y = PI
		hinge.add_child(inside)
		_doors.append(hinge)
	_place_doors()
	set_process(false)

func _add(m: Mesh, parent: Node3D, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat if mat != null else Things.skin()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(mi)
	return mi

# ---- the wardrobe ----

func _box() -> void:
	var mid := (FOOT + TOP) * 0.5
	var h := (TOP - FOOT) * 0.5
	var back := -DEEP
	for s: float in [-1.0, 1.0]:
		_b.face("side", Vector3(s * HALF, mid, back * 0.5), Vector3(0, 0, DEEP * 0.5 * -s), Vector3(0, -h, 0), Vector3(s, 0, 0))
		_b.face("inner", Vector3(s * (HALF - 0.02), mid, back * 0.5), Vector3(0, 0, DEEP * 0.5 * s), Vector3(0, -h, 0), Vector3(-s, 0, 0))
		_b.block("raw", Vector3(s * (HALF - 0.01), mid, -0.004), Vector3(0.02, h * 2.0, 0.008))
	_b.face("back", Vector3(0, mid, back + 0.012), Vector3(HALF - 0.02, 0, 0), Vector3(0, -h, 0), Vector3.BACK)
	_b.face("inner", Vector3(0, mid, back), Vector3(HALF, 0, 0), Vector3(0, -h, 0), Vector3.FORWARD)
	var shelves: Array = _cfg["shelves"]
	for i in shelves.size():
		var y: float = shelves[i]
		var front := -0.012 if i == 0 else -0.035  # the shelves stand back a little, the doors must shut
		var z := (front + back) * 0.5
		# Only the bottom lies true; the others were put in by hand
		var tilt := Basis(Vector3.BACK, [0.0, 0.006, -0.007, 0.004, -0.005][i])
		_b.face("shelf%d" % i, Vector3(0, y, z), tilt.x * (HALF - 0.02), Vector3(0, 0, (front - back) * 0.5), Vector3.UP)
		_b.face("raw", Vector3(0, y - 0.02, z), tilt.x * (HALF - 0.02), Vector3(0, 0, (front - back) * 0.5), Vector3.DOWN)
		_b.face("raw", Vector3(0, y - 0.01, front), tilt.x * (HALF - 0.02), Vector3(0, -0.01, 0), Vector3.BACK)
		if i > 0:
			_fringe(i, y, front + 0.003, tilt)
	# The cornice: a board with a moulding, knocked about
	_b.block("cornice", Vector3(0, TOP + 0.024, back * 0.5 + 0.012), Vector3(HALF * 2.0 + 0.06, 0.048, DEEP + 0.064))
	_b.face("top", Vector3(0, TOP + 0.0485, back * 0.5 + 0.012), Vector3(HALF + 0.03, 0, 0), Vector3(0, 0, DEEP * 0.5 + 0.032), Vector3.UP)
	for x: float in [-HALF + 0.05, HALF - 0.05]:
		for z: float in [-0.05, back + 0.05]:
			if x > 0.0 and z > -0.1:  # one foot is gone: two bricks' worth of wood instead
				_b.block("raw", Vector3(x, 0.03, z - 0.01), Vector3(0.12, 0.058, 0.1), Basis(Vector3.UP, 0.2))
				_b.block("raw", Vector3(x + 0.006, 0.09, z), Vector3(0.1, 0.06, 0.08), Basis(Vector3.UP, -0.12))
			else:
				_b.block("cornice", Vector3(x, FOOT * 0.5, z), Vector3(0.062, FOOT, 0.062))

# Newspaper folded over the edge of a shelf, cut in points; no two points alike, and some have been torn off.
func _fringe(i: int, y: float, z: float, tilt: Basis) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6790 + i
	var n := 15
	var w := (HALF - 0.022) * 2.0 / n
	var r := Paint.rect("fringe")
	for k in n:
		var x := -HALF + 0.022 + k * w
		var low := rng.randf_range(0.034, 0.05)
		if rng.randf() < 0.16:
			low = 0.014
		var pts := [Vector3(x, 0, 0), Vector3(x + w, 0, 0), Vector3(x + w, -0.014, 0.001), Vector3(x + w * rng.randf_range(0.35, 0.65), -low, rng.randf_range(0.002, 0.009)), Vector3(x, -0.014, 0.001)]
		var uv := []
		for q in pts.size():
			uv.append(r.position + r.size * Vector2(clampf((pts[q].x + HALF) / (HALF * 2.0), 0, 1), clampf(-pts[q].y / 0.052, 0, 1)))
			pts[q] = Vector3(0, y + 0.0015, z) + tilt * pts[q]
		for t: Array in [[0, 1, 2], [0, 2, 4], [4, 2, 3]]:
			_b._tri([pts[t[0]], pts[t[1]], pts[t[2]]], [Vector3.BACK, Vector3.BACK, Vector3.BACK], [uv[t[0]], uv[t[1]], uv[t[2]]])

# A door in the frame of its hinge, shut. d: 0 = left (reaches to +x), 1 = right (reaches to -x).
func _door(d: int) -> void:
	var s := 1.0 if d == 0 else -1.0
	var mid := Vector3(s * 0.249, FOOT + DOOR_H * 0.5, 0.012)
	var up := Vector3(0, -DOOR_H * 0.5, 0)
	_b.face("front", mid + Vector3(0, 0, 0.0115), Vector3(0.249, 0, 0), up, Vector3.BACK, Rect2(d * 0.5, 0, 0.5, 1))
	_b.face("inside", mid - Vector3(0, 0, 0.0115), Vector3(-0.249, 0, 0), up, Vector3.FORWARD, Rect2(d * 0.5, 0, 0.5, 1))
	for e: Array in [[Vector3(s * 0.249, 0, 0), Vector3(0.002, DOOR_H, 0.023)], [Vector3(-s * 0.249, 0, 0), Vector3(0.002, DOOR_H, 0.023)], [up, Vector3(0.498, 0.002, 0.023)], [-up, Vector3(0.498, 0.002, 0.023)]]:
		_b.block("raw", mid + e[0], e[1])
	if d == 0:  # the old pull, one screw left; the hasp that was added when things started to vanish
		_b.rod("handle", [Vector3(0.445, 1.02, 0.026), Vector3(0.446, 1.02, 0.05), Vector3(0.436, 0.9, 0.05), Vector3(0.436, 0.9, 0.026)], 0.006, 5)
		_b.block("nail", Vector3(0.462, 1.16, 0.027), Vector3(0.062, 0.03, 0.005))
	else:  # its pull is gone: a loop of rope through the two holes
		_b.rod("rope", [Vector3(-0.44, 1.0, 0.024), Vector3(-0.443, 0.99, 0.045), Vector3(-0.451, 0.93, 0.052), Vector3(-0.439, 0.875, 0.05), Vector3(-0.429, 0.92, 0.052), Vector3(-0.437, 0.96, 0.024)], 0.0048, 5)
		_b.block("nail", Vector3(-0.462, 1.16, 0.027), Vector3(0.05, 0.03, 0.005))
		_b.rod("nail", [Vector3(-0.466, 1.172, 0.026), Vector3(-0.466, 1.172, 0.046), Vector3(-0.466, 1.148, 0.046), Vector3(-0.466, 1.148, 0.026)], 0.004, 4)
		var lock := Things.make("padlock")
		var hang := Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.UP, 0.3), Vector3(-0.466, 1.142, 0.05))
		_b._st.append_from(lock, 0, hang)
	for id: String in _cfg["things"]:
		var p: Dictionary = _cfg["things"][id]
		if p["on"] == ("left" if d == 0 else "right"):
			var hook := Transform3D(Basis(Vector3.UP, PI), Vector3(-p["at"][0], float(p["at"][1]) + _ring_of(id), 0.0))
			_b._st.append_from(Things.make("hook"), 0, hook)

# How far over a coil's middle its nail sits: just under the inner side of the ring.
func _ring_of(id: String) -> float:
	var a := Items.mesh_of(id).get_aabb()
	return a.size.z * 0.5 * 0.68

# ---- the things ----

func place_of(id: String) -> Vector3:
	return heaps[id]["at"]

# Puts the stored things in: [{id, layer: "thing" | "metal", count, kg}], the money, the bag. New heaps drop in softly.
func fill(list: Array, money: float, bag: Array, bag_full: float, fall: bool) -> void:
	var had := heaps.keys()
	var was := {}
	for id: String in had:
		was[id] = heaps[id]["drawn"]
	empty()
	_tin = Node3D.new()
	var t: Dictionary = _cfg["tin"]
	_tin.position = _v(t["at"]) + Vector3(0, sin(deg_to_rad(t["tilt"])) * 0.128, 0)
	_tin.basis = Basis(Vector3.UP, deg_to_rad(t["turn"])) * Basis(Vector3.RIGHT, deg_to_rad(t["tilt"]))
	add_child(_tin)
	_add(Things.make("tin"), _tin)
	for e: Dictionary in list:
		if e["layer"] == "metal":
			_metal(e)
		else:
			_thing(e)
	_money(money)
	if not bag.is_empty():
		_bag(bag, bag_full)
	if fall:
		for id: String in heaps:
			if id != "money" and id != "bag" and was.get(id, 0) != heaps[id]["drawn"]:
				(heaps[id]["node"] as Node3D).position.y += float(_cfg["drop"])
	set_process(true)

func empty() -> void:
	for id: String in heaps:
		(heaps[id]["node"] as Node3D).queue_free()
	heaps = {}
	if _tin != null:
		_tin.queue_free()
		_tin = null

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _pose(p: Dictionary) -> Basis:
	match p.get("pose", "flat"):
		"stand": return Basis(Vector3.RIGHT, PI * 0.5)
		"side": return Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
	return Basis.IDENTITY

# One mesh of the first `n` spots of a place. Shelf things sit on their lowest point, hanging ones against the board.
func _pile(mesh: Mesh, p: Dictionary, n: int, rnd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var s: Array = p["spots"][i]
		var turn := deg_to_rad(float(p.get("yaw", 0.0)) + s[3])
		var b := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -deg_to_rad(p.get("lean", 0.0))) * _pose(p)
		if p.get("hang", false):
			b = Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5) + PI * (i % 2)) * Basis(Vector3.RIGHT, 0.04) * _pose(p)
		var box := Transform3D(b) * mesh.get_aabb()
		var low := INF
		for v: Vector3 in mesh.get_faces():
			low = minf(low, (b * v).y)
		var o := _v(s)
		var c := box.get_center()
		if p.get("hang", false):
			o += Vector3(-c.x, -c.y, -box.position.z)
		else:
			o += Vector3(-c.x, -low, -c.z)
		st.append_from(mesh, 0, Transform3D(b, o))
	return st.commit()

func _heap(id: String, layer: String, mesh: ArrayMesh, mat: Material, at: Vector3, parent: Node3D, drawn: int) -> MeshInstance3D:
	var mi := _add(mesh, parent, mat)
	mi.position = at
	var box := AABB()
	var first := true
	var open := _in_mine(parent)
	for v: Vector3 in mesh.get_faces():
		var q := open * (v + at)
		box = AABB(q, Vector3.ZERO) if first else box.expand(q)
		first = false
	heaps[id] = {"node": mi, "rest": mi.transform, "at": box.get_center(), "half": Vector2(box.size.x, box.size.y) * 0.5, "drawn": drawn, "layer": layer}
	return mi

# From the frame of a part of the wardrobe to the wardrobe's, with the doors open (whatever they do right now).
func _in_mine(part: Node3D) -> Transform3D:
	if part == self:
		return Transform3D.IDENTITY
	for d in 2:
		if part == _doors[d].get_child(1):
			return _door_at(d, 1.0) * part.transform
	return part.transform

func _thing(e: Dictionary) -> void:
	var id: String = e["id"]
	var p: Dictionary = _cfg["things"].get(id, {"on": "box", "at": [0.0, 1.9, -0.4], "spots": [[0, 0, 0, 10]]})  # a new kind without a place: on top
	var n := mini(int(e["count"]), (p["spots"] as Array).size())
	var parent: Node3D = self
	var at := _v(p["at"])
	match p["on"]:
		"left":
			parent = _doors[0].get_child(1)
		"right":
			parent = _doors[1].get_child(1)
		"tin": parent = _tin
	_heap(id, "thing", _pile(Items.mesh_of(id), p, n, 679 + absi(id.hash()) % 9999), Items.material(), at, parent, n)

func _metal(e: Dictionary) -> void:
	var id: String = e["id"]
	var p: Dictionary = _cfg["metals"].get(id, {"at": [0.0, 1.37, -0.3], "kg": 1.0, "spots": [[0, 0, 0, 0]]})
	var n := clampi(ceili(float(e["kg"]) / float(p["kg"])), 1, (p["spots"] as Array).size())
	var shape: String = id if _b.has_method("_s_" + id) else "steel"
	var mesh := _pile(Things.make(shape), p, n, 1)
	if _b.has_method("_s_tray_" + id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.004, 0.012)))
		st.append_from(Things.make("tray_" + id), 0, Transform3D(Basis(Vector3.UP, 0.12 * sin(p["at"][0] * 40.0)), Vector3.ZERO))
		mesh = st.commit()
	_heap(id, "metal", mesh, Things.skin(), _v(p["at"]), self, n)

# A tea tin with rolls of notes stuck in it: the more money, the more rolls.
func _money(rub: float) -> void:
	var c: Dictionary = _cfg["money"]
	var n := 0
	for limit: float in c["steps"]:
		n += 1 if rub >= limit else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 50
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(Things.make("caddy"), 0, Transform3D.IDENTITY)
	for i in maxi(0, n - 1):
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else 0.027)
		var lean := Basis(Vector3(sin(a), 0, -cos(a)).normalized(), -0.18) if i > 0 else Basis.IDENTITY
		st.append_from(Things.make("note_roll"), 0, Transform3D(lean, o + Vector3(0, 0.072 + rng.randf_range(-0.006, 0.012), 0)))
	if n > 0:
		st.append_from(Things.make("note"), 0, Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.012, 0.0, 0.075)))
	_heap("money", "money", st.commit(), Things.skin(), _v(c["at"]), self, n)

# The sack you came with, by the open door. A few small things show in its mouth.
func _bag(bag: Array, f: float) -> void:
	var c: Dictionary = _cfg["bag"]
	var mi := _heap("bag", "bag", Things.sack(f, c), null, _v(c["at"]), self, bag.size())
	mi.material_override = null
	mi.rotation.y = deg_to_rad(c["turn"])
	heaps["bag"]["rest"] = mi.transform
	var y := lerpf(c["tall"][0], c["tall"][1], f) * 0.7
	var r := lerpf(c["radius"][0], c["radius"][1], f)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for id: String in bag:
		var s := Items.mesh_of(id).get_aabb().size
		if maxf(s.x, s.z) < r * 1.5 and n < 3:
			var b := Basis(Vector3.UP, n * 2.1) * Basis(Vector3.RIGHT, 0.5)
			st.append_from(Items.mesh_of(id), 0, Transform3D(b, Vector3(0, y + n * 0.02, 0) + b.z * 0.03))
			n += 1
	if n > 0:
		_add(st.commit(), mi, Items.material())

# ---- movement ----

func _want(on: bool) -> void:
	want_open = on
	set_process(true)

func _door_at(d: int, k: float) -> Transform3D:
	var e := smoothstep(0.0, 1.0, k)
	if d == 1:
		e = smoothstep(0.0, 1.0, clampf(k * 1.12 - 0.12, 0.0, 1.0))  # one after the other
	var b := Basis(Vector3.UP, deg_to_rad(float(_cfg["doors"]["open"][d])) * e)
	if d == 1:  # its upper hinge has let go: it hangs, and scrapes when it moves
		b = Basis(Vector3.BACK, deg_to_rad(float(_cfg["doors"]["sag"]))) * b
	return Transform3D(b, _doors[d].position)

func _place_doors() -> void:
	for d in 2:
		_doors[d].basis = _door_at(d, swing).basis

var chosen := ""

func _process(delta: float) -> void:
	var to := 1.0 if want_open else 0.0
	if swing != to:
		swing = move_toward(swing, to, delta / float(_cfg["doors"]["seconds"]))
		_place_doors()
		if swing == 0.0:
			empty()
	var k := 1.0 - exp(-float(_cfg["settle"]) * delta)
	for id: String in heaps:
		var n: Node3D = heaps[id]["node"]
		var want: Transform3D = heaps[id]["rest"]
		if id == chosen:  # pulled out towards you a little
			want.origin += Vector3(0, 0.25, 1.0) * float(_cfg["nudge"]) if n.get_parent() != _tin else Vector3(0, 0.6, 0) * float(_cfg["nudge"])
		if not n.position.is_equal_approx(want.origin):  # a thing at rest must stay untouched, or every lamp redraws its shadow
			n.position = n.position.lerp(want.origin, k) if n.position.distance_to(want.origin) > 0.0004 else want.origin
	if swing == 0.0 and not want_open:
		set_process(false)
