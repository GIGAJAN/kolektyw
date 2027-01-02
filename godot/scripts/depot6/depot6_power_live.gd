# What moves and what is heard in the furnished rooms of the power buildings (#1276), all from data/depot6/power_rooms.json: "MOVERS" are
# baked pieces drawn as their own meshes and turned about a pivot (the axis is the way the piece faces), "SOUNDS" are quiet positional
# loops. Looks and sound only: no colliders, guards hear none of it. Added to the depot by depot6_builder.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")

var _movers: Array = []  # {data, pivot, wait, angle}
var _near := 20.0
var _gs: Node

func _ready() -> void:
	name = "PowerLive"
	_gs = get_node_or_null("/root/GameState")
	_near = float(GameData.load_data("depot6/power_rooms")["LIVE"]["near"])
	for m: Dictionary in Depot6PowerRooms.movers():
		_hang(m)
	_turn(0.0)  # right time from the first frame, however far off the player starts

func _hang(m: Dictionary) -> void:
	var rooms: Array = Depot6PowerRooms.rooms().filter(func(q: Dictionary) -> bool: return q["id"] == m["room"])
	var pieces := Depot6Shapes._load(String(m["set"]))
	if rooms.is_empty() or not pieces.has(String(m["piece"])):
		push_error("power mover %s: no room %s or no piece" % [m["piece"], m["room"]])
		return
	var f := Depot6PowerRooms.frame(rooms[0], m)
	var vv: Vector2 = f["vv"]
	var pivot := Node3D.new()
	pivot.name = "%s_%s" % [m["piece"], m["room"]]
	var lift := Vector3(0, float(m["pivotY"]), 0)
	var base := Node3D.new()
	base.transform = Transform3D(Basis(Vector3.UP, atan2(vv.x, vv.y)), Vector3(f["o"].x, f["fy"], f["o"].y))
	add_child(base)
	pivot.position = lift
	base.add_child(pivot)
	for layer: Dictionary in pieces[String(m["piece"])]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis(), -lift) * (layer["pos"] as PackedVector3Array)
		arrays[Mesh.ARRAY_NORMAL] = layer["nrm"]
		arrays[Mesh.ARRAY_TEX_UV] = layer["uv"]
		arrays[Mesh.ARRAY_INDEX] = layer["idx"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, layer["material"])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a moving shadow would redraw the lamps' shadow maps
		mi.visibility_range_end = _near * 2.0
		pivot.add_child(mi)
	_movers.append({"data": m, "pivot": pivot, "wait": 0.0, "angle": 0.0})

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_turn(delta, camera.global_position)

# A turn about +z of the piece (towards the viewer), clockwise seen from the front. from = the player; INF = turn them all.
func _turn(delta: float, from := Vector3.INF) -> void:
	for q: Dictionary in _movers:
		var pivot: Node3D = q["pivot"]
		if from != Vector3.INF and from.distance_to(pivot.global_position) > _near:
			continue
		var m: Dictionary = q["data"]
		match String(m["kind"]):
			"clock_hour", "clock_minute":
				if _gs != null:
					var minutes := floorf(float(_gs.state["minutes"]))  # the hands step once a minute, like bed_clock.gd
					var now := fposmod(minutes, 720.0) / 2.0 if m["kind"] == "clock_hour" else fposmod(minutes, 60.0) * 6.0
					pivot.rotation.z = -deg_to_rad(now - float(m["deg"]))
			"tremble":  # a needle on a gauge: still, then a short shiver that dies away
				q["wait"] = float(q["wait"]) - delta
				if float(q["wait"]) <= 0.0:
					q["wait"] = float(m.get("gap", 2.0)) * randf_range(0.5, 1.5)
					q["angle"] = deg_to_rad(float(m["deg"])) * randf_range(-1.0, 1.0)
				q["angle"] = float(q["angle"]) * exp(-delta * 3.0)
				pivot.rotation.z = float(q["angle"]) * sin(Time.get_ticks_msec() * 0.03)
