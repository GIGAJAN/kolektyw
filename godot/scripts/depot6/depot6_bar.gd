# The station bar «ПРОМИЛЬЧИК» in depot 6 (#1123): the house of the two accepted look samples, put down right of the station.
# One source: colliders, lamps, sign and the room's own air are made by the samples' functions (scripts/bar/), numbers data/bar/;
# depot 6 adds only where it stands (data/depot6/bar.json), its front door (depot6_doors.gd) and who its lamps reach.
class_name Depot6Bar
extends "res://scripts/bar/bar_outside_sample.gd"

const LOOK := "res://places/bar/sample_look.scn"
const OUTSIDE := "res://places/bar/outside_look.scn"
const ROOM := 1 << 12            # the room's own render layer: its lamps have no shadows, so they must not reach the yard
const HANDS_LAYER := 1 << 19     # the hands camera's (player.gd)
# What closes the room off and the sign: drawn as long as the house is, or one would look through the window and out of the back.
const ENVELOPE := ["North", "East", "South", "West", "FloorWest", "FloorEast", "CeilingWest", "CeilingEast", "Window", "Panes", "Curtain",
	"Neon", "NeonLit", "NeonDead", "NeonTiredLit"]

var inside := false  # the local player stands in the room (tests)
var _place_cfg: Dictionary

## Makes the bar and puts its colliders into `zone`. Before the zones are finished and the guards' mesh is read.
static func build(builder: Node3D, zone: Depot6Zone) -> Depot6Bar:
	var bar := Depot6Bar.new()
	bar.name = "Bar"
	bar._make(zone)
	builder.add_child(bar)
	return bar

# None of the sample's own start: no player, spawn, retro pass or fog of its own here.
func _enter_tree() -> void:
	pass

func _ready() -> void:
	_probe().reflection_mask = 1 | ROOM | CEILING
	_aim()

func _make(zone: Depot6Zone) -> void:
	_cfg = GameData.load_data("bar/sample")
	_out = GameData.load_data("bar/outside")
	_place_cfg = GameData.load_data("depot6/bar")
	var at: Array = _place_cfg["at"]
	position = Vector3(at[0], at[1], at[2])
	rotation.y = deg_to_rad(float(_place_cfg["ry"]))
	_solids(zone)
	_looks()
	_lamps()

# The samples' colliders, turned into depot boxes [centre, size, yaw, pitch]. A half turn leaves an upright box as it was and tips
# a sloped one (roof, ceiling, tops of the side walls) the other way. Not the sample's own ground and the edge of its little world.
func _solids(zone: Depot6Zone) -> void:
	_colliders()
	var turned := absf(cos(rotation.y) + 1.0) < 0.01
	for body in get_children():
		var title := String(body.name)
		if title != "Ground" and not title.begins_with("Edge"):
			var size := ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			var tip: float = (body as Node3D).rotation.x
			zone.boxes.append([transform * (body as Node3D).position, size, 0.0, -tip if turned else tip])
		remove_child(body)
		body.free()

func _looks() -> void:
	var look := (load(LOOK) as PackedScene).instantiate() as Node3D
	look.name = "Look"
	add_child(look)
	var outside := (load(OUTSIDE) as PackedScene).instantiate() as Node3D
	outside.name = "Outside"
	add_child(outside)
	for gone: String in ["Night", "Door"]:  # the painted night and the shut door of the room sample
		look.get_node(gone).free()
	for n in outside.get_children():  # the sample's own ground and the dark growth round it
		if String(n.name).begins_with("OutGround") or String(n.name).begins_with("OutEdge"):
			n.free()
	(look.get_node("Mat") as Node3D).scale.y = 0.35  # trodden flat: the door goes over it
	for n in look.get_children():
		var mi := n as MeshInstance3D
		mi.layers = CEILING if String(mi.name).begins_with("Ceiling") else ROOM
		_drawn_to(mi, "shellDraw" if ENVELOPE.has(String(mi.name)) else "interiorDraw")
	for n in outside.get_children():
		var mi := n as MeshInstance3D
		if mi.layers & 1:  # the door and its frame: seen from both sides, so the room's lamps reach them too
			mi.layers = (mi.layers & ~1) | ROOM
		_drawn_to(mi, "shellDraw")

