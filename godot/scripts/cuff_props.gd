# The things of the handcuffs (#241) that lie in a place: a guards' crate for what they take from you (no place in the game has
# one since #1117: it is gone for good; the code stays for old saves and a future place), the bits of wire you can pick the lock with and the sharp edges to rub the cuffs on. Positions per place: data/cuffing.json PLACES.
# A place with no crate there has none: what is taken is gone. Added by depot6_builder.gd. Test: test/cuffed_state_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Sfx := preload("res://scripts/sfx.gd")
const HandsArt := preload("res://scripts/cuff_hands_art.gd")
const HandsView := preload("res://scripts/cuff_hands_view.gd")

const WIRE_RANGE := 30.0   # metres: a bit of wire is not drawn past this

var place_id := ""
var data: Dictionary = {}   # tests may hand their own {"crate": ..., "wires": ...}; else read from cuffing.json

var _crate: Node3D
var _spot: Interactable
var _loot: Node3D           # the junk seen in the crate while something is in it
var _wires: Array[Node3D] = []
var _edges: Array[Node3D] = []

# Takes from the bag everything a guard takes and puts it in the crate of `key` ("" = no crate: it is gone). All of the bag
# goes; an item with "illegal": true in items.json is always taken, one with "confiscate": false would be left (none yet).
static func confiscate(gs: Node, key: String) -> Array:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var bag: Array = gs.state["bag"]
	var taken: Array = []
	for i in range(bag.size() - 1, -1, -1):
		var item: Dictionary = items.get(String(bag[i]), {})
		if bool(item.get("illegal", false)) or bool(item.get("confiscate", true)):
			taken.push_front(gs.bag_remove_at(i))
	if key != "" and not taken.is_empty():
		var all: Dictionary = gs.state["confiscated"]
		var list: Array = all.get(key, [])
		list.append_array(taken)
		all[key] = list
	return taken

func _ready() -> void:
	add_to_group("cuff_props")
	if data.is_empty():
		data = (GameData.load_data("cuffing")["PLACES"] as Dictionary).get(place_id, {})
	if data.has("crate"):
		_build_crate(data["crate"])
		add_to_group("cuff_stash")
	for w in data.get("wires", []):
		_build_wire(w)
	for e in data.get("edges", []):
		_build_edge(e)
	refresh()

func crate_node() -> Node3D:
	return _crate

func wire_node(i: int) -> Node3D:
	return _wires[i]

func edge_node(i: int) -> Node3D:
	return _edges[i]

func _stored() -> Array:
	return (get_node("/root/GameState").state["confiscated"] as Dictionary).get(place_id, [])

# Shows what is in the crate (and whether there is anything to take).
func refresh() -> void:
	if _crate == null:
		return
	var full := not _stored().is_empty()
	_loot.visible = full
	_spot.enabled = full

# Back into the bag, as much as fits; the rest stays for another trip.
func _on_crate_used() -> void:
	var gs := get_node("/root/GameState")
	var left: Array = []
	var got := 0
	for id in _stored():
		if gs.bag_add(String(id)):
			got += 1
		else:
			left.append(id)
	(gs.state["confiscated"] as Dictionary)[place_id] = left
	if got > 0:
		Sfx.play("pickup", float(GameData.load_data("raidSounds")["RAID_SOUNDS"]["ui"]["pickupVolumeHeavy"]))
		gs.save_game()
	refresh()

# Every bit of wire lies there again: after a new cuffing, and when the last one has snapped (never stuck for good).
func refill_wires() -> void:
	for w in _wires:
		w.visible = true

func wires_left() -> int:
	var n := 0
	for w in _wires:
		if w.visible:
			n += 1
	return n

func _process(_delta: float) -> void:
	# Only cuffed hands with no wire yet may take one.
	var player := get_tree().get_first_node_in_group("player")
	var cuffs: Node = null if player == null else player.get_node_or_null("Cuffs")
	var want: bool = cuffs != null and cuffs.cuffed and not cuffs.has_wire
	for w in _wires:
		(w.get_node("Spot") as Interactable).enabled = want and w.visible
	for e in _edges:
		(e.get_node("Spot") as Interactable).enabled = cuffs != null and cuffs.cuffed

# ---- looks ------------------------------------------------------------------------------------------------------

