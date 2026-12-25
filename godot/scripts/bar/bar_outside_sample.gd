# The second look sample of the seedy station bar (#1123): the whole house at night, to walk round and into. Only to judge the look.
# Open it: F9 in the cellar until "Bar z zewnątrz (próbka)", or F6 on res://scenes/places/bar_outside_sample.tscn in the editor. Nothing is saved here.
# The room is the first sample's (bar_sample.gd, data/bar/sample.json) without its painted night and its shut door; the outside is a set of its own
# (places/bar/outside_look.scn, data/bar/outside.json, same axes and origin). This script adds the lamp under the canopy, the door that opens, colliders and the two airs.
extends "res://scripts/bar/bar_sample.gd"

const BarDoor := preload("res://scripts/bar/bar_door.gd")
const EDGE_HIGH := 4.0
const CEILING := 4  # a layer of its own: the wash leaves it dark, so the red sign stands out against it from the road

var door: BarDoor

var _out: Dictionary
var _env: Environment
var _night := {}  # the fog out here, as the scene has it

func _ready() -> void:
	_out = GameData.load_data("bar/outside")
	for gone: String in ["Night", "Door"]:
		get_node("Look/" + gone).free()
	(get_node("Look/Mat") as Node3D).scale.y = 0.35  # trodden flat: the door goes over it
	super()
	_ceiling_layer()
	_cone("CanopyLamp", _out["lamp"], true).shadow_bias = 0.03
	_hang_alone()
	_airs(_environment())

func _hang_alone() -> void:
	hang_door().alone()

func _environment() -> Environment:
	return ($WorldEnvironment as WorldEnvironment).environment

func _ceiling_layer() -> void:
	for n in $Look.get_children():
		if String(n.name).begins_with("Ceiling"):
			(n as MeshInstance3D).layers = CEILING
	for lamp: String in ["Bulb", "Lamp", "Wash"]:
		(get_node(lamp) as Light3D).light_cull_mask = 1 if lamp == "Wash" else 1 | CEILING  # not the yard: they would shine through the walls

func _spawn() -> void:
	_stand_at(_out["spawn"])

# --- the door -------------------------------------------------------------------------------------------------------------

func hang_door() -> BarDoor:
	var d: Dictionary = _cfg["door"]
	door = BarDoor.new()
	door.name = "FrontDoor"
	door.look = $Outside/OutLeaf as MeshInstance3D
	door.setup("x", float(d["x"][0]), float(d["x"][1]), float(_out["door"]["z"]), 0.0, float(d["h"]), "wood", false, 0.0)
	add_child(door)
	door.hang()
	return door

# --- the air --------------------------------------------------------------------------------------------------------------

# The room keeps the ambient light the person accepted: a probe that sees nothing (cull mask 0), only gives its own ambient inside its box. The fog follows the player.
func _airs(env: Environment) -> void:
	var a: Dictionary = _out["air"]
	var r: Dictionary = _cfg["room"]
	var colours := (Pal.new().get_script() as GDScript).get_script_constant_map()
	var lo := Vector3(float(r["x"][0]) - 0.05, -0.1, float(r["z"][0]) - 0.05)
	var hi := Vector3(float(r["x"][1]) + 0.05, float(r["body_h"]), float(r["z"][1]) + 0.05)
	var probe := ReflectionProbe.new()
	probe.name = "RoomAir"
	probe.size = hi - lo
	probe.position = (lo + hi) * 0.5
	probe.interior = true
	probe.cull_mask = 0
	probe.reflection_mask = 1 | CEILING  # the room only: its box pokes out through the low end of the roof
	probe.blend_distance = 0.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = colours[String(a["ambient"])]
	probe.ambient_color_energy = float(a["ambient_energy"])
	add_child(probe)
	_env = env
	_night = {"colour": _env.fog_light_color, "from": _env.fog_depth_begin, "to": _env.fog_depth_end}

func _process(_delta: float) -> void:
	_fog(_indoors(($Player as Node3D).global_position))

