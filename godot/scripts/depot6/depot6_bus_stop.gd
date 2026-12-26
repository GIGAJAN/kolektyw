# The old concrete bus stop by the station road (#1152): one baked piece (tools/depot_bus_stop_shapes.py) and its boxes from
# data/depot6/bus_stop.json. No lamp on purpose: it is a dark place to hide.
class_name Depot6BusStop
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "bus_stop"
const FACES := {"N": Vector2(0, 1), "S": Vector2(0, -1), "E": Vector2(1, 0), "W": Vector2(-1, 0)}

# Where nothing may grow: the slab.
static func rect() -> Rect2:
	var s: Array = GameData.load_data("depot6/bus_stop")["slab"]
	return Rect2(s[0], s[4], s[1] - s[0], s[5] - s[4])

static func build(zone: Depot6Zone) -> void:
	var d := GameData.load_data("depot6/bus_stop")
	var at: Array = d["at"]
	Depot6Shapes.place(zone, SET, "bus_stop", {"o": Vector2(at[0], at[2]), "vv": FACES[d["face"]], "fy": float(at[1])})
	for s: Array in [d["slab"]] + (d["solids"] as Dictionary).values():
		zone.collider(s[0], s[1], s[2], s[3], s[4], s[5])