# An old plank crate, open on top, with the lid stood against its back: DEPOZYT painted on the front.
func _build_crate(at: Dictionary) -> void:
	var pos: Array = at["pos"]
	_crate = Node3D.new()
	_crate.name = "Crate"
	_crate.position = Vector3(pos[0], pos[1], pos[2])
	_crate.rotation.y = deg_to_rad(float(at.get("yawDeg", 0.0)))   # local -Z is the front
	add_child(_crate)
	var wood := _surface()
	var dark := _surface()
	var steel := _surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 241
	_box(dark, Vector3(0.0, 0.03, 0.0), Vector3(0.62, 0.04, 0.42))
	for level in 3:   # three planks a side with gaps, none quite straight
		var y := 0.09 + 0.13 * level
		for z in [-0.215, 0.215]:
			_box(wood, Vector3(rng.randf_range(-0.008, 0.008), y, z), Vector3(0.66, 0.11, 0.025), rng.randf_range(-0.012, 0.012))
		for x in [-0.318, 0.318]:
			_box(wood, Vector3(x, y, rng.randf_range(-0.008, 0.008)), Vector3(0.025, 0.11, 0.4))
	for x in [-0.32, 0.32]:
		for z in [-0.215, 0.215]:
			_box(dark, Vector3(x, 0.22, z), Vector3(0.055, 0.44, 0.055))
			_box(steel, Vector3(x, 0.415, z), Vector3(0.062, 0.035, 0.062))
	for i in 4:   # the lid leans on the back
		_box(wood, Vector3(-0.24 + 0.16 * i, 0.33, 0.29), Vector3(0.14, 0.62 - 0.03 * (i % 2), 0.025), 0.0, 0.14)
	for y in [0.14, 0.46]:
		_box(dark, Vector3(0.0, y, 0.274 + (y - 0.33) * 0.14), Vector3(0.62, 0.06, 0.02), 0.0, 0.14)
	_mesh(_crate, wood, "wood")
	_mesh(_crate, dark, "woodDark")
	_mesh(_crate, steel, "rust")
	var sign := Label3D.new()
	sign.name = "CrateSign"   # not one of the wall signs (depot6_wall_details_test counts those)
	sign.text = "DEPOZYT"
	sign.font_size = 40
	sign.outline_size = 0
	sign.pixel_size = 0.0022
	sign.modulate = Palette.NEAR_BLACK
	sign.shaded = true
	sign.position = Vector3(0.01, 0.22, -0.231)
	sign.rotation = Vector3(0.0, PI, 0.03)
	_crate.add_child(sign)
	# what lies in it: a coil of cable, a pipe end, a couple of lumps
	_loot = Node3D.new()
	_crate.add_child(_loot)
	var cable := _surface()
	var scrap := _surface()
	var coil := TorusMesh.new()
	coil.inner_radius = 0.07
	coil.outer_radius = 0.15
	coil.rings = 9
	coil.ring_segments = 5
	cable.append_from(coil, 0, Transform3D(Basis.from_euler(Vector3(0.12, 0.0, -0.08)), Vector3(-0.11, 0.31, -0.01)))
	_box(scrap, Vector3(0.12, 0.3, 0.03), Vector3(0.07, 0.07, 0.3), 0.5)
	_box(scrap, Vector3(0.18, 0.33, -0.08), Vector3(0.13, 0.1, 0.11), -0.4)
	var filler := _surface()
	_box(filler, Vector3(0.0, 0.17, 0.0), Vector3(0.55, 0.24, 0.36))
	_mesh(_loot, filler, "rust")
	_mesh(_loot, cable, "sootBlack")
	_mesh(_loot, scrap, "copper")
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.68, 0.44, 0.46)
	shape.shape = box
	shape.position.y = 0.22
	body.add_child(shape)
	_crate.add_child(body)
	_spot = InteractableScript.new()
	_spot.name = "Spot"
	_spot.prompt_text = "Zabierz swoje rzeczy"
	_spot.add_box(Vector3(0.78, 0.6, 0.6), Vector3(0.0, 0.3, 0.0))
	_crate.add_child(_spot)
	_spot.used.connect(_on_crate_used)

func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _box(st: SurfaceTool, at: Vector3, size: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	var m := BoxMesh.new()
	m.size = size
	st.append_from(m, 0, Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), at))

