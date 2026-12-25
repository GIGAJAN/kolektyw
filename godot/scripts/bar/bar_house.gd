# The seedy station bar (#1123) where it belongs: on the empty plot beside depot 6's station, shop window and door to the road. Built by depot6_builder.gd.
# It is the look sample's house (bar_outside_sample.gd, same data) turned half round, without the sample's own yard, sky and player. Here only what the depot needs:
# where it stands, the hole in the ground under its floor, lamps that do not shine through the walls, what is drawn how far away. Numbers: data/bar/place.json.
# The door is hung later, by Depot6Doors, so the guards' walkable mesh runs through the doorway and a joint raid sees one door.
extends "res://scripts/bar/bar_outside_sample.gd"

const ROOM := 8    # layer of the room's own things, beside layer 1: for the lamp without a shadow, which must not light the depot outside
const SHELL := 16  # layer of the plain walls that only throw shadows
const IN := 0.07    # metres from the wall's face to those
const YARD := ["OutGround", "OutEdge"]  # the depot has a ground and a wood of its own

var player: Node3D

var _place: Dictionary
var _indoor := -1.0

static func place() -> Dictionary:
	return GameData.load_data("bar/place")

## The room's floor on the depot's plan (x, z): there the depot's ground is cut away, or the two would flicker in one plane.
static func hole() -> Rect2:
	var r: Dictionary = GameData.load_data("bar/sample")["room"]
	var at: Array = place()["at"]
	return Rect2(float(at[0]) - float(r["x"][1]), float(at[1]) - float(r["z"][1]), float(r["x"][1]) - float(r["x"][0]), float(r["z"][1]) - float(r["z"][0]))

func _init() -> void:
	name = "Bar"
	_place = place()
	position = Vector3(float(_place["at"][0]), 0.0, float(_place["at"][1]))
	rotation.y = PI
	for part: Array in [["Look", "sample"], ["Outside", "outside"]]:
		var n := (load("res://places/bar/%s_look.scn" % part[1]) as PackedScene).instantiate()
		n.name = part[0]
		add_child(n)
	for n in $Outside.get_children():
		if YARD.any(func(y: String) -> bool: return String(n.name).begins_with(y)):
			n.free()

func _enter_tree() -> void:
	pass

func _exit_tree() -> void:
	if _env != null:
		_fog(0.0)  # the scene's own environment is kept in memory: the next raid must not begin in the bar's air

func _ready() -> void:
	super()
	_shadow_walls()
	_lamps()
	_ranges()

func _spawn() -> void:
	pass

func _retro() -> void:
	pass

func _skip_title() -> void:
	pass

func _hang_alone() -> void:
	pass

func _environment() -> Environment:
	return (get_parent().get_node("WorldEnvironment") as WorldEnvironment).environment

func _process(_delta: float) -> void:
	if player == null:
		player = get_parent().get_node_or_null("Player") as Node3D
		return
	var k := _indoors(player.global_position)
	if k != _indoor:
		_indoor = k
		_fog(k)

func _yard() -> void:
	var r: Dictionary = _cfg["room"]
	_span("FloorBody", [float(r["x"][0]) - 0.1, float(r["x"][1]) + 0.1], [-0.2, 0.0], [float(r["z"][0]) - 0.1, float(r["z"][1]) + 0.1])

# The drawn walls are thin sheets that face outwards: a lamp inside sees only their backs and shines straight through. So plain boxes, never drawn
# themselves, stand in the walls and throw the shadow, open where the shop window and the doorway are.
func _shadow_walls() -> void:
	var w: Dictionary = _out["walls"]
	var x0 := float(w["x"][0]) + IN  # behind the bare bricks, which lie deeper than the plaster: else the moon never reaches them
	var x1 := float(w["x"][1]) - IN
	var z0 := float(w["z"][0]) + IN
	var z1 := float(w["z"][1]) - IN
	var f := z1 - 0.1
	var d: Dictionary = _cfg["door"]
	var win: Dictionary = _cfg["window"]
	var wx: Array = win["x"]
	var wy: Array = win["y"]
	var top := float(w["front"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[x0, x1, 0.0, w["back"], z0, z0 + 0.1], [x0, x0 + 0.1, 0.0, w["back"], z0, z1], [x1 - 0.1, x1, 0.0, w["back"], z0, z1],
			[x0, d["x"][0], 0.0, top, f, z1], [d["x"][0], d["x"][1], d["h"], top, f, z1], [d["x"][1], wx[0], 0.0, top, f, z1],
			[wx[1], x1, 0.0, top, f, z1], [wx[0], wx[1], 0.0, wy[0], f, z1], [wx[0], wx[1], wy[1], top, f, z1]]:
		var lo := Vector3(b[0], b[2], b[4])
		var hi := Vector3(b[1], b[3], b[5])
		var box := BoxMesh.new()
		box.size = hi - lo
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, (lo + hi) * 0.5))
	var mi := MeshInstance3D.new()
	mi.name = "ShadowWalls"
	mi.mesh = st.commit()
	mi.layers = SHELL
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(mi)

func _lamps() -> void:
	for n in $Look.get_children():
		(n as MeshInstance3D).layers |= ROOM
	var wash := $Wash as Light3D
	wash.light_cull_mask = ROOM
	for n in $Look.get_children():
		if String(n.name).begins_with("Ceiling"):
			(n as MeshInstance3D).layers = CEILING
	var lamp := $Lamp as Light3D  # over the tables: only the walls stop it, the furniture under it throws no shadow, as in the accepted sample
	lamp.shadow_enabled = true
	lamp.shadow_caster_mask = SHELL
	var far: Dictionary = _place["lights"]
	for l: Light3D in find_children("*", "Light3D", true, false):
		l.distance_fade_enabled = true
		l.distance_fade_begin = float(far["fade_from"])
		l.distance_fade_length = float(far["fade_over"])
		l.distance_fade_shadow = float(far["shadow"])

# From far away the furniture is lost behind the net curtains and in the fog; the room's walls stay as long as the house, or one would look through it.
func _ranges() -> void:
	var r: Dictionary = _place["range"]
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var small := (_place["furniture"] as Array).has(String(mi.name))
		mi.visibility_range_end = float(r["furniture"] if small else r["house"])
		mi.visibility_range_end_margin = float(r["margin"])

func hang_door() -> BarDoor:
	var d := super()
	for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = float(_place["range"]["house"])
	return d
