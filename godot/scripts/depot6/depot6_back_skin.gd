# The back rooms of the hall complex (zaplecze: a corridor and seven rooms between the wagon hall and the loco hall, #897) wear the halls'
# photo surfaces, like the service rooms of the workshops. Same recipe and helpers as Depot6HallSkin: the builders make their boxes as
# before, this pass only moves the triangles that look into the rooms to a "layer:" material. Numbers: data/hall_photo.json "back".
# The corridor has a wall and a floor material of its own, so it never shows the stains of the rooms behind its partition. The first
# passage between the halls belongs to the corridor, the second to the rooms: the shader tells apart eight rooms at most, and two passages
# in one material would look the same.
class_name Depot6BackSkin
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const BRICK := ["wall_brick_soot1", "wall_brick_soot2", "wall_brick_soot3", "wall_brick_damp2"]  # under fallen plaster, sootier than in the halls: up close by torch the clean brick glows orange

# The rooms ("back") and the corridor ("corridor") as entries like those of Depot6HallSkin.halls().
static func parts() -> Dictionary:
	var base := GameData.load_data("hall_photo")
	var own: Dictionary = base["back"]
	var out := {}
	for id: String in ["back", "corridor"]:
		var d := {"id": id, "from": own["from"]}
		for k: String in ["wall", "floor", "ceil"]:
			d[k] = (base.get(k, {}) as Dictionary).merged(own[k], true)
			if id == "corridor":
				(d[k] as Dictionary).merge((own["corridor"] as Dictionary).get(k, {}), true)
		out[id] = d
	return out

static func _dress(shape: Dictionary) -> Dictionary:
	var own: Dictionary = GameData.load_data("hall_photo")["back"]
	var p := parts()
	var xs := PackedVector2Array()
	var wear := PackedVector4Array()
	for room: Array in own["rooms"]:
		xs.append(Vector2(float(room[0]), float(room[1])))
		wear.append(Vector4(float(room[2]), float(room[3]), float(room[4]), float(room[5])))
	assert(xs.size() == 8)  # room_x of shaders/hall_photo.gdshaderinc
	var rooms := {"rooms": 8, "room_x": xs, "room_wear": wear}
	var x := Vector2(float(shape["x0"]), float(shape["x1"]))
	var one := PackedVector2Array([x])  # one "room" as long as the corridor: the shader then gives its two sides different stains
	one.resize(8)
	var plain := PackedVector4Array()
	plain.resize(8)
	var brick := BRICK.map(func(n: String) -> Texture2D: return load(Depot6HallSkin.TEX + n + ".png"))
	Depot6HallSkin._dress("wall", p["back"], rooms.merged({"brick": true, "under": brick}))
	Depot6HallSkin._dress("wall", p["corridor"], {"brick": true, "under": brick, "rooms": 1, "room_x": one, "room_wear": plain})
	# "hall" = where the floor ends; the shader counts walls 0.4 thick inside it
	Depot6HallSkin._dress("floor", p["back"], rooms.merged({"hall": Vector4(x.x, float(shape["z0"]) - 0.2, x.y, float(shape["row"]) + 0.3), "tracks": 0}))
	Depot6HallSkin._dress("floor", p["corridor"], {"hall": Vector4(x.x, float(shape["z0"]) - 0.4, x.y, float(shape["z1"]) + 0.2), "tracks": 0})
	Depot6HallSkin._dress("ceil", p["back"], {"roof": true, "gutters": false, "valley_z": shape["z0"], "pitch": float(shape["z1"]) - float(shape["z0"])})
	return p

static func _shape() -> Dictionary:
	var b: Dictionary = GameData.load_data("depot6/buildings")["BACK"]
	return {"z0": float(b["z0"]), "row": float(b["row"]), "z1": float(b["z1"]), "x0": float(b["rooms"][0][0]), "x1": float(b["rooms"][-1][1]), "rooms": b["rooms"]}

# Does the corridor's material cover the spot in front of a face?
static func _in_corridor(q: Vector3, shape: Dictionary) -> bool:
	if q.z > float(shape["row"]) + 0.1:
		return true
	for room: Array in shape["rooms"]:  # a passage is a room without a number; the first one
		if room.size() < 3:
			return q.x > float(room[0]) and q.x < float(room[1])
	return false