func _mesh(parent: Node3D, st: SurfaceTool, colour: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Depot6Merge.material(String(GameData.load_data("depot6/shells")["colors"][colour]))   # the depot's worn surfaces
	parent.add_child(mi)
	return mi

# A forearm's length of bent wire on the ground.
func _build_wire(at: Array) -> void:
	var n := Node3D.new()
	n.name = "Wire%d" % _wires.size()
	n.position = Vector3(at[0], at[1], at[2])
	n.rotation.y = 1.3 * _wires.size()
	add_child(n)
	_wires.append(n)
	var st := _surface()
	var pts := [Vector3(-0.17, 0.012, 0.02), Vector3(-0.08, 0.012, -0.02), Vector3(0.02, 0.03, 0.015), Vector3(0.11, 0.012, 0.0), Vector3(0.13, 0.012, -0.07), Vector3(0.09, 0.012, -0.09)]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var d: Vector3 = pts[i + 1] - a
		var c := CylinderMesh.new()
		c.top_radius = 0.007
		c.bottom_radius = 0.007
		c.height = d.length() + 0.008
		c.radial_segments = 5
		c.rings = 0
		st.append_from(c, 0, Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), a + d * 0.5))
	var mi := _mesh(n, st, "alu")
	mi.visibility_range_end = WIRE_RANGE
	var spot := InteractableScript.new()
	spot.name = "Spot"
	spot.prompt_text = "Podnieś drut"
	spot.usable_cuffed = true
	spot.enabled = false
	spot.add_box(Vector3(0.6, 0.35, 0.6), Vector3(0.0, 0.14, 0.0))
	n.add_child(spot)
	spot.used.connect(_on_wire_used.bind(n))

# What is left of a sheet-steel post (#1050): one piece of 4 mm plate, bent and torn off knee to hip high, out of a broken lump
# of concrete. The same picture as the stump under your hands in the rubbing view (materials/cuffs/stump.png): brown with rust,
# the one bright spot is the notch the chains have worn. Along the plate from its folded flange to the free side:
# [x, z, height of the torn top, how far the top leans out].
const PLATE := [[-0.150, 0.115, 0.300, 0.006], [-0.166, 0.050, 0.405, -0.004], [-0.160, 0.008, 0.360, 0.004], [-0.138, 0.000, 0.520, 0.030], [-0.112, -0.003, 0.455, 0.012],
	[-0.086, -0.004, 0.548, -0.022], [-0.058, -0.003, 0.500, -0.006], [-0.030, 0.000, 0.522, 0.004], [-0.004, 0.002, 0.505, 0.0], [0.012, 0.003, 0.462, 0.0],
	[0.030, 0.004, 0.462, 0.0], [0.046, 0.005, 0.508, 0.004], [0.072, 0.006, 0.486, 0.014], [0.096, 0.004, 0.560, 0.045], [0.112, 0.001, 0.440, 0.020],
	[0.138, -0.006, 0.395, 0.0], [0.156, -0.018, 0.452, -0.028], [0.176, -0.040, 0.270, -0.012]]
const NOTCH := 9.5   # where on that list the worn notch is
const THICK := 0.004

func _torn_plate() -> ArrayMesh:
	var st := _surface()
	var face := HandsArt.FACE
	var edge := HandsArt.TORN_EDGE
	var last := PLATE.size() - 1
	# the picture's own bright groove comes out at the notch; the rest of it is spread over the two sides
	var u := func(i: float) -> float:
		return HandsArt.GROOVE_U * i / NOTCH if i < NOTCH else lerpf(HandsArt.GROOVE_U, 1.0, (i - NOTCH) / (last - NOTCH))
	var spot := func(i: int, row: int) -> Vector3:   # rows: 0 the torn top, 1 where it starts to lean, 2 a dent, 3 in the ground
		var p: Array = PLATE[i]
		var top: float = p[2]
		var k: float = [1.0, 0.0, 0.0, 0.0][row]
		var bulge: float = [0.0, 0.004, 0.016 * sin(i * 0.55), 0.0][row]
		return Vector3(p[0], [top, minf(top - 0.07, 0.37), 0.19, -0.03][row], float(p[1]) + float(p[3]) * k + bulge)
	var normal := func(i: int) -> Vector3:
		var a: Array = PLATE[maxi(i - 1, 0)]
		var b: Array = PLATE[mini(i + 1, last)]
		return Vector3(b[1] - a[1], 0.0, a[0] - b[0]).normalized()
	# In the yellow torch light the picture's rust comes out orange (close to the eyes, in the rubbing view, it does not):
	# a grey film over all of it but the notch.
	var shade := func(i: int, row: int) -> Color:
		return Color.WHITE if row == 0 and absf(i - NOTCH) < 1.0 else Palette.GUARD_CUFF_STEEL
	for i in last:
		for s: float in [-1.0, 1.0]:
			for row in 3:
				var q := []
				var t := []
				var shades := []
				for c: Array in [[i, row], [i + 1, row], [i + 1, row + 1], [i, row + 1]]:
					var p: Vector3 = spot.call(c[0], c[1])
					shades.append(shade.call(c[0], c[1]))
					q.append(p + normal.call(c[0]) * THICK * 0.5 * s)
					# measured down from the torn edge itself, so the rubbed rim follows every tooth
					var down: float = [0.0, 0.0, 0.62, 1.0][c[1]] if c[1] != 1 else clampf((float(PLATE[c[0]][2]) - p.y) / 0.55, 0.0, 0.6)
					t.append((face.position + Vector2(u.call(float(c[0])), down) * (face.size - Vector2.ONE)) / HandsArt.SIZE)
				_quad(st, q, t, normal.call(i) * s, shades)
		var a: Vector3 = spot.call(i, 0)
		var b: Vector3 = spot.call(i + 1, 0)
		var na: Vector3 = normal.call(i) * THICK * 0.5
		var nb: Vector3 = normal.call(i + 1) * THICK * 0.5
		var e := func(k: float, v: float) -> Vector2: return (edge.position + Vector2(u.call(k), v) * (edge.size - Vector2.ONE)) / HandsArt.SIZE
		_quad(st, [a - na, b - nb, b + nb, a + na], [e.call(float(i), 0.0), e.call(i + 1.0, 0.0), e.call(i + 1.0, 1.0), e.call(float(i), 1.0)], Vector3.UP,
			[shade.call(i, 0), shade.call(i + 1, 0), shade.call(i + 1, 0), shade.call(i, 0)])
	return st.commit()

