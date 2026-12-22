# The things of the handcuffs (#241) that lie in a place: the guards' crate, where everything they take from you ends up (and
# where you can steal it back), the bits of wire you can pick the lock with and the sharp edges to rub the cuffs on. Positions per place: data/cuffing.json PLACES.
# A place with no crate there has none: what is taken is gone. Added by depot6_builder.gd. Test: test/cuffed_state_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Sfx := preload("res://scripts/sfx.gd")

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

# What is left of a sheet-steel post: a torn, rusty stump out of the ground, knee to hip high, the torn edge rubbed bright.
func _build_edge(at: Array) -> void:
	var n := Node3D.new()
	n.name = "Edge%d" % _edges.size()
	n.position = Vector3(at[0], at[1], at[2])
	n.rotation.y = 0.5 + 1.9 * _edges.size()
	add_child(n)
	_edges.append(n)
	var sheet := _surface()
	var torn := _surface()
	var foot := _surface()
	_box(sheet, Vector3(0.0, 0.22, 0.0), Vector3(0.34, 0.46, 0.018), 0.0, 0.05)
	_box(sheet, Vector3(-0.17, 0.2, 0.05), Vector3(0.018, 0.42, 0.11), 0.12)   # the bent flange
	_box(sheet, Vector3(0.175, 0.16, 0.035), Vector3(0.018, 0.33, 0.085), -0.2)
	var heights := [0.09, 0.17, 0.05, 0.13, 0.04, 0.11]   # the torn top: uneven teeth
	for i in heights.size():
		var h: float = heights[i]
		var x := -0.14 + 0.056 * i
		_box(sheet, Vector3(x, 0.44 + h * 0.5, 0.012), Vector3(0.05, h, 0.016), 0.06 * (i % 3 - 1), 0.05)
		_box(torn, Vector3(x + 0.004, 0.445 + h, 0.012), Vector3(0.03, 0.018, 0.022), 0.06 * (i % 3 - 1), 0.05)
	for y in [0.1, 0.33]:   # rivet heads
		for x in [-0.11, 0.11]:
			_box(torn, Vector3(x, y, -0.016 - y * 0.05), Vector3(0.03, 0.03, 0.012))
	_box(foot, Vector3(0.01, 0.025, 0.02), Vector3(0.46, 0.05, 0.2), 0.15)
	_box(foot, Vector3(-0.2, 0.02, -0.08), Vector3(0.12, 0.04, 0.09), -0.5)
	_mesh(n, sheet, "rust")
	_mesh(n, torn, "rustBright")
	_mesh(n, foot, "sootBlack")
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