# The low walls towards the two halls (their inner faces and top edges) and the end walls. After the halls took their own sides.
# r = one roof strip of the hall complex (depot6_roofs.gd).
static func shell(zone: Depot6Zone, r: Dictionary) -> void:
	var s := _shape()
	if float(r["z0"]) > float(s["z0"]) or float(r["z1"]) < float(s["z1"]) or float(r["x0"]) > float(s["x0"]) + 0.01 or float(r["x1"]) < float(s["x1"]) - 0.01:
		return  # the rooms stand under another strip
	var p := _dress(s)
	var top := float(GameData.load_data("depot6/shells")["innerH"])
	var ends := func(c: Vector3, n: Vector3) -> bool:  # looking inwards, or an edge of a door or window
		return c.z > float(s["z0"]) and c.z < float(s["z1"]) and minf(c.x - float(s["x0"]), float(s["x1"]) - c.x) < 0.45 and n.y < 0.5 and (n.x > -0.5 if c.x < -60.0 else n.x < 0.5)
	Depot6HallSkin._cut(zone, p["back"]["from"]["shell"], top, ends, 1)
	var inward := func(c: Vector3, n: Vector3) -> bool:
		if c.y > top + 0.01 or c.x < float(s["x0"]) or c.x > float(s["x1"]):
			return false
		if n.y > 0.5:  # top edge, seen from the walkway above
			return c.y > top - 0.01 and minf(absf(c.z - float(s["z0"])), absf(c.z - float(s["z1"]))) < 0.21
		return (n.z > 0.9 and absf(c.z - float(s["z0"]) - 0.2) < 0.02) or (n.z < -0.9 and absf(c.z - float(s["z1"]) + 0.2) < 0.02) or ends.call(c, n)
	for id: String in p:
		Depot6HallSkin._move(zone, p[id], "wall", func(c: Vector3, n: Vector3) -> bool: return inward.call(c, n) and _in_corridor(c + n * 0.06, s) == (id == "corridor"), "shell")
	# Above the rooms the end walls stand in the open between the two halls: they carry on the loco hall's plaster.
	Depot6HallSkin._move(zone, {"id": "back", "from": p["back"]["from"]}, "upper", func(c: Vector3, n: Vector3) -> bool: return c.y > top and ends.call(c, n), "shell")
	_hand_over(zone, "layer:lok_wall")

# Gives the triangles just moved to "layer:back_upper" to a mesh that is there anyway.
static func _hand_over(zone: Depot6Zone, colour: String) -> void:
	var up: Dictionary = zone.merge._b.get("layer:back_upper", {})
	for b: Dictionary in zone.merge._b.values():
		if up.is_empty() or b["colour"] != colour:
			continue
		for k: String in ["v", "n"]:
			var both: PackedVector3Array = b[k]
			both.append_array(up[k])
			b[k] = both
		b["lo"] = (b["lo"] as Vector3).min(up["lo"])
		b["hi"] = (b["hi"] as Vector3).max(up["hi"])
		zone.merge._b.erase("layer:back_upper")
		return

# Partitions, floor and ceiling. Runs right after they are built, while nothing else stands in the rooms.
static func rooms(zone: Depot6Zone) -> void:
	var s := _shape()
	var p := _dress(s)
	var cfg := GameData.load_data("depot6/shells")
	var top := float(cfg["innerH"])
	var floor_h := float(cfg["floorH"])
	var inside := func(c: Vector3) -> bool:
		return c.x > float(s["x0"]) - 0.2 and c.x < float(s["x1"]) + 0.2 and c.z > float(s["z0"]) - 0.01 and c.z < float(s["z1"]) + 0.01 and c.y < top + 0.01
	# The partitions end level with the walkway's floor: wearing its concrete there, the two cannot flicker through each other.
	Depot6HallSkin._move(zone, {"id": "back", "from": p["back"]["from"]}, "upper", func(c: Vector3, n: Vector3) -> bool: return n.y > 0.5 and c.y > top - 0.01 and inside.call(c), "wall")
	_hand_over(zone, "js:js_concrete")
	for id: String in p:
		var mine := func(c: Vector3, n: Vector3) -> bool: return inside.call(c) and _in_corridor(c + n * 0.06, s) == (id == "corridor")
		Depot6HallSkin._move(zone, p[id], "wall", mine)
		Depot6HallSkin._move(zone, p[id], "floor", func(c: Vector3, n: Vector3) -> bool: return c.y < floor_h + 0.01 and mine.call(c, n))
	Depot6HallSkin._move(zone, p["back"], "ceil", func(c: Vector3, n: Vector3) -> bool: return n.y < 0.5 and c.y > top - float(cfg["roofFlatT"]) - 0.01 and inside.call(c))  # its upper side is the walkway's floor