# 0 = the night outside, 1 = the room's own fog.
func _fog(k: float) -> void:
	var a: Dictionary = _out["air"]
	_env.fog_light_color = (_night["colour"] as Color).lerp((Pal.new().get_script() as GDScript).get_script_constant_map()[String(a["fog"])] as Color, k)
	_env.fog_depth_begin = lerpf(float(_night["from"]), float(a["fog_from"]), k)
	_env.fog_depth_end = lerpf(float(_night["to"]), float(a["fog_to"]), k)

# 0 in the yard, 1 in the room, in between on the threshold.
func _indoors(at: Vector3) -> float:
	var p := to_local(at)
	var z: Array = _out["air"]["z"]
	if p.x < float(_cfg["room"]["x"][0]) or p.x > float(_cfg["room"]["x"][1]) or p.z < 0.0 or p.y > 2.0:  # over 2 m = on the roof
		return 0.0
	return clampf(inverse_lerp(float(z[0]), float(z[1]), p.z), 0.0, 1.0)

# --- what stops you -------------------------------------------------------------------------------------------------------

func _shell() -> void:
	_house()
	_yard()

func _house() -> void:
	var w: Dictionary = _out["walls"]
	var x := [float(w["x"][0]), float(w["x"][1])]
	var z := [float(w["z"][0]), float(w["z"][1])]
	var t := float(w["thick"])
	var low := float(w["back"])
	var rise: float = (float(w["front"]) - low) / (z[1] - z[0])
	var d: Dictionary = _cfg["door"]
	_span("WallNorth", x, [0.0, low], [z[0], z[0] + t])
	for side: Array in [["WallWest", x[0], x[0] + t], ["WallEast", x[1] - t, x[1]]]:
		_span(side[0], [side[1], side[2]], [0.0, low], z)
		_slab(String(side[0]) + "Top", [side[1], side[2]], [z[0] + 0.2, z[1] - 0.2], low - 1.0 + rise * 0.2, rise, 1.0)  # up to the slope
	_span("WallFrontLeft", [x[0], d["x"][0]], [0.0, w["front"]], [z[1] - t, z[1]])
	_span("WallFrontRight", [d["x"][1], x[1]], [0.0, w["front"]], [z[1] - t, z[1]])  # with the shop window
	_span("DoorLintel", d["x"], [d["h"], w["front"]], [z[1] - t, z[1]])
	var room: Dictionary = _cfg["room"]
	_slab("CeilingBody", x, [z[0] + t, z[1] - t], float(room["h"]), float(room["rise"]), 0.1)
	var r: Dictionary = _out["roof"]
	_slab("Roof", [x[0] - float(r["side"]), x[1] + float(r["side"])], [z[0] - float(r["back"]), z[1] + float(r["front"])], low - rise * float(r["back"]), rise, float(r["collider"]))
	var b: Dictionary = _out["bench"]
	_box("Bench", Vector3(b["at"][0], float(b["h"]) * 0.5, b["at"][1]), Vector3(b["size"][0], b["h"], b["size"][1]))
	for title: String in ["Barrel", "Bin"]:
		var q: Dictionary = _out[title.to_lower()]
		_stand(title, q["at"], float(q["r"]) * 2.0, float(q["h"]))
	var c: Dictionary = _out["crates"]
	_box("Crates", Vector3(c["at"][0], float(c["size"][2]) * 0.5, c["at"][1]), Vector3(c["size"][0], c["size"][2], c["size"][1]))

func _yard() -> void:
	var g: Dictionary = _out["ground"]
	_span("Ground", [float(g["x"][0]) - 1.0, float(g["x"][1]) + 1.0], [-0.2, 0.0], [float(g["z"][0]) - 1.0, float(g["z"][1]) + 1.0])
	var gx: Array = g["x"]
	var gz: Array = g["z"]
	for e: Array in [["EdgeNorth", gx, [float(gz[0]) - 0.5, float(gz[0]) + 0.6]], ["EdgeSouth", gx, [float(gz[1]) - 0.6, float(gz[1]) + 0.5]],
			["EdgeWest", [float(gx[0]) - 0.5, float(gx[0]) + 0.6], gz], ["EdgeEast", [float(gx[1]) - 0.6, float(gx[1]) + 0.5], gz]]:
		_span(e[0], e[1], [0.0, EDGE_HIGH], e[2])
