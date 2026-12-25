# Puts the floor items of one place (data/pickups.json under <place id>) into the scene, minus those already picked up
# (GameState "picked"). Added by bake_place.gd when pickups.json lists the place.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const CableScript := preload("res://scripts/cable_run.gd")

@export var place_id := ""
@export var data_name := "pickups"  # which data file lists the spots ("depot6/loot" for depot 6)
var wall_boxes: Array = []  # set before add_child: boxes the cables snap to (see cable_run.gd)
var net_loot: Node = null   # tests only: a NetLoot for this spawner and its pieces instead of the Net autoload's
var rest_on_floor := false  # set before add_child: put loose pieces on the drawn floor under them (#666)
var spots: Array = []  # set before add_child: these lie here instead of the data file (depot 6: loot_roll.gd)
var _tris := {}             # Mesh -> its TriangleMesh, only while _ready runs
var _meshes: Array = []     # the place's meshes, same lifetime

const LIFT := 0.3    # the look down starts this far above the spot: over any floor slab, under table tops and upper floors
const DEPTH := 2.0   # and ends this far below it (the inspection pits are 1.4 deep)

func _ready() -> void:
	var gs := get_node("/root/GameState")
	if spots.is_empty():
		spots = GameData.load_data(data_name).get(place_id, [])
	for p in spots:
		if gs.is_picked(place_id, String(p["id"])):
			continue
		_make_spot(p)
	_tris.clear()
	_meshes.clear()
	# Old drops from my save. A guest's own save is not what lies on this floor: his list is the host's copy (net_state's
	# welcome), and the ids are room-wide ("n<id>_..."), so they can be put out without a clash.
	var loot := NetLoot.shared(self)
	# One spawner per place owns the drops (depot 6 has "Loot" and "Stones"), or each would put out its own copy (#703).
	var owners := "drops_" + place_id
	if get_tree().get_first_node_in_group(owners) != null:
		return
	add_to_group(owners)
	if loot == null or loot.is_host() or gs.get("net_guest") == true:
		for e in gs.dropped_in(place_id):
			spawn_dropped(e, false)

func _make_spot(p: Dictionary) -> void:
	var n: Node3D
	if p.has("spot"):  # a cable on a wall (cable_run.gd)
		n = CableScript.new()
		n.kind = String(p["spot"])
		n.snap = bool(p.get("snap", false))
		n.height = float(p.get("h", -1.0))
		n.wall_boxes = wall_boxes
	else:
		n = PickupScript.new()
		n.net_loot = net_loot
	n.item_id = String(p["item"])
	n.spot_id = String(p["id"])
	n.place_id = place_id
	var pos := p["pos"] as Array
	n.position = Vector3(pos[0], pos[1], pos[2])
	if rest_on_floor and not p.has("spot"):
		n.position.y = _floor_under(n.position)
	add_child(n)

# Height of what is drawn under a spot. Looks at meshes, not colliders: hall floors and ground patches have no collider,
# they are drawn 5-10 cm above the ground slab the player walks on. Nothing below = the data's height stays.
func _floor_under(pos: Vector3) -> float:
	var from := pos + Vector3.UP * LIFT
	var best := -INF
	if _meshes.is_empty():
		_meshes = get_parent().find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in _meshes:
		if m.mesh == null or is_ancestor_of(m) or String(m.get_path()).contains("/Nav/"):
			continue  # the guards' debug mesh is not a floor
		var xf := m.global_transform
		var box := xf * m.mesh.get_aabb()
		if from.x < box.position.x or from.x > box.end.x or from.z < box.position.z or from.z > box.end.z \
				or box.position.y > from.y or box.end.y < pos.y - DEPTH:
			continue
		if not _tris.has(m.mesh):
			_tris[m.mesh] = m.mesh.generate_triangle_mesh()  # native tree: a GDScript loop over the triangles took 0.5 s
		if _tris[m.mesh] == null:
			continue
		var inv := xf.affine_inverse()
		var hit: Dictionary = _tris[m.mesh].intersect_ray(inv * from, inv.basis * Vector3.DOWN)
		if not hit.is_empty():
			var y: float = (xf * (hit["position"] as Vector3)).y
			if y > best and y >= pos.y - DEPTH:
				best = y
	return best if best > -INF else pos.y

# A spot of this list lies there again (a piece that was given out but never reached a bag, net_loot.gd). False = not mine.
func respawn_spot(spot_id: String) -> bool:
	for p in spots:
		if String(p["id"]) == spot_id:
			_make_spot(p)
			return true
	return false

# A piece thrown out of the bag (GameState "dropped" entry): the same pickup, but taking it back clears it from "dropped".
# `mine`: it was just thrown by me, so in a joint raid it gets a room-wide id and the friends see it land too (net_loot.gd).
func spawn_dropped(entry: Dictionary, mine := true) -> Node3D:
	var loot := NetLoot.shared(self) if mine else null
	if loot != null:
		loot.claim_uid(entry)
	var n := PickupScript.new()
	n.net_loot = net_loot
	n.item_id = String(entry["item"])
	n.spot_id = String(entry["uid"])
	n.place_id = place_id
	n.dropped = true
	var pos := entry["pos"] as Array
	n.position = Vector3(pos[0], pos[1], pos[2])
	add_child(n)
	if loot != null:
		loot.announce_drop(place_id, entry)
	return n