# Four corners in a ring; `out` = the side it is seen from.
func _quad(st: SurfaceTool, q: Array, uv: Array, out: Vector3, shades := []) -> void:
	var n: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
	var order := [0, 1, 2, 0, 2, 3] if n.dot(out) < 0.0 else [0, 2, 1, 0, 3, 2]
	for k: int in order:
		st.set_normal(-n if n.dot(out) < 0.0 else n)
		st.set_uv(uv[k])
		if not shades.is_empty():
			st.set_color(shades[k])
		st.add_vertex(q[k])

# The lump of footing it stands in: heaved up on one side, a corner broken off and lying beside it.
func _broken_foot() -> SurfaceTool:
	var st := _surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1050 + _edges.size()
	for l: Array in [[Vector3(0.0, 0.0, 0.03), Vector2(0.25, 0.17), 0.075, 9], [Vector3(-0.27, 0.0, -0.13), Vector2(0.065, 0.05), 0.05, 5]]:
		var low := []
		var top := []
		for i in int(l[3]):
			var a := TAU * i / int(l[3])
			var r := rng.randf_range(0.82, 1.15)
			low.append(l[0] + Vector3(cos(a) * l[1].x * r, -0.02, sin(a) * l[1].y * r))
			top.append(l[0] + Vector3(cos(a) * l[1].x * r * 0.72, float(l[2]) * rng.randf_range(0.5, 1.15), sin(a) * l[1].y * r * 0.72))
		var mid: Vector3 = l[0] + Vector3(0.0, float(l[2]), 0.0)
		for i in low.size():
			var j := (i + 1) % low.size()
			var out: Vector3 = (low[i] + low[j]) * 0.5 - l[0]
			_quad(st, [top[i], top[j], low[j], low[i]], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], out + Vector3(0, 0.02, 0))
			_quad(st, [mid, top[i], top[j], mid], [Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.5)], Vector3.UP)
	return st

func _build_edge(at: Array) -> void:
	var n := Node3D.new()
	n.name = "Edge%d" % _edges.size()
	n.position = Vector3(at[0], at[1], at[2])
	n.rotation.y = 0.5 + 1.9 * _edges.size()
	add_child(n)
	_edges.append(n)
	var plate := MeshInstance3D.new()
	plate.name = "Plate"
	plate.mesh = _torn_plate()
	var rust := HandsView.matte("stump")
	rust.vertex_color_use_as_albedo = true
	rust.vertex_color_is_srgb = true
	plate.material_override = rust
	n.add_child(plate)
	_mesh(n, _broken_foot(), "asphalt")
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.38, 0.55, 0.12)
	shape.shape = box
	shape.position = Vector3(0.0, 0.275, 0.02)
	body.add_child(shape)
	n.add_child(body)
	var spot := InteractableScript.new()
	spot.name = "Spot"
	spot.prompt_text = "Przetrzyj kajdanki o ostrą krawędź"
	spot.usable_cuffed = true
	spot.enabled = false
	spot.add_box(Vector3(0.7, 0.8, 0.6), Vector3(0.0, 0.38, 0.0))
	n.add_child(spot)
	spot.used.connect(_on_edge_used.bind(n))

func _on_edge_used(n: Node3D) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var cuffs: Node = null if player == null else player.get_node_or_null("Cuffs")
	if cuffs != null:
		cuffs.call("start_rub", n)

func _on_wire_used(n: Node3D) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var cuffs: Node = null if player == null else player.get_node_or_null("Cuffs")
	if cuffs == null or not cuffs.cuffed or cuffs.has_wire or not n.visible:
		return
	n.visible = false
	(n.get_node("Spot") as Interactable).enabled = false
	cuffs.call("take_wire")