func _drawn_to(mi: GeometryInstance3D, how_far: String) -> void:
	mi.visibility_range_end = float(_place_cfg[how_far])
	mi.visibility_range_end_margin = float(_place_cfg["margin"])

# The samples' five lamps. The canopy lamp shines on everything and throws shadows; the room's are kept in by _aim().
func _lamps() -> void:
	_bulb()
	_lamp()
	_wash()
	_neon()
	var over_door := _out["lamp"].duplicate() as Dictionary
	over_door.merge(_place_cfg["canopyLamp"], true)  # the depot's night is darker than the sample's: the same lamp has to do more here
	_cone("CanopyLamp", over_door, true).shadow_bias = 0.03
	var g: Dictionary = _place_cfg["canopyGlow"]
	var glow := OmniLight3D.new()
	glow.name = "CanopyGlow"
	glow.position = Vector3(g["at"][0], g["at"][1], g["at"][2])
	glow.light_color = (Pal.new().get_script() as GDScript).get_script_constant_map()[String(g["color"])] as Color
	glow.light_energy = float(g["energy"])
	glow.light_specular = 0.0
	glow.omni_range = float(g["range"])
	glow.shadow_enabled = false
	add_child(glow)
	for n in find_children("*", "Light3D", true, false):
		var light := n as Light3D
		light.distance_fade_enabled = true
		light.distance_fade_begin = float(_place_cfg["fadeBegin"])
		light.distance_fade_length = float(_place_cfg["fadeLength"])
	for n in find_children("Glass", "MeshInstance3D", true, false):
		_drawn_to(n as MeshInstance3D, "interiorDraw")

# Who the room's lamps light. Only the bulb has a shadow, so from outside they reach the room's layers alone: nothing shines through
# the walls onto the yard. While I am in the room they also light me, my hands and whoever is in there; the bulb and the table lamp
# then count for the guards' eyes (player_stealth.gd reads layer 1), the helper glows (wash, sign) never do.
func _aim() -> void:
	var mine := 1 | HANDS_LAYER if inside else 0
	var hands := HANDS_LAYER if inside else 0
	for title: String in ["Bulb", "Lamp"]:
		(get_node(title) as Light3D).light_cull_mask = ROOM | CEILING | mine
	(get_node("Wash") as Light3D).light_cull_mask = ROOM | hands
	(get_node("Neon/Light") as Light3D).light_cull_mask = ROOM | CEILING | hands

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var now := player != null and in_room(player.global_position)
	if now != inside:
		inside = now
		_aim()

## Is this spot of the depot inside the room (the doorway counts)?
func in_room(at: Vector3) -> bool:
	var p := transform.affine_inverse() * at
	var r: Dictionary = _cfg["room"]
	return p.x > float(r["x"][0]) and p.x < float(r["x"][1]) and p.z > float(r["z"][0]) and p.z < float(r["z"][1]) + float(r["wall"]) \
			and p.y < float(r["body_h"])

# --- the front door (depot6_doors.gd hangs and runs it) ---------------------------------------------------------------------

## The gap in the depot's own numbers, shaped like the doors' other gaps.
func door_gap() -> Dictionary:
	var d: Dictionary = _cfg["door"]
	var p := transform * Vector3(float(d["x"][0]), 0.0, float(_out["door"]["z"]))
	var q := transform * Vector3(float(d["x"][1]), 0.0, float(_out["door"]["z"]))
	return {"axis": "x", "a": minf(p.x, q.x), "b": maxf(p.x, q.x), "c0": p.z - 0.05, "c1": p.z + 0.05, "y": p.y, "top": float(d["h"]),
			"from": "bar", "flip": p.x > q.x}  # the hinge stays on the same post as in the sample

## The door to hang there: it wears the bar's own leaf. Set it up, then dress_door().
func new_door() -> BarDoor:
	door = BarDoor.new()
	door.look = get_node("Outside/OutLeaf") as MeshInstance3D
	return door

func dress_door() -> void:
	door.dress(transform)
