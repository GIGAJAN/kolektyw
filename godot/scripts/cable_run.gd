# A cable running along a wall on little clips (the look of src/raid/cableRuns.js). Look at it, HOLD E, and it tears off the wall
# into the bag. Spawned by pickup_spawner.gd for pickups.json entries that have "spot" ("wall" or "inWall").
# With "snap": true the spot slides to the nearest wall face (port of snapToWall in src/raid/cableSpots.js, using the baked
# colliders of the place) and the cable lies flat along it, facing into the room.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")
const ThickCable := preload("res://scripts/thick_cable.gd")

# Sheath colour, radius and cut-end metal per item (cableRuns.js STYLE).
const STYLE := {
	"extension_cord": [Palette.CORD_ORANGE, 0.016],
	"telephone_cable": [Palette.PHONE_GREY, 0.022],
	"power_cable_copper": [Palette.CABLE_BLACK, 0.035],
	"power_cable_aluminium": [Palette.CABLE_BLACK, 0.035],
	"coax_cable": [Palette.COAX_CREAM, 0.016],
	"lead_sheathed_cable": [Palette.LEAD_GREY, 0.055],
}
const CLIP := Palette.STEEL_DARK    # little steel brackets
const GROOVE := Palette.PLASTER_GROOVE  # the dark channel cut in the plaster

var item_id := ""
var spot_id := ""
var place_id := ""
var kind := "wall"
var snap := false
var height := -1.0   # < 0: middle of the kind's height range
var length := 0.0    # 0: runLength of the item
var snapped := false  # true once the spot found a wall
var normal := Vector3(0, 0, 1)
var tear_seconds := 0.0
var net_loot: Node = null  # tests only, as in pickup_item.gd
var wall_boxes: Array = []  # [[centre, size], ...] to snap to instead of the baked places/<id>.place.json (depot 6 builds its colliders at runtime)
var _height := 0.0   # where the run actually hangs

func _ready() -> void:
	var C: Dictionary = GameData.load_data("cableSpots")["CABLE_SPOTS"]
	var item: Dictionary = GameData.load_data("items")["ITEMS"][item_id]
	var hr: Array = C["heights"][kind]
	var h := height if height >= 0.0 else (float(hr[0]) + float(hr[1])) * 0.5
	var L := length if length > 0.0 else float((C["runLength"] as Dictionary).get(item_id, 1.7))
	tear_seconds = float((C["tearSeconds"] as Dictionary)[kind]) + float(C["perKg"]) * float(item["weightKg"])
	if snap:
		var s := snap_to_wall(position.x, position.z, h, float(C["snapRadius"]), L)
		if not s.is_empty():
			snapped = true
			position = Vector3(s["x"], 0.0, s["z"])
			normal = Vector3(s["nx"], 0.0, s["nz"])
			L = s["length"]
	# Local frame: +X along the wall, +Y up, +Z out of the wall.
	var up := Vector3.UP
	basis = Basis(up.cross(normal), up, normal)
	var st: Array = STYLE.get(item_id, [Palette.CABLE_BLACK, 0.03])
	var r := float(st[1])
	var o := r + float(C["wallGap"])
	var mat := _mat(st[0])
	var pts: Array[Vector3]
	if kind == "inWall":  # pops out of the plaster at both ends, the middle lies in the groove
		pts = [Vector3(-L * 0.5, h - 0.12, o + 0.05), Vector3(-(L * 0.5 - 0.25), h, o * 0.9), Vector3(L * 0.5 - 0.25, h, o * 0.9), Vector3(L * 0.5, h - 0.1, o + 0.05)]
		_box(Vector3(L - 0.4, 0.09, 0.035), Vector3(0, h, 0.0175), _mat(GROOVE))
	else:  # a straight run, the end drops down
		pts = [Vector3(-L * 0.5, h, o), Vector3(L * 0.5, h, o), Vector3(L * 0.5, h - 0.55, o)]
	for i in range(pts.size() - 1):
		_segment(pts[i], pts[i + 1], r, mat)
	var clip_every := float(C["clipEvery"])
	var x := -L * 0.5 + clip_every * 0.5
	while x < L * 0.5:
		_box(Vector3(0.04, r * 2.0 + 0.04, 0.03), Vector3(x, h, o * 0.5), _mat(CLIP))
		x += clip_every
	var it := InteractableScript.new()
	it.prompt_text = "Zerwij: " + String(item["name"])
	it.hold_seconds = tear_seconds
	it.add_box(Vector3(L, 0.5, 0.3), Vector3(0, h - 0.1, 0.12))
	add_child(it)
	it.used.connect(_on_used)
	ThickCable.watch(it, item_id, false)  # no grinder: says so instead (#1211)
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.register(self)
	_height = h
	get_tree().call_group("scrap_watch", "scrap_back", NetLoot.key_of(place_id, spot_id))   # put back (net_loot.gd)

# The depot's guards may miss it later (#1131): the empty clips, a little off the wall.
func _tell_watch() -> void:
	get_tree().call_group("scrap_watch", "scrap_taken", NetLoot.key_of(place_id, spot_id),
			global_position + global_basis.z.normalized() * 0.25 + Vector3(0.0, _height, 0.0),
			float(GameData.load_data("items")["ITEMS"][item_id]["weightKg"]))

func _on_used() -> void:
	if ThickCable.blocks(self, item_id, false):  # before ask(): the host is not bothered
		ThickCable.refuse(self)
		return
	var loot := NetLoot.shared(self)  # in a joint raid the host decides who gets it (net_loot.gd)
	if loot != null and loot.ask(self):
		return
	net_take()

func net_take() -> bool:
	var gs := get_node("/root/GameState")
	# Too heavy for the bag and the cart is at hand: onto the cart, as with things off the floor (#850).
	var cart := ScrapCart.reachable(self)
	var on_cart: bool = cart != null and not gs.bag_fits(item_id) and cart.add_item(item_id)
	if on_cart:
		cart.tell_loaded(item_id)
	if on_cart or gs.bag_add(item_id):  # no room in either: refused, the cable stays
		gs.mark_picked(place_id, spot_id)
		_tell_watch()
		ThickCable.cut(self, item_id, false, _height)
		queue_free()
		return true
	return false

# Somebody else tore it off first.
func net_gone() -> void:
	get_node("/root/GameState").mark_picked(place_id, spot_id)
	_tell_watch()
	queue_free()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

func _box(size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	add_child(mi)

# A thin cylinder from a to b (local space).
func _segment(a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var d := b - a
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = d.length()
	c.radial_segments = 6
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = (a + b) * 0.5
	var axis := Vector3.UP.cross(d.normalized())
	if axis.length() > 0.001:
		mi.basis = Basis(axis.normalized(), Vector3.UP.angle_to(d.normalized()))
	add_child(mi)

# Nearest wall face (of the baked colliders) within `radius` of (x, z) that stands at height y. Returns {} or
# {x, z, nx, nz, length}: the point on the face the cable is centred on, the way the face looks, the run length that fits.
func snap_to_wall(x: float, z: float, y: float, radius: float, length: float) -> Dictionary:
	var cols := _collider_boxes()
	if cols.is_empty():
		return {}
	var best := {}
	var best_d := INF
	for c in cols:
		var min_v: Vector3 = c[0] - c[1] * 0.5
		var max_v: Vector3 = c[0] + c[1] * 0.5
		if max_v.y - min_v.y < 1.0 or min_v.y > y or max_v.y < y + 0.2:
			continue
		# [face coordinate, normal x, normal z, along range, along coordinate, face is on x?]
		var faces := [
			[min_v.x, -1, 0, min_v.z, max_v.z, z, true],
			[max_v.x, 1, 0, min_v.z, max_v.z, z, true],
			[min_v.z, 0, -1, min_v.x, max_v.x, x, false],
			[max_v.z, 0, 1, min_v.x, max_v.x, x, false],
		]
		for f in faces:
			var along := clampf(float(f[5]), float(f[3]), float(f[4]))
			var px: float = f[0] if f[6] else along
			var pz: float = along if f[6] else f[0]
			var outside: float = (x - px) * float(f[1]) + (z - pz) * float(f[2])
			if outside < -0.3:
				continue
			var d := Vector2(x - px, z - pz).length()
			if d < radius and d < best_d:
				best_d = d
				best = {"f": f, "along": along}
	if best.is_empty():
		return {}
	var f: Array = best["f"]
	var span: float = float(f[4]) - float(f[3])
	var len := maxf(0.6, minf(length, span - 0.2))
	var cc := clampf(float(best["along"]), float(f[3]) + len * 0.5 + 0.1, float(f[4]) - len * 0.5 - 0.1)
	var on_x: bool = f[6]
	return {"x": f[0] if on_x else cc, "z": cc if on_x else f[0], "nx": float(f[1]), "nz": float(f[2]), "length": len}

# The boxes to snap to: wall_boxes when the place gave them, else the colliders of the baked place file.
func _collider_boxes() -> Array:
	if not wall_boxes.is_empty():
		return wall_boxes
	var path := "res://places/%s/%s.place.json" % [place_id, place_id]
	if not FileAccess.file_exists(path):
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		return []
	var out := []
	for c in (data as Dictionary).get("colliders", []):
		var ctr: Array = c["center"]
		var sz: Array = c["size"]
		out.append([Vector3(ctr[0], ctr[1], ctr[2]), Vector3(sz[0], sz[1], sz[2])])
	return out
